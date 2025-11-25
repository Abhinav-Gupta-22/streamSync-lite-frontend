import 'package:dio/dio.dart';
import 'dart:io';

/// Test connection to backend from different addresses
class ConnectionTest {
  static Future<void> testConnections() async {
    final dio = Dio();
    final testUrls = [
      'http://localhost:3000/api/health',
      'http://10.0.2.2:3000/api/health',
      'http://127.0.0.1:3000/api/health',
    ];

    print('🔍 Testing backend connections...\n');

    for (final url in testUrls) {
      try {
        print('Testing: $url');
        final response = await dio.get(
          url,
          options: Options(
            connectTimeout: const Duration(seconds: 3),
            receiveTimeout: const Duration(seconds: 3),
          ),
        );
        print('✅ SUCCESS: $url - Status: ${response.statusCode}\n');
      } catch (e) {
        print('❌ FAILED: $url - ${e.toString()}\n');
      }
    }
  }
}

