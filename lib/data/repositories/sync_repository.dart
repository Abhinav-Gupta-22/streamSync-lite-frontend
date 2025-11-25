import 'package:drift/drift.dart';
import 'dart:convert';
import '../database/app_database.dart';
import '../../core/network/api_service.dart';

class SyncRepository {
  final AppDatabase _db;
  final ApiService _apiService;

  SyncRepository(this._db, this._apiService);

  // Process sync queue when back online
  Future<void> syncAll(String userId) async {
    final queue = await (_db.select(_db.syncQueueTable)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    for (final item in queue) {
      try {
        final data = jsonDecode(item.data) as Map<String, dynamic>;
        
        switch (item.action) {
          case 'saveProgress':
            await _apiService.saveProgress(
              videoId: data['videoId'] as String,
              positionSeconds: data['positionSeconds'] as int,
              durationSeconds: data['durationSeconds'] as int,
            );
            break;
          
          case 'toggleFavorite':
            await _apiService.toggleFavorite(data['videoId'] as String);
            break;
          
          case 'deleteNotification':
            await _apiService.deleteNotification(data['notificationId'] as String);
            break;
          
          case 'markNotificationRead':
            await _apiService.markNotificationRead(data['notificationId'] as String);
            break;
        }

        // Remove from queue on success
        await (_db.delete(_db.syncQueueTable)..where((t) => t.id.equals(item.id))).go();
      } catch (e) {
        // Update retry count
        await (_db.update(_db.syncQueueTable)..where((t) => t.id.equals(item.id)))
            .write(SyncQueueTableCompanion(
          retryCount: Value(item.retryCount + 1),
          lastRetryAt: Value(DateTime.now()),
        ));

        // Remove if retried too many times (max 3)
        if (item.retryCount >= 3) {
          await (_db.delete(_db.syncQueueTable)..where((t) => t.id.equals(item.id))).go();
        }
      }
    }
  }
}

