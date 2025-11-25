import 'dart:io';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:streamsync_lite/core/constants/api_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

@singleton
class ApiService {
  late final Dio _dio;
  static const String _tokenKey = 'auth_token';

  // Constructor for dependency injection
  ApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        headers: {
          'Content-Type': ApiConstants.contentType,
        },
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
      ),
    );

    // Add interceptors for logging
    _dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        error: true,
        logPrint: (object) {
          // Print to console for debugging
          print(object);
        },
      ),
    );

    // Load token from SharedPreferences on initialization
    _loadTokenFromStorage();
  }

  // Load token from SharedPreferences
  Future<void> _loadTokenFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      if (token != null && token.isNotEmpty) {
        setAuthToken(token);
      }
    } catch (e) {
      // Ignore errors during initialization
      print('Error loading token from storage: $e');
    }
  }

  // Set authorization token
  void setAuthToken(String token) {
    _dio.options.headers[ApiConstants.authorization] =
        '${ApiConstants.bearer} $token';
    // Also save to SharedPreferences for persistence
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_tokenKey, token);
    });
  }

  // Clear authorization token
  void clearAuthToken() {
    _dio.options.headers.remove(ApiConstants.authorization);
    // Also remove from SharedPreferences
    SharedPreferences.getInstance().then((prefs) {
      prefs.remove(_tokenKey);
    });
  }

  // Ensure token is loaded (call this before making authenticated requests)
  Future<void> ensureTokenLoaded() async {
    if (!_dio.options.headers.containsKey(ApiConstants.authorization)) {
      await _loadTokenFromStorage();
    }
  }

  // Register user
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.register,
        data: {
          'email': email,
          'password': password,
          'name': name,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Login user
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.login,
        data: {
          'email': email,
          'password': password,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Update user profile
  Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? email,
  }) async {
    try {
      await ensureTokenLoaded();
      final data = <String, dynamic>{'name': name};
      if (email != null && email.isNotEmpty) {
        data['email'] = email;
      }
      
      final response = await _dio.patch(
        '/auth/profile',
        data: data,
      );
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get latest videos
  Future<List<Map<String, dynamic>>> getLatestVideos({
    int limit = 10,
    int offset = 0,
  }) async {
    try {
      final response = await _dio.get(
        ApiConstants.latestVideos,
        queryParameters: {
          'limit': limit,
          'offset': offset,
        },
      );
      
      // Handle different response formats
      if (response.data == null) {
        return [];
      }
      
      // If response.data is already a List
      if (response.data is List) {
        final dataList = response.data as List;
        return List<Map<String, dynamic>>.from(
          dataList.map((item) => item as Map<String, dynamic>),
        );
      }
      
      // If response.data is a Map with 'data' key
      if (response.data is Map) {
        final dataMap = response.data as Map;
        if (dataMap.containsKey('data')) {
          final data = dataMap['data'];
          if (data is List) {
            return List<Map<String, dynamic>>.from(
              data.map((item) => item as Map<String, dynamic>),
            );
          }
        }
      }
      
      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      throw 'Error parsing videos: $e';
    }
  }

  // Get video details
  Future<Map<String, dynamic>> getVideoDetails(String videoId) async {
    try {
      await ensureTokenLoaded();
      final response = await _dio.get('${ApiConstants.videoDetails}/$videoId');
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Save video progress
  Future<Map<String, dynamic>> saveProgress({
    required String videoId,
    required int positionSeconds,
    required int durationSeconds,
  }) async {
    try {
      await ensureTokenLoaded();
      final response = await _dio.post(
        ApiConstants.saveProgress,
        data: {
          'videoId': videoId,
          'positionSeconds': positionSeconds,
          'durationSeconds': durationSeconds,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Toggle favorite video
  Future<Map<String, dynamic>> toggleFavorite(String videoId) async {
    try {
      await ensureTokenLoaded();
      final response = await _dio.post('${ApiConstants.toggleFavorite}/$videoId/favorite');
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Get notifications
  Future<List<Map<String, dynamic>>> getNotifications({
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      await ensureTokenLoaded();
      final response = await _dio.get(
        ApiConstants.notifications,
        queryParameters: {
          'limit': limit,
          'offset': offset,
        },
      );
      
      // Handle different response formats
      if (response.data == null) {
        return [];
      }
      
      // If response.data is already a List
      if (response.data is List) {
        final dataList = response.data as List;
        return List<Map<String, dynamic>>.from(
          dataList.map((item) => item as Map<String, dynamic>),
        );
      }
      
      // If response.data is a Map with 'data' key
      if (response.data is Map) {
        final dataMap = response.data as Map;
        if (dataMap.containsKey('data')) {
          final data = dataMap['data'];
          if (data is List) {
            return List<Map<String, dynamic>>.from(
              data.map((item) => item as Map<String, dynamic>),
            );
          }
        }
      }
      
      return [];
    } on DioException catch (e) {
      throw _handleError(e);
    } catch (e) {
      throw 'Error parsing notifications: $e';
    }
  }

  // Mark notification as read
  Future<void> markNotificationRead(String notificationId) async {
    try {
      await ensureTokenLoaded();
      await _dio.post(
        ApiConstants.markNotificationRead,
        data: {'id': notificationId},
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Mark all notifications as read
  Future<void> markAllNotificationsRead() async {
    try {
      await ensureTokenLoaded();
      final notifications = await getNotifications();
      final unreadIds = notifications
          .where((n) => !(n['isRead'] ?? false))
          .map((n) => n['id'] as String)
          .toList();
      
      if (unreadIds.isNotEmpty) {
        await _dio.post(
          ApiConstants.markNotificationRead,
          data: {'ids': unreadIds},
        );
      }
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Delete notification
  Future<void> deleteNotification(String notificationId) async {
    try {
      await ensureTokenLoaded();
      await _dio.delete('${ApiConstants.deleteNotification}/$notificationId');
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Send test notification
  Future<Map<String, dynamic>> sendTestNotification({
    required String title,
    required String body,
  }) async {
    try {
      await ensureTokenLoaded();
      final response = await _dio.post(
        ApiConstants.sendTestNotification,
        data: {
          'title': title,
          'body': body,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Register FCM token
  Future<void> registerFcmToken(String userId, String fcmToken, {String? platform}) async {
    try {
      await ensureTokenLoaded();
      // Determine platform if not provided
      final platformValue = platform ?? _getPlatform();
      await _dio.post(
        '${ApiConstants.registerFcmToken}/$userId/fcmToken',
        data: {
          'token': fcmToken,
          'platform': platformValue,
        },
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Delete FCM token
  Future<void> deleteFcmToken(String userId, {String? token}) async {
    try {
      await ensureTokenLoaded();
      if (token != null) {
        await _dio.delete(
          '${ApiConstants.deleteFcmToken}/$userId/fcmToken',
          data: {'token': token},
        );
      } else {
        await _dio.delete('${ApiConstants.deleteFcmToken}/$userId/fcmToken');
      }
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  String _getPlatform() {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) return 'web';
    return 'unknown';
  }

  // Handle errors
  String _handleError(DioException error) {
    print('🔴 API Error Details:');
    print('Type: ${error.type}');
    print('Message: ${error.message}');
    print('URL: ${error.requestOptions.uri}');
    
    if (error.response != null) {
      // Server responded with error
      final statusCode = error.response?.statusCode;
      final message = error.response?.data?['message'] ?? 
                     error.response?.data?['error'] ?? 
                     'An error occurred';
      
      print('Status Code: $statusCode');
      print('Response: ${error.response?.data}');
      
      if (statusCode == 400) {
        return message;
      } else if (statusCode == 401) {
        return 'Invalid credentials';
      } else if (statusCode == 409) {
        return 'User already exists';
      } else if (statusCode == 500) {
        return 'Server error. Please try again later';
      } else {
        return message;
      }
    } else if (error.type == DioExceptionType.connectionTimeout ||
               error.type == DioExceptionType.receiveTimeout ||
               error.type == DioExceptionType.sendTimeout) {
      return 'Connection timeout. Make sure:\n1. Backend is running (npm run start:dev)\n2. Windows Firewall allows Node.js\n3. Backend is listening on 0.0.0.0:3000';
    } else if (error.type == DioExceptionType.connectionError) {
      return 'Cannot connect to server at ${error.requestOptions.uri}.\n\nTroubleshooting:\n1. Is backend running? Check terminal\n2. Test in browser: http://localhost:3000/api/health\n3. Windows Firewall may be blocking connection\n4. For Android emulator, backend must listen on 0.0.0.0';
    } else {
      return 'Error: ${error.message}\n\nCheck:\n1. Backend is running\n2. Correct URL: ${ApiConstants.baseUrl}\n3. Network connectivity';
    }
  }
}

