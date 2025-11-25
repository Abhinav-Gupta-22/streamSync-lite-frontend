import 'package:drift/drift.dart';
import 'dart:convert';
import '../database/app_database.dart';
import '../../core/network/api_service.dart';

class NotificationsRepository {
  final AppDatabase _db;
  final ApiService _apiService;

  NotificationsRepository(this._db, this._apiService);

  // Get notifications: local first, then sync
  Future<List<Map<String, dynamic>>> getNotifications({
    int limit = 50,
    bool forceRefresh = false,
    String? userId,
  }) async {
    if (userId == null) return [];

    // If not forcing refresh, try local cache first
    if (!forceRefresh) {
      final cached = await (_db.select(_db.notificationsTable)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(limit))
          .get();

      if (cached.isNotEmpty) {
        return cached.map((n) => _notificationToMap(n)).toList();
      }
    }

    // Fetch from API and cache
    try {
      final apiNotifications = await _apiService.getNotifications(limit: limit);

      // Save to local database
      for (final notif in apiNotifications) {
        // Check if notification already exists locally to preserve read status
        final existing = await (_db.select(_db.notificationsTable)
              ..where((t) => t.id.equals(notif['id'] as String)))
            .getSingleOrNull();
        
        // Preserve local read status if notification already exists
        final isRead = existing?.isRead ?? (notif['isRead'] as bool? ?? false);
        
        // Parse receivedAt - use existing if available, otherwise use API value or current time
        DateTime? receivedAt;
        if (existing?.receivedAt != null) {
          receivedAt = existing!.receivedAt;
        } else if (notif['receivedAt'] != null) {
          try {
            receivedAt = DateTime.parse(notif['receivedAt'] as String);
          } catch (e) {
            receivedAt = DateTime.now();
          }
        } else {
          // New notification - set receivedAt to now
          receivedAt = DateTime.now();
        }
        
        // Parse createdAt - use existing if available, otherwise use API value
        DateTime createdAt;
        if (existing?.createdAt != null) {
          createdAt = existing!.createdAt;
        } else if (notif['createdAt'] != null) {
          if (notif['createdAt'] is DateTime) {
            createdAt = notif['createdAt'] as DateTime;
          } else {
            try {
              createdAt = DateTime.parse(notif['createdAt'] as String);
            } catch (e) {
              createdAt = DateTime.now();
            }
          }
        } else {
          createdAt = DateTime.now();
        }
        
        await _db.into(_db.notificationsTable).insertOnConflictUpdate(
          NotificationsTableCompanion(
            id: Value(notif['id'] as String),
            userId: Value(userId),
            title: Value(notif['title'] as String),
            body: Value(notif['body'] as String),
            type: Value(notif['type'] as String?),
            metadata: Value(notif['metadata'] != null ? jsonEncode(notif['metadata']) : null),
            isRead: Value(isRead), // Preserve local read status
            isDeleted: const Value(false),
            synced: const Value(true),
            receivedAt: Value(receivedAt),
            createdAt: Value(createdAt),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      // Return from local DB to ensure we have the correct read status
      final cached = await (_db.select(_db.notificationsTable)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(limit))
          .get();

      return cached.map((n) => _notificationToMap(n)).toList();
    } catch (e) {
      // If API fails, return cached data
      final cached = await (_db.select(_db.notificationsTable)
            ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
            ..limit(limit))
          .get();

      return cached.map((n) => _notificationToMap(n)).toList();
    }
  }

  // Get unread count: local only (fast)
  Future<int> getUnreadCount(String userId) async {
    final count = await (_db.selectOnly(_db.notificationsTable, distinct: true)
          ..addColumns([_db.notificationsTable.id.count()])
          ..where(_db.notificationsTable.userId.equals(userId) &
              _db.notificationsTable.isRead.equals(false) &
              _db.notificationsTable.isDeleted.equals(false)))
        .getSingle();

    return count.read(_db.notificationsTable.id.count()) ?? 0;
  }

  // Mark as read: local first, then sync
  Future<void> markAsRead(String userId, String notificationId) async {
    // Update local immediately
    await (_db.update(_db.notificationsTable)
          ..where((t) => t.id.equals(notificationId)))
        .write(NotificationsTableCompanion(
      isRead: const Value(true),
      updatedAt: Value(DateTime.now()),
    ));

    // Try to sync
    try {
      await _apiService.markNotificationRead(notificationId);
    } catch (e) {
      // If sync fails, add to sync queue
      await _addToSyncQueue('markNotificationRead', {
        'userId': userId,
        'notificationId': notificationId,
      });
    }
  }

  // Mark all as read: local first, then sync
  Future<void> markAllAsRead(String userId) async {
    // Update local immediately
    await (_db.update(_db.notificationsTable)
          ..where((t) => t.userId.equals(userId) & t.isRead.equals(false)))
        .write(NotificationsTableCompanion(
      isRead: const Value(true),
      updatedAt: Value(DateTime.now()),
    ));

    // Try to sync
    try {
      await _apiService.markAllNotificationsRead();
    } catch (e) {
      // If sync fails, it's okay - local state is updated
    }
  }

  // Delete notification: local first, then sync
  Future<void> deleteNotification(String userId, String notificationId) async {
    // Mark as deleted locally (soft delete)
    await (_db.update(_db.notificationsTable)
          ..where((t) => t.id.equals(notificationId)))
        .write(NotificationsTableCompanion(
      isDeleted: const Value(true),
      synced: const Value(false),
      updatedAt: Value(DateTime.now()),
    ));

    // Try to sync
    try {
      await _apiService.deleteNotification(notificationId);
      // Mark as synced
      await (_db.update(_db.notificationsTable)
            ..where((t) => t.id.equals(notificationId)))
          .write(NotificationsTableCompanion(synced: const Value(true)));
    } catch (e) {
      // If sync fails, add to sync queue
      await _addToSyncQueue('deleteNotification', {
        'userId': userId,
        'notificationId': notificationId,
      });
    }
  }

  // Save notification from push: local only (backend handles sending)
  Future<void> saveNotificationFromPush({
    required String userId,
    required String id,
    required String title,
    required String body,
    String? type,
    Map<String, dynamic>? metadata,
  }) async {
    await _db.into(_db.notificationsTable).insertOnConflictUpdate(
      NotificationsTableCompanion(
        id: Value(id),
        userId: Value(userId),
        title: Value(title),
        body: Value(body),
        type: Value(type),
        metadata: Value(metadata != null ? jsonEncode(metadata) : null),
        isRead: const Value(false),
        isDeleted: const Value(false),
        synced: const Value(true), // Already from backend
        receivedAt: Value(DateTime.now()),
        createdAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Map<String, dynamic> _notificationToMap(NotificationsTableData notification) {
    return {
      'id': notification.id,
      'title': notification.title,
      'body': notification.body,
      'type': notification.type,
      'metadata': notification.metadata != null
          ? jsonDecode(notification.metadata!)
          : null,
      'isRead': notification.isRead,
      'isDeleted': notification.isDeleted,
      'receivedAt': notification.receivedAt?.toIso8601String(),
      'createdAt': notification.createdAt.toIso8601String(),
    };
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

