import 'package:injectable/injectable.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/videos_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/favorites_repository.dart';
import '../../data/repositories/notifications_repository.dart';
import '../../data/repositories/sync_repository.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/network/api_service.dart';

@module
abstract class DatabaseModule {
  @singleton
  AppDatabase get appDatabase => AppDatabase();

  @singleton
  VideosRepository videosRepository(AppDatabase db, ApiService apiService) =>
      VideosRepository(db, apiService);

  @singleton
  ProgressRepository progressRepository(AppDatabase db, ApiService apiService) =>
      ProgressRepository(db, apiService);

  @singleton
  FavoritesRepository favoritesRepository(AppDatabase db, ApiService apiService) =>
      FavoritesRepository(db, apiService);

  @singleton
  NotificationsRepository notificationsRepository(
    AppDatabase db,
    ApiService apiService,
  ) =>
      NotificationsRepository(db, apiService);

  @singleton
  SyncRepository syncRepository(AppDatabase db, ApiService apiService) =>
      SyncRepository(db, apiService);

  @singleton
  OfflineSyncService offlineSyncService(
    SyncRepository syncRepo,
    ProgressRepository progressRepo,
    FavoritesRepository favoritesRepo,
  ) =>
      OfflineSyncService(syncRepo, progressRepo, favoritesRepo);

  @singleton
  PushNotificationService pushNotificationService(
    NotificationsRepository notificationsRepo,
    ApiService apiService,
  ) =>
      PushNotificationService(notificationsRepo, apiService);
}

