import 'package:flutter/material.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:streamsync_lite/core/network/api_service.dart';
import 'package:streamsync_lite/features/video_player/presentation/pages/video_player_page.dart';

class HomeFeedPage extends StatefulWidget {
  const HomeFeedPage({super.key});

  @override
  State<HomeFeedPage> createState() => _HomeFeedPageState();
}

class _HomeFeedPageState extends State<HomeFeedPage> {
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  final ApiService _apiService = ApiService();
  final List<Map<String, dynamic>> _videos = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  Future<void> _loadVideos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    
    try {
      final videos = await _apiService.getLatestVideos(limit: 10);
      // Parse date strings to DateTime objects
      final parsedVideos = videos.map((video) {
        final videoMap = Map<String, dynamic>.from(video);
        if (videoMap['publishedAt'] != null) {
          if (videoMap['publishedAt'] is String) {
            try {
              videoMap['publishedAt'] = DateTime.parse(videoMap['publishedAt'] as String);
            } catch (e) {
              videoMap['publishedAt'] = null;
            }
          }
        }
        return videoMap;
      }).toList();
      
      setState(() {
        _videos.clear();
        _videos.addAll(parsedVideos);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
    _refreshController.refreshCompleted();
  }

  Future<void> _toggleFavorite(int index) async {
    try {
      final video = _videos[index];
      final videoId = video['videoId'] as String?;
      if (videoId == null) return;

      final response = await _apiService.toggleFavorite(videoId);
      // Use the actual response from API to update state
      final isFavorited = response['favorited'] as bool? ?? false;
      setState(() {
        _videos[index]['isFavorite'] = isFavorited;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  String _formatDuration(int? seconds) {
    if (seconds == null) return 'N/A';
    final duration = Duration(seconds: seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);
    
    if (hours > 0) {
      return '${hours}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'N/A';
    return DateFormat('MMM d, yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Latest Videos'),
        actions: [
          // IconButton(
          //   icon: const Icon(Icons.search),
          //   onPressed: () {
          //     // TODO: Implement search
          //   },
          // ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Error loading videos',
                        style: TextStyle(color: Colors.grey[600], fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[500], fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadVideos,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _videos.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.video_library_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No videos available',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _loadVideos,
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                    )
              : SmartRefresher(
                  controller: _refreshController,
                  onRefresh: _loadVideos,
                  enablePullDown: true,
                  header: const WaterDropMaterialHeader(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: _videos.length,
                    itemBuilder: (context, index) {
                      final video = _videos[index];
                      return _VideoCard(
                        video: video,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => VideoPlayerPage(
                                videoId: video['videoId'] ?? '',
                                title: video['title'] ?? '',
                                description: video['description'],
                                thumbnailUrl: video['thumbnailUrl'],
                              ),
                            ),
                          );
                        },
                        onLongPress: () {
                          _showVideoOptions(context, video);
                        },
                        onFavoriteToggle: () => _toggleFavorite(index),
                        onShare: () => _shareVideo(video),
                        onViewDetails: () => _showVideoDetails(video),
                        formatDuration: _formatDuration,
                        formatDate: _formatDate,
                      );
                    },
                  ),
                ),
    );
  }

  Future<void> _shareVideo(Map<String, dynamic> video) async {
    try {
      final videoId = video['videoId'] as String? ?? '';
      final title = video['title'] as String? ?? 'Untitled';
      final videoUrl = 'https://www.youtube.com/watch?v=$videoId';
      await Share.share(
        'Check out this video: $title\n$videoUrl',
        subject: title,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sharing: ${e.toString()}')),
        );
      }
    }
  }

  void _showVideoDetails(Map<String, dynamic> video) {
    final videoId = video['videoId'] as String? ?? '';
    final title = video['title'] as String? ?? 'Untitled';
    final description = video['description'] as String? ?? 'No description available';
    final channelId = video['channelId'] as String? ?? 'Unknown Channel';
    final thumbnailUrl = video['thumbnailUrl'] as String? ?? '';
    final publishedAtValue = video['publishedAt'];
    DateTime? publishedAt;
    if (publishedAtValue is DateTime) {
      publishedAt = publishedAtValue;
    } else if (publishedAtValue is String) {
      try {
        publishedAt = DateTime.parse(publishedAtValue);
      } catch (e) {
        publishedAt = null;
      }
    }
    final duration = video['durationSeconds'] as int?;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (thumbnailUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 400,
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: CachedNetworkImage(
                        imageUrl: thumbnailUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              if (thumbnailUrl.isNotEmpty) const SizedBox(height: 16),
              _DetailRow(label: 'Channel', value: channelId),
              const SizedBox(height: 8),
              _DetailRow(
                label: 'Published',
                value: publishedAt != null
                    ? DateFormat('MMM d, yyyy').format(publishedAt)
                    : 'N/A',
              ),
              if (duration != null) ...[
                const SizedBox(height: 8),
                _DetailRow(
                  label: 'Duration',
                  value: _formatDuration(duration),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Description',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VideoPlayerPage(
                    videoId: videoId,
                    title: title,
                    description: description,
                    thumbnailUrl: thumbnailUrl,
                  ),
                ),
              );
            },
            child: const Text('Watch'),
          ),
        ],
      ),
    );
  }

  void _showVideoOptions(BuildContext context, Map<String, dynamic> video) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                video['isFavorite'] == true ? Icons.favorite : Icons.favorite_border,
                color: video['isFavorite'] == true ? Colors.red : null,
              ),
              title: Text(video['isFavorite'] == true ? 'Remove from Favorites' : 'Add to Favorites'),
              onTap: () {
                Navigator.pop(context);
                final videoId = video['videoId'] as String?;
                if (videoId != null) {
                  _apiService.toggleFavorite(videoId).then((response) {
                    final isFavorited = response['favorited'] as bool? ?? false;
                    // Update the video in the list
                    final index = _videos.indexWhere((v) => v['videoId'] == videoId);
                    if (index != -1) {
                      setState(() {
                        _videos[index]['isFavorite'] = isFavorited;
                      });
                    }
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isFavorited ? 'Added to favorites' : 'Removed from favorites'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                  }).catchError((e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: ${e.toString()}')),
                      );
                    }
                  });
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('View Details'),
              onTap: () {
                Navigator.pop(context);
                _showVideoDetails(video);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Share'),
              onTap: () {
                Navigator.pop(context);
                _shareVideo(video);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    );
  }
}

class _VideoCard extends StatelessWidget {
  final Map<String, dynamic> video;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onFavoriteToggle;
  final VoidCallback onShare;
  final VoidCallback onViewDetails;
  final String Function(int?) formatDuration;
  final String Function(DateTime?) formatDate;

  const _VideoCard({
    required this.video,
    required this.onTap,
    required this.onLongPress,
    required this.onFavoriteToggle,
    required this.onShare,
    required this.onViewDetails,
    required this.formatDuration,
    required this.formatDate,
  });

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = video['thumbnailUrl'] ?? '';
    final title = video['title'] ?? 'Untitled';
    final channelId = video['channelId'] ?? '';
    final publishedAtValue = video['publishedAt'];
    // Parse publishedAt if it's a string
    DateTime? publishedAt;
    if (publishedAtValue is DateTime) {
      publishedAt = publishedAtValue;
    } else if (publishedAtValue is String) {
      try {
        publishedAt = DateTime.parse(publishedAtValue);
      } catch (e) {
        publishedAt = null;
      }
    }
    final duration = video['durationSeconds'];
    final isFavorite = video['isFavorite'] ?? false;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CachedNetworkImage(
                    imageUrl: thumbnailUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 640, // Limit memory usage
                    memCacheHeight: 360, // 16:9 aspect ratio at reasonable size
                    maxWidthDiskCache: 1280, // Limit disk cache size
                    maxHeightDiskCache: 720,
                    placeholder: (context, url) => Container(
                      color: Colors.grey[300],
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey[300],
                      child: const Icon(Icons.error, size: 32),
                    ),
                    fadeInDuration: const Duration(milliseconds: 200),
                    fadeOutDuration: const Duration(milliseconds: 100),
                  ),
                ),
                if (duration != null)
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        formatDuration(duration),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          channelId,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatDate(publishedAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : null,
                    ),
                    onPressed: onFavoriteToggle,
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'favorite',
                        child: Row(
                          children: [
                            Icon(
                              isFavorite ? Icons.favorite : Icons.favorite_border,
                              size: 20,
                              color: isFavorite ? Colors.red : null,
                            ),
                            const SizedBox(width: 8),
                            Text(isFavorite ? 'Remove from Favorites' : 'Add to Favorites'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'details',
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 20),
                            SizedBox(width: 8),
                            Text('View Details'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'share',
                        child: Row(
                          children: [
                            Icon(Icons.share, size: 20),
                            SizedBox(width: 8),
                            Text('Share'),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      switch (value) {
                        case 'favorite':
                          onFavoriteToggle();
                          break;
                        case 'details':
                          onViewDetails();
                          break;
                        case 'share':
                          onShare();
                          break;
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

