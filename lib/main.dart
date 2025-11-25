import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:streamsync_lite/core/di/injection.dart';
import 'package:streamsync_lite/presentation/app.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Setup Dependency Injection
  await configureDependencies();
  
  runApp(const App());
}
