import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'd1_config.dart';

class D1Service {
  static final D1Service _instance = D1Service._internal();
  factory D1Service() => _instance;
  D1Service._internal();

  String? _jwtToken;

  /// Cek apakah user sudah login (memiliki JWT token)
  bool get isLoggedIn => _jwtToken != null && _jwtToken!.isNotEmpty;

  /// Set JWT token setelah login berhasil
  void setToken(String? token) {
    _jwtToken = token;
  }

  /// Hapus JWT token saat logout
  void clearToken() {
    _jwtToken = null;
  }

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      "Content-Type": "application/json",
    };
    // Prioritaskan JWT token jika tersedia
    if (_jwtToken != null && _jwtToken!.isNotEmpty) {
      headers["Authorization"] = "Bearer $_jwtToken";
    } else if (D1Config.apiKey.isNotEmpty) {
      headers["X-API-Key"] = D1Config.apiKey;
    }
    return headers;
  }

  Future<List<dynamic>> query(String sql, {List<dynamic>? params, int retries = 1}) async {
    for (int attempt = 0; attempt <= retries; attempt++) {
      try {
        final response = await http.post(
          Uri.parse("${D1Config.baseUrl}/query"),
          headers: _buildHeaders(),
          body: jsonEncode({
            "sql": sql,
            "params": params ?? [],
          }),
        ).timeout(const Duration(seconds: 30));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          return data['results'] ?? [];
        }

        final errorData = jsonDecode(response.body);
        final message = errorData['message'] ?? "Gagal menjalankan query";

        if (errorData['code'] == 'RLS_DENIED') {
          throw D1Exception(message, code: 'RLS_DENIED');
        }

        throw D1Exception(message);
      } on D1Exception {
        rethrow;
      } catch (_) {
        if (attempt == retries) rethrow;
        await Future.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
    throw D1Exception("Gagal menjalankan query setelah ${retries + 1} percobaan");
  }

  /// Khusus untuk proses Login
  Future<Map<String, dynamic>> login(String identifier, String password, {String? deviceId, String? deviceName}) async {
    debugPrint("DEBUG: Memulai login ke ${D1Config.baseUrl}/login");
    try {
      final response = await http.post(
        Uri.parse("${D1Config.baseUrl}/login"),
        headers: {"Content-Type": "application/json", "X-API-Key": D1Config.apiKey},
        body: jsonEncode({
          "identifier": identifier,
          "password": password,
          "deviceId": deviceId,
          "deviceName": deviceName,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        final errorData = jsonDecode(response.body);
        return {
          "success": false,
          "message": errorData['message'] ?? "Login gagal (Status ${response.statusCode})"
        };
      }
    } catch (e) {
      debugPrint("DEBUG: Error Login: $e");
      return {
        "success": false,
        "message": "Kesalahan koneksi. Periksa koneksi internet Anda."
      };
    }
  }

  /// Mengunduh backup database (SQLite file)
  /// NOTE: API key via query parameter tidak ideal secara security,
  /// tapi diperlukan karena browser download tidak bisa set header.
  /// Solusi jangka panjang: implement signed temporary URL.
  Future<void> downloadBackup() async {
    try {
      final String url = "${D1Config.baseUrl}/backup?api_key=${D1Config.apiKey}";
      final uri = Uri.parse(url);
      
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw "Tidak bisa membuka tautan backup.";
      }
    } catch (e) {
      debugPrint("Error downloadBackup: $e");
      rethrow;
    }
  }

  /// Ganti password via Worker (PBKDF2 — aman)
  Future<Map<String, dynamic>> changePassword(String oldPassword, String newPassword) async {
    try {
      final response = await http.post(
        Uri.parse("${D1Config.baseUrl}/change-password"),
        headers: _buildHeaders(),
        body: jsonEncode({
          "oldPassword": oldPassword,
          "newPassword": newPassword,
        }),
      ).timeout(const Duration(seconds: 15));
      return jsonDecode(response.body);
    } catch (e) {
      return {"success": false, "message": "Kesalahan koneksi. Periksa koneksi internet Anda."};
    }
  }

  /// Enkripsi data melalui Worker (AES-GCM)
  Future<String> encrypt(String data) async {
    try {
      final response = await http.post(
        Uri.parse("${D1Config.baseUrl}/encrypt"),
        headers: _buildHeaders(),
        body: jsonEncode({"data": data}),
      );
      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        return result['encrypted'] ?? data;
      }
      return data;
    } catch (e) {
      debugPrint("Encrypt error: $e");
      return data;
    }
  }

  /// Dekripsi data melalui Worker (AES-GCM)
  Future<String> decrypt(String encrypted) async {
    try {
      final response = await http.post(
        Uri.parse("${D1Config.baseUrl}/decrypt"),
        headers: _buildHeaders(),
        body: jsonEncode({"encrypted": encrypted}),
      );
      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        return result['data'] ?? encrypted;
      }
      return encrypted;
    } catch (e) {
      debugPrint("Decrypt error: $e");
      return encrypted;
    }
  }

  /// Mengunggah file ke Cloudflare R2 via Worker Bridge
  Future<Map<String, dynamic>> uploadFile(List<int> bytes, String fileName) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse("${D1Config.baseUrl}/upload"),
      );

      final headers = _buildHeaders();
      headers.remove("Content-Type");
      request.headers.addAll(headers);

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
        ),
      );

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        final data = jsonDecode(response.body);
        return {
          "success": false,
          "message": data['message'] ?? "Gagal upload (Status ${response.statusCode})"
        };
      }
    } catch (e) {
      return {
        "success": false,
        "message": "Kesalahan upload. Periksa koneksi internet Anda."
      };
    }
  }
}

class D1Exception implements Exception {
  final String message;
  final String? code;

  D1Exception(this.message, {this.code});

  @override
  String toString() => code != null ? '[$code] $message' : message;
}
