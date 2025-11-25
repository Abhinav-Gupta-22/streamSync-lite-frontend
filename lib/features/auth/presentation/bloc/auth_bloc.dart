import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';
import 'package:streamsync_lite/core/network/api_service.dart';
import 'package:streamsync_lite/core/services/push_notification_service.dart';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'auth_event.dart';
part 'auth_state.dart';

@injectable
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final ApiService _apiService;
  static const String _tokenKey = 'auth_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userNameKey = 'user_name';
  static const String _userEmailKey = 'user_email';
  static const String _userIdKey = 'user_id';

  AuthBloc(this._apiService) : super(const AuthInitial()) {
    on<CheckAuthStatus>(_onCheckAuthStatus);
    on<LoginRequested>(_onLoginRequested);
    on<RegisterRequested>(_onRegisterRequested);
    on<LogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    // Emit loading state to show splash screen
    emit(const AuthLoading());
    
    try {
      // Minimum delay to ensure splash screen is visible (2 seconds)
      await Future.delayed(const Duration(seconds: 2));
      
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      
      if (token != null && token.isNotEmpty) {
        final userId = prefs.getString(_userIdKey);
        final userName = prefs.getString(_userNameKey);
        if (userId != null && userName != null) {
          _apiService.setAuthToken(token);
          
          // Register FCM token if not already registered
          try {
            final pushService = getIt<PushNotificationService>();
            await pushService.registerToken(userId);
          } catch (e) {
            debugPrint('Error registering FCM token: $e');
          }
          
          emit(AuthAuthenticated(
            userId: userId,
            name: userName,
            token: token,
          ));
          return;
        }
      }
      emit(const AuthUnauthenticated());
    } catch (e) {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(
    LoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final response = await _apiService.login(
        email: event.email,
        password: event.password,
      );

      final token = response['accessToken'] as String?;
      final refreshToken = response['refreshToken'] as String?;
      final user = response['user'] as Map<String, dynamic>?;
      
      if (token != null && user != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, token);
        if (refreshToken != null) {
          await prefs.setString(_refreshTokenKey, refreshToken);
        }
        await prefs.setString(_userIdKey, user['id'] as String);
        await prefs.setString(_userNameKey, user['name'] as String);
        await prefs.setString(_userEmailKey, user['email'] as String);
        
        _apiService.setAuthToken(token);
        
        // Register FCM token for push notifications
        try {
          final pushService = getIt<PushNotificationService>();
          await pushService.registerToken(user['id'] as String);
        } catch (e) {
          debugPrint('Error registering FCM token: $e');
        }
        
        debugPrint('AuthBloc: Login successful, emitting AuthAuthenticated');
        emit(AuthAuthenticated(
          userId: user['id'] as String,
          name: user['name'] as String,
          token: token,
        ));
        debugPrint('AuthBloc: AuthAuthenticated state emitted');
      } else {
        emit(const AuthError('Invalid response from server'));
      }
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onRegisterRequested(
    RegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final response = await _apiService.register(
        email: event.email,
        password: event.password,
        name: event.name,
      );

      final token = response['accessToken'] as String?;
      final refreshToken = response['refreshToken'] as String?;
      final user = response['user'] as Map<String, dynamic>?;
      
      if (token != null && user != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, token);
        if (refreshToken != null) {
          await prefs.setString(_refreshTokenKey, refreshToken);
        }
        await prefs.setString(_userIdKey, user['id'] as String);
        await prefs.setString(_userNameKey, user['name'] as String);
        await prefs.setString(_userEmailKey, user['email'] as String);
        
        _apiService.setAuthToken(token);
        
        // Register FCM token for push notifications
        try {
          final pushService = getIt<PushNotificationService>();
          await pushService.registerToken(user['id'] as String);
        } catch (e) {
          debugPrint('Error registering FCM token: $e');
        }
        
        emit(AuthAuthenticated(
          userId: user['id'] as String,
          name: user['name'] as String,
          token: token,
        ));
      } else {
        emit(const AuthError('Invalid response from server'));
      }
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onLogoutRequested(
    LogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_refreshTokenKey);
      await prefs.remove(_userIdKey);
      await prefs.remove(_userNameKey);
      await prefs.remove(_userEmailKey);
      
      _apiService.clearAuthToken();
      
      // Unregister FCM token
      try {
        final prefs = await SharedPreferences.getInstance();
        final userId = prefs.getString(_userIdKey);
        if (userId != null) {
          final pushService = getIt<PushNotificationService>();
          await pushService.unregisterToken(userId);
        }
      } catch (e) {
        debugPrint('Error unregistering FCM token: $e');
      }
      
      emit(const AuthUnauthenticated());
    } catch (e) {
      emit(const AuthUnauthenticated());
    }
  }
}
