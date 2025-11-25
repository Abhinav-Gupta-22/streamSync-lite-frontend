import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../data/repositories/notifications_repository.dart';
import '../../core/network/api_service.dart';

// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // This will be called when app is in background
  // Note: We can't access the repository here, so we'll save it when app opens
  print('Background message received: ${message.messageId}');
}

class PushNotificationService {
  final NotificationsRepository _notificationsRepository;
  final ApiService _apiService;
  final FlutterLocalNotificationsPlugin _localNotifications;
  String? _currentUserId;
  
  // Callback for when a new notification is received
  Function()? onNotificationReceived;

  PushNotificationService(
    this._notificationsRepository,
    this._apiService,
  ) : _localNotifications = FlutterLocalNotificationsPlugin() {
    _initializeLocalNotifications();
    _setupFirebaseMessaging();
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        // Handle notification tap
      },
    );
  }

  Future<void> _setupFirebaseMessaging() async {
    // Request permissions
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Set up background message handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // Handle notification taps when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      // Check if app was opened from a notification
      final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTap(initialMessage);
      }
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('Foreground message received: ${message.messageId}');
    
    // Show local notification when app is in foreground
    final notification = message.notification;
    if (notification != null) {
      await _localNotifications.show(
        message.hashCode,
        notification.title ?? 'Notification',
        notification.body ?? '',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'streamsync_channel',
            'StreamSync Notifications',
            channelDescription: 'Notifications for StreamSync app',
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    }

    // Save notification to local database
    if (_currentUserId != null) {
      try {
        await _notificationsRepository.saveNotificationFromPush(
          userId: _currentUserId!,
          id: message.data['notificationId'] ?? 
              message.messageId ?? 
              DateTime.now().millisecondsSinceEpoch.toString(),
          title: notification?.title ?? message.data['title'] ?? 'Notification',
          body: notification?.body ?? message.data['body'] ?? '',
          type: message.data['type'],
          metadata: message.data.isNotEmpty ? message.data : null,
        );
        
        // Update badge count
        final unreadCount = await _notificationsRepository.getUnreadCount(_currentUserId!);
        await updateBadgeCount(unreadCount);
        
        // Notify listeners that a new notification was received
        onNotificationReceived?.call();
      } catch (e) {
        print('Error saving notification: $e');
      }
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    // Navigate to relevant screen based on notification data
    // This will be handled by the app's navigation system
  }

  // Register FCM token with backend
  Future<void> registerToken(String userId) async {
    _currentUserId = userId;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        final platform = Platform.isAndroid ? 'android' : (Platform.isIOS ? 'ios' : 'web');
        await _apiService.registerFcmToken(userId, token, platform: platform);
        print('FCM token registered: $token');
      }

      // Listen for token refresh
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        final platform = Platform.isAndroid ? 'android' : (Platform.isIOS ? 'ios' : 'web');
        await _apiService.registerFcmToken(userId, newToken, platform: platform);
        print('FCM token refreshed: $newToken');
      });
    } catch (e) {
      print('Error registering FCM token: $e');
    }
  }

  // Unregister FCM token
  Future<void> unregisterToken(String userId) async {
    _currentUserId = null;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _apiService.deleteFcmToken(userId, token: token);
      }
    } catch (e) {
      print('Error unregistering FCM token: $e');
    }
  }

  // Update badge count
  Future<void> updateBadgeCount(int count) async {
    try {
      // Request permission for Android
      await _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      
      // Update badge count (iOS)
      // Note: Android badge support depends on launcher
      // For iOS, we can use the notification plugin's badge support
      // For Android, badges are typically handled by the launcher
    } catch (e) {
      print('Error updating badge count: $e');
    }
  }
}

