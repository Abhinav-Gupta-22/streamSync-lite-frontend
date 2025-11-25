import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:streamsync_lite/core/theme/app_theme.dart';
import 'package:streamsync_lite/core/theme/theme_manager.dart';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:streamsync_lite/presentation/app_wrapper.dart';

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final ThemeManager _themeManager;

  @override
  void initState() {
    super.initState();
    _themeManager = ThemeManager.instance;
  }

  @override
  void dispose() {
    // Don't dispose singleton
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeManager,
      builder: (context, child) {
        return BlocProvider(
          create: (context) {
            final authBloc = getIt<AuthBloc>();
            authBloc.add(const CheckAuthStatus());
            return authBloc;
          },
          child: MaterialApp(
            title: 'StreamSync Lite',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _themeManager.themeMode,
            home: const AppWrapper(),
          ),
        );
      },
    );
  }
}
