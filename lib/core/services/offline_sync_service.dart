import '../../data/repositories/sync_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/favorites_repository.dart';

class OfflineSyncService {
  final SyncRepository _syncRepository;
  final ProgressRepository _progressRepository;
  final FavoritesRepository _favoritesRepository;

  OfflineSyncService(
    this._syncRepository,
    this._progressRepository,
    this._favoritesRepository,
  );

  // Sync all unsynced data (call this when app comes online or on app start)
  Future<void> syncAll(String userId) async {
    try {
      // Sync progress
      await _progressRepository.syncAllUnsynced(userId);
      
      // Sync favorites
      await _favoritesRepository.syncAllUnsynced(userId);
      
      // Sync queue (any other pending actions)
      await _syncRepository.syncAll(userId);
    } catch (e) {
      // Log error but don't throw - data is already saved locally
      print('Sync error: $e');
    }
  }
}

