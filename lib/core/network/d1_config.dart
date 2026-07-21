import 'dart:math';
import 'package:flutter/foundation.dart';

class D1Config {
  static const String _envBaseUrl = String.fromEnvironment('D1_BASE_URL');
  static const String _envApiKey = String.fromEnvironment('D1_API_KEY');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kDebugMode) return 'http://localhost:8787';
    return '';
  }

  static String get apiKey {
    if (_envApiKey.isNotEmpty) return _envApiKey;
    if (kDebugMode) return _generateDevKey();
    return '';
  }

  static String _generateDevKey() {
    final random = Random();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return 'dev_${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
  }

  static bool get isConfigured => baseUrl.isNotEmpty && baseUrl.startsWith('http');
}
