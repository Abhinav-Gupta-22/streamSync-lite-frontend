import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../../core/network/api_service.dart';
import 'dart:convert';

class FavoritesRepository {
  final AppDatabase _db;
  final ApiService _apiService;

  FavoritesRepository(this._db, this._apiService);

  // Toggle favorite: local first, then sync
  Future<bool> toggleFavorite(String userId, String videoId) async {
    final id = '$userId-$videoId';
    
    // Check local first
    final existing = await (_db.select(_db.favoritesTable)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();

    bool isFavorited;
    if (existing != null) {
      // Remove from local
      await (_db.delete(_db.favoritesTable)..where((t) => t.id.equals(id))).go();
      isFavorited = false;
    } else {
      // Add to local
      await _db.into(_db.favoritesTable).insert(
        FavoritesTableCompanion(
          id: Value(id),
          userId: Value(userId),
          videoId: Value(videoId),
          synced: const Value(false),
        ),
      );
      isFavorited = true;
    }

    // Try to sync with API
    _syncFavorite(userId, videoId, isFavorited);

    return isFavorited;
  }

  // Check if video is favorited: local first
  Future<bool> isFavorited(String userId, String videoId) async {
    final id = '$userId-$videoId';
    final favorite = await (_db.select(_db.favoritesTable)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return favorite != null;
  }

  // Get all favorites: local first
  Future<List<String>> getFavoriteVideoIds(String userId) async {
    final favorites = await (_db.select(_db.favoritesTable)
          ..where((t) => t.userId.equals(userId)))
        .get();
    return favorites.map((f) => f.videoId).toList();
  }

  // Sync favorite with API
  Future<void> _syncFavorite(String userId, String videoId, bool isFavorited) async {
    try {
      await _apiService.toggleFavorite(videoId);
      
      // Mark as synced
      final id = '$userId-$videoId';
      if (isFavorited) {
        await (_db.update(_db.favoritesTable)..where((t) => t.id.equals(id)))
            .write(FavoritesTableCompanion(synced: const Value(true)));
      }
    } catch (e) {
      // If sync fails, add to sync queue
      await _addToSyncQueue('toggleFavorite', {
        'userId': userId,
        'videoId': videoId,
        'isFavorited': isFavorited,
      });
    }
  }

  // Sync all unsynced favorites
  Future<void> syncAllUnsynced(String userId) async {
    final unsynced = await (_db.select(_db.favoritesTable)
          ..where((t) => t.userId.equals(userId) & t.synced.equals(false)))
        .get();

    for (final favorite in unsynced) {
      try {
        await _apiService.toggleFavorite(favorite.videoId);
        await (_db.update(_db.favoritesTable)
              ..where((t) => t.id.equals(favorite.id)))
            .write(FavoritesTableCompanion(synced: const Value(true)));
      } catch (e) {
        // Continue with next
      }
    }
  }

  Future<void> _addToSyncQueue(String action, Map<String, dynamic> data) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    await _db.into(_db.syncQueueTable).insert(
      SyncQueueTableCompanion(
        id: Value(id),
        action: Value(action),
        data: Value(jsonEncode(data)),
      ),
    );
  }
}

