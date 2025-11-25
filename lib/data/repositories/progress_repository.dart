import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../../core/network/api_service.dart';

class ProgressRepository {
  final AppDatabase _db;
  final ApiService _apiService;

  ProgressRepository(this._db, this._apiService);

  // Save progress: local first, then sync
  Future<void> saveProgress({
    required String userId,
    required String videoId,
    required int positionSeconds,
    required int durationSeconds,
  }) async {
    final id = '$userId-$videoId';
    final completedPercent = durationSeconds > 0
        ? (positionSeconds / durationSeconds * 100).clamp(0.0, 100.0)
        : 0.0;

    // Save to local database immediately
    await _db.into(_db.progressTable).insertOnConflictUpdate(
      ProgressTableCompanion(
        id: Value(id),
        userId: Value(userId),
        videoId: Value(videoId),
        positionSeconds: Value(positionSeconds),
        durationSeconds: Value(durationSeconds),
        completedPercent: Value(completedPercent),
        synced: const Value(false),
        updatedAt: Value(DateTime.now()),
      ),
    );

    // Try to sync with API (don't wait if offline)
    _syncProgress(userId, videoId, positionSeconds, durationSeconds);
  }

  // Get progress: local first
  Future<Map<String, dynamic>?> getProgress(String userId, String videoId) async {
    final id = '$userId-$videoId';
    final progress = await (_db.select(_db.progressTable)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();

    if (progress != null) {
      return {
        'positionSeconds': progress.positionSeconds,
        'durationSeconds': progress.durationSeconds,
        'completedPercent': progress.completedPercent,
      };
    }

    return null;
  }

  // Sync progress with API (background)
  Future<void> _syncProgress(
    String userId,
    String videoId,
    int positionSeconds,
    int durationSeconds,
  ) async {
    try {
      await _apiService.saveProgress(
        videoId: videoId,
        positionSeconds: positionSeconds,
        durationSeconds: durationSeconds,
      );

      // Mark as synced
      final id = '$userId-$videoId';
      await (_db.update(_db.progressTable)..where((t) => t.id.equals(id)))
          .write(ProgressTableCompanion(synced: const Value(true)));
    } catch (e) {
      // If sync fails, it will be retried later
      // Progress is already saved locally
    }
  }

  // Sync all unsynced progress
  Future<void> syncAllUnsynced(String userId) async {
    final unsynced = await (_db.select(_db.progressTable)
          ..where((t) => t.userId.equals(userId) & t.synced.equals(false)))
        .get();

    for (final progress in unsynced) {
      try {
        await _apiService.saveProgress(
          videoId: progress.videoId,
          positionSeconds: progress.positionSeconds,
          durationSeconds: progress.durationSeconds,
        );

        await (_db.update(_db.progressTable)
              ..where((t) => t.id.equals(progress.id)))
            .write(ProgressTableCompanion(synced: const Value(true)));
      } catch (e) {
        // Continue with next item
      }
    }
  }
}

