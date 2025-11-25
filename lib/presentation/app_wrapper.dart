import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streamsync_lite/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:streamsync_lite/features/auth/presentation/pages/splash_page.dart';
import 'package:streamsync_lite/features/auth/presentation/pages/login_page.dart';
import 'package:streamsync_lite/presentation/main_app.dart';

/// App wrapper that handles authentication state and routing
/// Prevents need to login again if user is already authenticated
class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key});

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> {
  @override
  void initState() {
    super.initState();
    debugPrint('AppWrapper: initState called');
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        debugPrint('AppWrapper Listener: State changed to ${state.runtimeType}');
        
        if (state is AuthAuthenticated) {
          debugPrint('AppWrapper Listener: Navigating to MainApp');
          // Use addPostFrameCallback to ensure navigation happens after build
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const MainApp()),
                (route) => false,
              );
            }
          });
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        buildWhen: (previous, current) {
          // Always rebuild on state changes
          debugPrint('AppWrapper buildWhen: ${previous.runtimeType} -> ${current.runtimeType}');
          return true;
        },
        builder: (context, state) {
          // Debug logging
          debugPrint('AppWrapper Builder: Current auth state: ${state.runtimeType}');
          
          // Show splash screen while checking auth status
          if (state is AuthInitial || state is AuthLoading) {
            debugPrint('AppWrapper: Showing SplashPage');
            return const SplashPage();
          }
          
          // User is authenticated - show main app
          if (state is AuthAuthenticated) {
            debugPrint('AppWrapper: User authenticated, showing MainApp');
            return const MainApp();
          }
          
          // User is not authenticated - show login page
          if (state is AuthUnauthenticated) {
            debugPrint('AppWrapper: User unauthenticated, showing LoginPage');
            return const LoginPage();
          }
          
          // Error state - show login page with error message
          if (state is AuthError) {
            debugPrint('AppWrapper: Auth error: ${state.message}, showing LoginPage');
            return LoginPage();
          }
          
          // Fallback to login page
          debugPrint('AppWrapper: Fallback to LoginPage');
          return const LoginPage();
        },
      ),
    );
  }
}

