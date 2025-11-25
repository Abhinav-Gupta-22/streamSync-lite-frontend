import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../../core/network/api_service.dart';

class VideosRepository {
  final AppDatabase _db;
  final ApiService _apiService;

  VideosRepository(this._db, this._apiService);

  // Get videos: local first, then sync with API
  Future<List<Map<String, dynamic>>> getLatestVideos({
    int limit = 10,
    bool forceRefresh = false,
  }) async {
    // If not forcing refresh, try local cache first
    if (!forceRefresh) {
      final cachedVideos = await _db.select(_db.videosTable)
        ..orderBy([(t) => OrderingTerm.desc(t.publishedAt)])
        ..limit(limit);
      
      final videos = await cachedVideos.get();
      if (videos.isNotEmpty) {
        // Return cached videos immediately
        return videos.map((v) => _videoToMap(v)).toList();
      }
    }

    // Fetch from API and cache
    try {
      final apiVideos = await _apiService.getLatestVideos(limit: limit);
      
      // Save to local database
      for (final video in apiVideos) {
        await _db.into(_db.videosTable).insertOnConflictUpdate(
          VideosTableCompanion(
            videoId: Value(video['videoId'] as String),
            title: Value(video['title'] as String),
            description: Value(video['description'] as String?),
            thumbnailUrl: Value(video['thumbnailUrl'] as String),
            channelId: Value(video['channelId'] as String),
            publishedAt: Value(
              video['publishedAt'] is DateTime
                  ? video['publishedAt'] as DateTime
                  : DateTime.parse(video['publishedAt'] as String),
            ),
            durationSeconds: Value(video['durationSeconds'] as int?),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      return apiVideos;
    } catch (e) {
      // If API fails, return cached data
      final cachedVideos = await _db.select(_db.videosTable)
        ..orderBy([(t) => OrderingTerm.desc(t.publishedAt)])
        ..limit(limit);
      
      final videos = await cachedVideos.get();
      return videos.map((v) => _videoToMap(v)).toList();
    }
  }

  // Get video by ID: local first
  Future<Map<String, dynamic>?> getVideoById(String videoId) async {
    final video = await (_db.select(_db.videosTable)
          ..where((t) => t.videoId.equals(videoId)))
        .getSingleOrNull();

    if (video != null) {
      return _videoToMap(video);
    }

    // Try API if not in cache
    try {
      return await _apiService.getVideoDetails(videoId);
    } catch (e) {
      return null;
    }
  }

  Map<String, dynamic> _videoToMap(VideosTableData video) {
    return {
      'videoId': video.videoId,
      'title': video.title,
      'description': video.description,
      'thumbnailUrl': video.thumbnailUrl,
      'channelId': video.channelId,
      'publishedAt': video.publishedAt.toIso8601String(),
      'durationSeconds': video.durationSeconds,
    };
  }
}

