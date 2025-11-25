import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/data/database/app_database.dart';
import 'package:streamsync_lite/data/repositories/progress_repository.dart';
import 'package:streamsync_lite/data/repositories/favorites_repository.dart';
import 'package:streamsync_lite/features/video_player/presentation/pages/video_player_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  final AppDatabase _db = getIt<AppDatabase>();
  final ProgressRepository _progressRepo = getIt<ProgressRepository>();
  final FavoritesRepository _favoritesRepo = getIt<FavoritesRepository>();
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  
  List<Map<String, dynamic>> _cachedVideos = [];
  bool _isLoading = true;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadUserId();
  }

  Future<void> _loadUserId() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getString('user_id');
    await _loadCachedVideos();
  }

  Future<void> _loadCachedVideos() async {
    setState(() => _isLoading = true);
    
    try {
      // Load all cached videos from local database
      final cachedVideos = await (_db.select(_db.videosTable)
            ..orderBy([(t) => OrderingTerm.desc(t.cachedAt)]))
          .get();

      // Enrich with progress and favorite status
      final enrichedVideos = <Map<String, dynamic>>[];
      
      for (final video in cachedVideos) {
        final videoMap = {
          'videoId': video.videoId,
          'title': video.title,
          'description': video.description,
          'thumbnailUrl': video.thumbnailUrl,
          'channelId': video.channelId,
          'publishedAt': video.publishedAt,
          'durationSeconds': video.durationSeconds,
          'cachedAt': video.cachedAt,
          'updatedAt': video.updatedAt,
        };

        // Add progress status if available
        if (_userId != null) {
          final progress = await _progressRepo.getProgress(_userId!, video.videoId);
          if (progress != null) {
            videoMap['hasProgress'] = true;
            videoMap['progressSeconds'] = progress['positionSeconds'];
            videoMap['progressPercent'] = progress['completedPercent'];
          } else {
            videoMap['hasProgress'] = false;
          }

          // Add favorite status
          final isFavorited = await _favoritesRepo.isFavorited(_userId!, video.videoId);
          videoMap['isFavorite'] = isFavorited;
        }

        enrichedVideos.add(videoMap);
      }

      setState(() {
        _cachedVideos = enrichedVideos;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading cached videos: $e');
      setState(() {
        _isLoading = false;
      });
    }
    _refreshController.refreshCompleted();
  }

  Future<void> _clearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Cache'),
        content: Text(
          'Are you sure you want to clear all cached video metadata?\n\n'
          'This will remove ${_cachedVideos.length} cached video(s).\n'
          'Your progress and favorites will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        // Delete all cached videos from database
        await (_db.delete(_db.videosTable)).go();
        
        setState(() {
          _cachedVideos.clear();
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cache cleared successfully'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error clearing cache: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _openVideoPlayer(Map<String, dynamic> video) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VideoPlayerPage(
          videoId: video['videoId'] as String,
          title: video['title'] as String,
          description: video['description'] as String?,
          thumbnailUrl: video['thumbnailUrl'] as String,
        ),
      ),
    );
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

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return DateFormat('MMM d, yyyy').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads & Cache'),
        actions: [
          if (_cachedVideos.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearCache,
              tooltip: 'Clear Cache',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _cachedVideos.isEmpty
              ? SmartRefresher(
                  controller: _refreshController,
                  onRefresh: _loadCachedVideos,
                  enablePullDown: true,
                  header: const WaterDropMaterialHeader(),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.download_outlined,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No cached videos',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            'Video metadata will be cached here for offline access when you watch videos',
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 14,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : SmartRefresher(
                  controller: _refreshController,
                  onRefresh: _loadCachedVideos,
                  enablePullDown: true,
                  header: const WaterDropMaterialHeader(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: _cachedVideos.length,
                    itemBuilder: (context, index) {
                      final video = _cachedVideos[index];
                      final hasProgress = video['hasProgress'] as bool? ?? false;
                      final progressPercent = video['progressPercent'] as double? ?? 0.0;
                      final isFavorite = video['isFavorite'] as bool? ?? false;
                      final cachedAt = video['cachedAt'] as DateTime;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: InkWell(
                          onTap: () => _openVideoPlayer(video),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Thumbnail
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Stack(
                                    children: [
                                      CachedNetworkImage(
                                        imageUrl: video['thumbnailUrl'] as String,
                                        width: 120,
                                        height: 90,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 240,
                                        memCacheHeight: 180,
                                        placeholder: (context, url) => Container(
                                          width: 120,
                                          height: 90,
                                          color: Colors.grey[300],
                                          child: const Center(
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          ),
                                        ),
                                        errorWidget: (context, url, error) => Container(
                                          width: 120,
                                          height: 90,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.video_library, size: 40),
                                        ),
                                      ),
                                      // Progress indicator overlay
                                      if (hasProgress && progressPercent > 0)
                                        Positioned(
                                          bottom: 0,
                                          left: 0,
                                          right: 0,
                                          child: Container(
                                            height: 3,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withOpacity(0.3),
                                            ),
                                            child: FractionallySizedBox(
                                              alignment: Alignment.centerLeft,
                                              widthFactor: progressPercent / 100,
                                              child: Container(
                                                color: Theme.of(context).primaryColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // Video Info
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Title
                                      Text(
                                        video['title'] as String,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      // Status badges
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          // Cached status
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.blue.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.cloud_done,
                                                  size: 12,
                                                  color: Colors.blue[700],
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Cached',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: Colors.blue[700],
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          // Favorite status
                                          if (isFavorite)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.red.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.favorite,
                                                    size: 12,
                                                    color: Colors.red[700],
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'Favorite',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: Colors.red[700],
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          // Progress status
                                          if (hasProgress)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.green.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.play_circle_outline,
                                                    size: 12,
                                                    color: Colors.green[700],
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${progressPercent.toStringAsFixed(0)}%',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: Colors.green[700],
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      // Metadata
                                      Row(
                                        children: [
                                          if (video['durationSeconds'] != null) ...[
                                            Icon(
                                              Icons.access_time,
                                              size: 12,
                                              color: Colors.grey[600],
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              _formatDuration(video['durationSeconds'] as int?),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                          ],
                                          Icon(
                                            Icons.calendar_today,
                                            size: 12,
                                            color: Colors.grey[600],
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Cached ${_formatDate(cachedAt)}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Chevron
                                Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey[400],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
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
