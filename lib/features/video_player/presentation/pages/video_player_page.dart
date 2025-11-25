import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/data/repositories/progress_repository.dart';
import 'package:streamsync_lite/data/repositories/favorites_repository.dart';
import 'package:streamsync_lite/core/network/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

class VideoPlayerPage extends StatefulWidget {
  final String videoId;
  final String title;
  final String? description;
  final String? thumbnailUrl;

  const VideoPlayerPage({
    super.key,
    required this.videoId,
    required this.title,
    this.description,
    this.thumbnailUrl,
  });

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  YoutubePlayerController? _controller;
  final ProgressRepository _progressRepo = getIt<ProgressRepository>();
  final FavoritesRepository _favoritesRepo = getIt<FavoritesRepository>();
  final ApiService _apiService = ApiService();
  
  bool _isPlayerReady = false;
  int _lastSavedPosition = 0;
  bool _isFavorite = false;
  bool _isLiked = false;
  int _likeCount = 0;
  int _commentCount = 0;
  String? _userId;
  Timer? _progressSaveTimer;
  double _playbackSpeed = 1.0;
  List<Map<String, dynamic>> _chapters = [];
  bool _hasResumed = false;
  int? _resumePosition;
  bool _captionsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadCaptionPreference();
  }

  Future<void> _loadCaptionPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _captionsEnabled = prefs.getBool('captions_enabled') ?? true;
      _initializePlayer();
      _loadUserId();
    } catch (e) {
      debugPrint('Error loading caption preference: $e');
    _initializePlayer();
      _loadUserId();
    }
  }

  void _initializePlayer() {
    _controller = YoutubePlayerController(
      initialVideoId: widget.videoId,
      flags: YoutubePlayerFlags(
        autoPlay: false,
        mute: false,
        enableCaption: _captionsEnabled,
        loop: false,
        isLive: false,
        forceHD: false,
        controlsVisibleAtStart: true,
        hideControls: false,
        hideThumbnail: false,
        disableDragSeek: false,
      ),
    )..addListener(_playerListener);
  }

  Future<void> _loadUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _userId = prefs.getString('user_id');
      await _loadSavedProgress();
      _loadVideoDetails();
    } catch (e) {
      debugPrint('Error loading user ID: $e');
    }
  }

  Future<void> _loadSavedProgress() async {
    if (_userId == null || _controller == null) return;
    
    try {
      // Load from local DB first (fast)
      final progress = await _progressRepo.getProgress(_userId!, widget.videoId);
      
      if (progress != null && mounted && _controller != null) {
        final positionSeconds = progress['positionSeconds'] as int;
        final durationSeconds = progress['durationSeconds'] as int;
        
        // Only resume if position is significant (>10 seconds) and not near end
        if (positionSeconds > 10 && positionSeconds < durationSeconds * 0.95) {
          _resumePosition = positionSeconds;
        }
      }
    } catch (e) {
      debugPrint('Error loading progress: $e');
    }
  }

  void _handleResume() {
    if (_resumePosition != null && !_hasResumed && _isPlayerReady && _controller != null && mounted) {
      final positionSeconds = _resumePosition!;
      _hasResumed = true;
      
      // Show resume dialog
      _showResumeDialog(positionSeconds).then((shouldResume) {
        if (shouldResume == true && _controller != null && mounted) {
          _controller!.seekTo(Duration(seconds: positionSeconds));
        }
        _resumePosition = null;
      });
    }
  }

  Future<bool?> _showResumeDialog(int positionSeconds) async {
    final minutes = (positionSeconds / 60).floor();
    final seconds = positionSeconds % 60;
    
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resume playback?'),
        content: Text('Continue from ${minutes}m ${seconds}s?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context, false);
              if (_controller != null) {
                _controller!.seekTo(Duration(seconds: 0));
              }
            },
            child: const Text('Start from beginning'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Resume'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadVideoDetails() async {
    try {
      final videoDetails = await _apiService.getVideoDetails(widget.videoId);
      
      // Check if video is favorited
      if (_userId != null) {
        _isFavorite = await _favoritesRepo.isFavorited(_userId!, widget.videoId);
      }
      
      // Load like/comment counts (if available from API)
      setState(() {
        _likeCount = videoDetails['likeCount'] as int? ?? 0;
        _commentCount = videoDetails['commentCount'] as int? ?? 0;
        _isLiked = videoDetails['isLiked'] as bool? ?? false;
        
        // Load chapters if available
        if (videoDetails['chapters'] != null) {
          _chapters = List<Map<String, dynamic>>.from(videoDetails['chapters']);
        }
      });
    } catch (e) {
      debugPrint('Error loading video details: $e');
    }
  }

  void _playerListener() {
    if (_controller == null || !_isPlayerReady || !mounted) return;
    
    try {
      final position = _controller!.value.position;
      final duration = _controller!.metadata.duration;
      
      // Handle resume on first ready state
      if (_resumePosition != null && !_hasResumed) {
        _handleResume();
      }
      
      if (position.inSeconds > 0 && duration.inSeconds > 0) {
        final currentPosition = position.inSeconds;
        
        // Save progress frequently (every 3 seconds) to local DB
        // This marks the progress as dirty for sync
        if (currentPosition - _lastSavedPosition >= 3) {
          _saveProgressToLocal(currentPosition, duration.inSeconds);
          _lastSavedPosition = currentPosition;
        }
      }
    } catch (e) {
      debugPrint('Error in player listener: $e');
    }
  }

  Future<void> _saveProgressToLocal(int positionSeconds, int durationSeconds) async {
    if (_userId == null) return;
    
    try {
      // Save to local DB immediately (marks as dirty for sync)
      await _progressRepo.saveProgress(
        userId: _userId!,
        videoId: widget.videoId,
        positionSeconds: positionSeconds,
        durationSeconds: durationSeconds,
      );
      debugPrint('✅ Progress saved locally: $positionSeconds / $durationSeconds');
    } catch (e) {
      debugPrint('❌ Error saving progress: $e');
    }
  }

  Future<void> _toggleFavorite() async {
    if (_userId == null) return;
    
    try {
      // Toggle in local DB first (optimistic UI)
      final isFavorited = await _favoritesRepo.toggleFavorite(_userId!, widget.videoId);
      
      setState(() {
        _isFavorite = isFavorited;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isFavorited ? 'Added to favorites' : 'Removed from favorites'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _toggleLike() async {
    if (_userId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please login to like videos'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    // Store previous state for potential rollback
    final wasLiked = _isLiked;
    final oldCount = _likeCount;

    try {
      // Optimistic UI update
      setState(() {
        _isLiked = !_isLiked;
        _likeCount += _isLiked ? 1 : -1;
      });
      
      // TODO: Implement like API call when backend supports it
      // For now, we'll just update the UI optimistically
      // When API is available, call: await _apiService.toggleLike(widget.videoId);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isLiked ? 'Liked' : 'Unliked'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      // Revert on error
      setState(() {
        _isLiked = wasLiked;
        _likeCount = oldCount;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _shareVideo() async {
    try {
      final videoUrl = 'https://www.youtube.com/watch?v=${widget.videoId}';
      await Share.share(
        'Check out this video: ${widget.title}\n$videoUrl',
        subject: widget.title,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sharing: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _toggleCaptions() async {
    if (_controller == null || !_isPlayerReady || !mounted) return;
    
    // Save preference
    setState(() {
      _captionsEnabled = !_captionsEnabled;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('captions_enabled', _captionsEnabled);
    } catch (e) {
      debugPrint('Error saving caption preference: $e');
    }

    // Note: YouTube player's enableCaption flag can only be set at initialization
    // For current video, we show a message that the change will apply to next video
    // For immediate effect, we would need to reload the player, but that causes disposal issues
    // So we'll just save the preference and inform the user
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                _captionsEnabled ? Icons.closed_caption : Icons.closed_caption_off,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _captionsEnabled 
                      ? 'Captions enabled (will apply to next video)' 
                      : 'Captions disabled (will apply to next video)',
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Reload Now',
            textColor: Colors.white,
            onPressed: () => _reloadPlayerWithNewCaptionSetting(),
          ),
        ),
      );
    }
  }

  Future<void> _reloadPlayerWithNewCaptionSetting() async {
    if (_controller == null || !mounted) return;
    
    try {
      // Get current state
      final currentPosition = _controller!.value.position;
      final wasPlaying = _controller!.value.isPlaying;
      final currentVideoId = widget.videoId;
      
      // Set loading state
      setState(() {
        _isPlayerReady = false;
      });
      
      // Remove listener and dispose
      _controller!.removeListener(_playerListener);
      _controller!.dispose();
      
      // Wait a bit for disposal to complete
      await Future.delayed(const Duration(milliseconds: 200));
      
      if (!mounted) return;
      
      // Create new controller
      _controller = YoutubePlayerController(
        initialVideoId: currentVideoId,
        flags: YoutubePlayerFlags(
          autoPlay: wasPlaying,
          mute: false,
          enableCaption: _captionsEnabled,
          loop: false,
          isLive: false,
          forceHD: false,
        ),
      )..addListener(_playerListener);
      
      // Restore position when ready
      void restoreListener() {
        if (!mounted || _controller == null) return;
        
        if (_controller!.value.isReady) {
          if (currentPosition.inSeconds > 0) {
            _controller!.seekTo(currentPosition);
          }
          if (wasPlaying && !_controller!.value.isPlaying) {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted && _controller != null && !_controller!.value.isPlaying) {
                _controller!.play();
              }
            });
          }
          
          if (mounted) {
            setState(() {
              _isPlayerReady = true;
            });
          }
          
          _controller!.removeListener(restoreListener);
        }
      }
      
      _controller!.addListener(restoreListener);
      
    } catch (e) {
      debugPrint('Error reloading player: $e');
      if (mounted) {
        _initializePlayer();
        setState(() {
          _isPlayerReady = false;
        });
      }
    }
  }

  void _showSpeedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Playback Speed'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
            return RadioListTile<double>(
              title: Text('${speed}x'),
              value: speed,
              groupValue: _playbackSpeed,
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _playbackSpeed = value;
                  });
                  _controller?.setPlaybackRate(value);
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    const Text(
                      'Comments',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(),
              // Comments content
              Expanded(
                child: _commentCount > 0
                    ? ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _commentCount > 10 ? 10 : _commentCount,
                        itemBuilder: (context, index) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(context).primaryColor,
                                child: const Icon(Icons.person, color: Colors.white),
                              ),
                              title: Text('User ${index + 1}'),
                              subtitle: const Text(
                                'This is a sample comment. Comments feature will be fully implemented when backend API is available.',
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.thumb_up_outlined, size: 18),
                                onPressed: () {},
                              ),
                            ),
                          );
                        },
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.comment_outlined,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No comments yet',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Be the first to comment!',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[500],
                              ),
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton.icon(
                              onPressed: () {
                                // TODO: Implement add comment functionality
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Comment feature coming soon!'),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_comment),
                              label: const Text('Add Comment'),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _jumpToChapter(int startSeconds) {
    if (_controller != null) {
      _controller!.seekTo(Duration(seconds: startSeconds));
    }
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    
    if (hours > 0) {
      return '${hours}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(_captionsEnabled ? Icons.closed_caption : Icons.closed_caption_off),
            onPressed: _toggleCaptions,
            tooltip: _captionsEnabled ? 'Disable Captions' : 'Enable Captions',
          ),
          IconButton(
            icon: const Icon(Icons.speed),
            onPressed: _showSpeedDialog,
            tooltip: 'Playback Speed',
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareVideo,
            tooltip: 'Share',
          ),
        ],
      ),
      body: Column(
        children: [
          // YouTube Player with fixed aspect ratio
          AspectRatio(
            aspectRatio: 23 / 9,
            child: _controller == null
                ? Container(
                    color: Colors.black,
                    child: const Center(child: CircularProgressIndicator()),
                  )
                : YoutubePlayerBuilder(
                    onExitFullScreen: () {
                      // Player handles fullscreen automatically
                      // System UI will be restored automatically
                    },
                    player: YoutubePlayer(
                      controller: _controller!,
                      showVideoProgressIndicator: true,
                      progressIndicatorColor: Theme.of(context).primaryColor,
                      progressColors: ProgressBarColors(
                        playedColor: Theme.of(context).primaryColor,
                        handleColor: Theme.of(context).primaryColor,
                        bufferedColor: Colors.grey[300]!,
                        backgroundColor: Colors.grey[600]!,
                      ),
                      onReady: () {
                        setState(() {
                          _isPlayerReady = true;
                        });
                        // Handle resume after player is ready
                        if (_resumePosition != null && !_hasResumed) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _handleResume();
                          });
                        }
                      },
                    ),
                    builder: (context, player) => player,
                  ),
          ),
          // Scrollable content area
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Video Info
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  
                  // Action Buttons
                  Row(
                    children: [
                      // Like Button
                      IconButton(
                        icon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                              color: _isLiked ? Theme.of(context).primaryColor : null,
                            ),
                            if (_likeCount > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '$_likeCount',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                        onPressed: _toggleLike,
                        tooltip: 'Like',
                      ),
                      
                      // Comment Button
                      IconButton(
                        icon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.comment_outlined),
                            if (_commentCount > 0) ...[
                              const SizedBox(width: 4),
                              Text(
                                '$_commentCount',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                        onPressed: _showComments,
                        tooltip: 'Comments',
                      ),
                      
                      // Share Button
                      IconButton(
                        icon: const Icon(Icons.share),
                        onPressed: _shareVideo,
                        tooltip: 'Share',
                      ),
                      
                      const Spacer(),
                      
                      // Favorite Button
                      IconButton(
                        icon: Icon(
                          _isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: _isFavorite ? Colors.red : null,
                        ),
                        onPressed: _toggleFavorite,
                        tooltip: 'Favorite',
                      ),
                    ],
                  ),
                  const Divider(),
                  
                  // Description
                  if (widget.description != null) ...[
                  const Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                      widget.description!,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                    const SizedBox(height: 16),
                  ],
                  
                  // Chapters
                  if (_chapters.isNotEmpty) ...[
                    const Text(
                      'Chapters',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _chapters.length,
                        itemBuilder: (context, index) {
                          final chapter = _chapters[index];
                          final title = chapter['title'] as String? ?? 'Chapter ${index + 1}';
                          final startSeconds = chapter['startSeconds'] as int? ?? 0;
                          final endSeconds = chapter['endSeconds'] as int?;
                          
                          // Check if we're currently in this chapter
                          final isCurrentChapter = _controller != null &&
                              _isPlayerReady &&
                              _controller!.value.position.inSeconds >= startSeconds &&
                              (endSeconds == null || _controller!.value.position.inSeconds < endSeconds);
                          
                          return InkWell(
                            onTap: () => _jumpToChapter(startSeconds),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: isCurrentChapter
                                    ? Theme.of(context).primaryColor.withOpacity(0.1)
                                    : Colors.transparent,
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey[300]!,
                                    width: index < _chapters.length - 1 ? 1 : 0,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isCurrentChapter
                                        ? Icons.play_circle_filled
                                        : Icons.play_circle_outline,
                                    color: isCurrentChapter
                                        ? Theme.of(context).primaryColor
                                        : Colors.grey[600],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: TextStyle(
                                            fontWeight: isCurrentChapter
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            color: isCurrentChapter
                                                ? Theme.of(context).primaryColor
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatDuration(startSeconds),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: Colors.grey[400],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _progressSaveTimer?.cancel();
    
    // Save final progress before disposing
    if (_controller != null && _isPlayerReady && _userId != null) {
      try {
        final position = _controller!.value.position;
        final duration = _controller!.metadata.duration;
        if (position.inSeconds > 0 && duration.inSeconds > 0) {
          _saveProgressToLocal(position.inSeconds, duration.inSeconds);
        }
      } catch (e) {
        debugPrint('Error saving final progress: $e');
      }
    }
    
    // Remove listener before disposing
    _controller?.removeListener(_playerListener);
    // Dispose controller
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }
}
