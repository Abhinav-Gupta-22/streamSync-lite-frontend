# Offline-First Integration Guide

This guide explains how to integrate the offline-first architecture with local ORM caching and push notifications.

## Architecture Overview

The app uses **Drift** (SQLite ORM) for local caching with the following strategy:

1. **Read**: Check local database first, fetch from API if needed
2. **Write**: Save to local database immediately (optimistic UI)
3. **Sync**: Background sync when online
4. **Conflict Resolution**: Last-Write-Wins by `updatedAt`

## Database Tables

- **VideosTable**: Cached video metadata
- **ProgressTable**: Video watch progress
- **FavoritesTable**: User favorite videos
- **NotificationsTable**: Received notifications
- **SyncQueueTable**: Queued sync operations

## Setup

### 1. Run Code Generation

```bash
cd frontend
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

### 2. Initialize Database in main.dart

```dart
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/core/services/offline_sync_service.dart';
import 'package:streamsync_lite/core/services/push_notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp();
  await configureDependencies(); // This registers all dependencies
  
  // Get services from DI
  final offlineSync = getIt<OfflineSyncService>();
  final pushService = getIt<PushNotificationService>();
  
  // Start auto-sync when app starts (if user is logged in)
  // offlineSync.syncAll(userId);
  
  runApp(const App());
}
```

## Usage Examples

### Home Feed (Offline-First Videos)

```dart
import 'package:streamsync_lite/data/repositories/videos_repository.dart';
import 'package:streamsync_lite/core/di/injection.dart';

class HomeFeedPage extends StatefulWidget {
  @override
  _HomeFeedPageState createState() => _HomeFeedPageState();
}

class _HomeFeedPageState extends State<HomeFeedPage> {
  final VideosRepository _videosRepo = getIt<VideosRepository>();
  List<Map<String, dynamic>> _videos = [];
  
  @override
  void initState() {
    super.initState();
    _loadVideos();
  }
  
  Future<void> _loadVideos({bool forceRefresh = false}) async {
    // This will:
    // 1. Return cached videos immediately if available
    // 2. Fetch from API in background
    // 3. Update cache and UI
    final videos = await _videosRepo.getLatestVideos(
      limit: 10,
      forceRefresh: forceRefresh,
    );
    
    setState(() {
      _videos = videos;
    });
  }
  
  Future<void> _toggleFavorite(int index) async {
    final video = _videos[index];
    final userId = 'current-user-id'; // Get from auth state
    final videoId = video['videoId'] as String;
    
    // This saves locally immediately, then syncs with API
    final isFavorited = await _favoritesRepo.toggleFavorite(userId, videoId);
    
    setState(() {
      _videos[index]['isFavorite'] = isFavorited;
    });
  }
}
```

### Video Player (Progress Tracking)

```dart
import 'package:streamsync_lite/data/repositories/progress_repository.dart';
import 'package:streamsync_lite/core/di/injection.dart';

class VideoPlayerPage extends StatefulWidget {
  final String videoId;
  
  @override
  _VideoPlayerPageState createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  final ProgressRepository _progressRepo = getIt<ProgressRepository>();
  final String userId = 'current-user-id';
  
  @override
  void initState() {
    super.initState();
    _loadProgress();
  }
  
  Future<void> _loadProgress() async {
    final progress = await _progressRepo.getProgress(userId, widget.videoId);
    if (progress != null) {
      // Resume from last position
      final position = progress['positionSeconds'] as int;
      // Set video player position
    }
  }
  
  void _onPositionChanged(int positionSeconds, int durationSeconds) {
    // Save progress locally immediately (optimistic)
    _progressRepo.saveProgress(
      userId: userId,
      videoId: widget.videoId,
      positionSeconds: positionSeconds,
      durationSeconds: durationSeconds,
    );
    // Sync happens in background automatically
  }
}
```

### Notifications (Local Persistence + Badge Counts)

```dart
import 'package:streamsync_lite/data/repositories/notifications_repository.dart';
import 'package:streamsync_lite/core/services/push_notification_service.dart';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:badges/badges.dart';

class NotificationsPage extends StatefulWidget {
  @override
  _NotificationsPageState createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final NotificationsRepository _notificationsRepo = getIt<NotificationsRepository>();
  final PushNotificationService _pushService = getIt<PushNotificationService>();
  final String userId = 'current-user-id';
  
  List<Map<String, dynamic>> _notifications = [];
  int _unreadCount = 0;
  
  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _updateBadgeCount();
  }
  
  Future<void> _loadNotifications({bool forceRefresh = false}) async {
    // Loads from local cache first, then syncs with API
    final notifications = await _notificationsRepo.getNotifications(
      limit: 50,
      forceRefresh: forceRefresh,
      userId: userId,
    );
    
    setState(() {
      _notifications = notifications;
    });
    
    _updateBadgeCount();
  }
  
  Future<void> _updateBadgeCount() async {
    // Fast local query for badge count
    final count = await _notificationsRepo.getUnreadCount(userId);
    setState(() {
      _unreadCount = count;
    });
    
    // Update badge on device
    await _pushService.updateBadgeCount(count);
  }
  
  Future<void> _deleteNotification(String id) async {
    // Deletes locally immediately (soft delete), then syncs
    await _notificationsRepo.deleteNotification(userId, id);
    
    setState(() {
      _notifications.removeWhere((n) => n['id'] == id);
    });
    
    _updateBadgeCount();
  }
  
  Future<void> _markAsRead(String id) async {
    // Updates locally immediately, then syncs
    await _notificationsRepo.markAsRead(userId, id);
    
    setState(() {
      final index = _notifications.indexWhere((n) => n['id'] == id);
      if (index != -1) {
        _notifications[index]['isRead'] = true;
      }
    });
    
    _updateBadgeCount();
  }
  
  // Swipe to delete (using flutter_slidable)
  Widget _buildNotificationTile(Map<String, dynamic> notification) {
    return Slidable(
      endActionPane: ActionPane(
        motion: const StretchMotion(),
        children: [
          SlidableAction(
            onPressed: (_) => _deleteNotification(notification['id']),
            icon: Icons.delete,
            backgroundColor: Colors.red,
            label: 'Delete',
          ),
        ],
      ),
      child: ListTile(
        title: Text(notification['title']),
        subtitle: Text(notification['body']),
        trailing: notification['isRead'] == false
            ? const Icon(Icons.circle, size: 8, color: Colors.blue)
            : null,
        onTap: () => _markAsRead(notification['id']),
      ),
    );
  }
}
```

### Push Notifications Setup

```dart
import 'package:streamsync_lite/core/services/push_notification_service.dart';
import 'package:streamsync_lite/core/di/injection.dart';

// In your auth service or after login:
Future<void> onUserLogin(String userId) async {
  final pushService = getIt<PushNotificationService>();
  
  // Register FCM token with backend
  await pushService.registerToken(userId);
}

// On logout:
Future<void> onUserLogout(String userId) async {
  final pushService = getIt<PushNotificationService>();
  
  // Unregister FCM token
  await pushService.unregisterToken(userId);
}
```

### Sync Service

```dart
import 'package:streamsync_lite/core/services/offline_sync_service.dart';
import 'package:streamsync_lite/core/di/injection.dart';

// Sync all pending data when app comes online
Future<void> syncWhenOnline(String userId) async {
  final syncService = getIt<OfflineSyncService>();
  await syncService.syncAll(userId);
}

// Call this:
// - On app start (if user is logged in)
// - When network connectivity is restored
// - After login
```

## Key Features

### ✅ Offline-First
- All data is cached locally
- App works offline
- Automatic sync when online

### ✅ Optimistic UI
- Actions update UI immediately
- Background sync handles API calls
- No waiting for network requests

### ✅ Push Notifications
- Backend sends via Firebase Admin SDK
- Client persists notifications locally
- Badge counts update automatically
- Swipe-delete supported

### ✅ Sync Queue
- Failed actions are queued
- Automatic retry when online
- Max 3 retries per action

## Testing Offline Mode

1. Load app with internet
2. Navigate through features
3. Turn off internet/airplane mode
4. App should still work with cached data
5. Turn internet back on
6. Sync happens automatically

## Notes

- Database is created automatically on first run
- All repositories handle offline gracefully
- Sync happens in background (non-blocking)
- Badge counts are fast local queries
- Notifications persist even after app restart

