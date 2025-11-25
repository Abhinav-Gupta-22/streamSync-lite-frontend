import 'dart:io';

class ApiConstants {
  static const String _remoteBaseUrl = 'https://stream-sync-lite-backend.vercel.app';

  // Allow local builds to opt back into the LAN backend by defining
  // `--dart-define=USE_LOCAL_BACKEND=true`
  static const bool _useLocalBackend =
      bool.fromEnvironment('USE_LOCAL_BACKEND', defaultValue: false);

  static String get baseUrl {
    if (!_useLocalBackend) {
      return _remoteBaseUrl;
    }

    if (Platform.isAndroid) {
      return 'https://stream-sync-lite-backend.vercel.app';
    } else if (Platform.isIOS) {
      return 'http://localhost:3000/api';
    } else {
      return 'http://localhost:3000/api';
    }
  }
  
  // Auth Endpoints
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  
  // Video Endpoints
  static const String latestVideos = '/videos/latest';
  static const String videoDetails = '/videos';
  static const String saveProgress = '/videos/progress';
  static const String toggleFavorite = '/videos';
  
  // User Endpoints
  static const String registerFcmToken = '/users';
  static const String deleteFcmToken = '/users';
  
  // Notification Endpoints
  static const String notifications = '/notifications';
  static const String sendTestNotification = '/notifications/send-test';
  static const String markNotificationRead = '/notifications/mark-read';
  static const String deleteNotification = '/notifications';
  
  // Headers
  static const String contentType = 'application/json';
  static const String authorization = 'Authorization';
  static const String bearer = 'Bearer';
}
