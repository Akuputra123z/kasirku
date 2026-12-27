import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_cache.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isNetworkError;

  ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

class ApiClient {
  static const tokenKey = 'kasirku_auth_token';
  static const _baseUrlKey = 'kasirku_base_url';
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mejakas.com',
  );
  static String get defaultBaseUrl => _envBaseUrl;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  late final Dio _dio;
  String _baseUrl = defaultBaseUrl;
  String? _token;

  ApiClient() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_baseUrlKey);
    if (kReleaseMode &&
        (savedUrl == null ||
            savedUrl.contains('127.0.0.1') ||
            savedUrl.contains('10.0.2.2') ||
            savedUrl.contains('localhost') ||
            savedUrl.contains('kasir.linkaspace.com'))) {
      _baseUrl = defaultBaseUrl;
      await prefs.setString(_baseUrlKey, _baseUrl);
    } else {
      _baseUrl = savedUrl ?? defaultBaseUrl;
    }
    try {
      if (kIsWeb) {
        _token = prefs.getString(tokenKey);
      } else {
        _token = await _storage.read(key: tokenKey);
      }
    } catch (_) {
      // Storage rusak / tidak terbaca: anggap belum login.
      _token = null;
    }
    _applyConfig();
  }

  Future<void> setBaseUrl(String url) async {
    var cleaned = url.trim();
    if (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    _baseUrl = cleaned.isEmpty ? defaultBaseUrl : cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, _baseUrl);
    _applyConfig();
  }

  Future<void> setToken(String? token) async {
    _token = token;
    if (token == null || token.isEmpty) {
      await LocalCache.clearAll();
    }
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      if (token == null || token.isEmpty) {
        await prefs.remove(tokenKey);
      } else {
        await prefs.setString(tokenKey, token);
      }
    } else {
      try {
        if (token == null || token.isEmpty) {
          await _storage.delete(key: tokenKey);
        } else {
          await _storage.write(key: tokenKey, value: token);
        }
      } catch (_) {}
    }
    _applyConfig();
  }

  void _applyConfig() {
    _dio.options.baseUrl = '$_baseUrl/api/v1';
    if (_token != null && _token!.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $_token';
    } else {
      _dio.options.headers.remove('Authorization');
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        path,
        data: data,
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, dynamic> fields,
    String? filePath,
    Uint8List? fileBytes,
    String? fileName,
    String fileField = 'image',
  }) async {
    try {
      final map = <String, dynamic>{};
      fields.forEach((key, value) {
        if (value != null) {
          map[key] = value;
        }
      });
      if (fileBytes != null && fileBytes.isNotEmpty) {
        final safeName = (fileName != null && fileName.contains('.'))
            ? fileName
            : 'upload.jpg';
        map[fileField] = MultipartFile.fromBytes(
          fileBytes,
          filename: safeName,
        );
      } else if (filePath != null && filePath.isNotEmpty) {
        map[fileField] = await MultipartFile.fromFile(
          filePath,
          filename: fileName,
        );
      }

      final res = await _dio.post<Map<String, dynamic>>(
        path,
        data: FormData.fromMap(map),
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        path,
        data: data,
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> delete(String path) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>(path);
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  ApiException _handleError(DioException e) {
    final status = e.response?.statusCode;
    final body = e.response?.data;

    if (body is Map<String, dynamic>) {
      if (body['message'] is String && (body['message'] as String).isNotEmpty) {
        return ApiException(body['message'] as String, statusCode: status);
      }
      if (body['errors'] is Map<String, dynamic>) {
        final errors = body['errors'] as Map<String, dynamic>;
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          return ApiException(first.first.toString(), statusCode: status);
        }
      }
    }

    if (status == 404) {
      return ApiException(
        'Endpoint API tidak ditemukan di $_baseUrl (404). Pastikan URL Server mengarah ke backend Laravel (mis. http://127.0.0.1:8000 atau http://10.0.2.2:8000).',
        statusCode: status,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        (status == null && e.type == DioExceptionType.unknown)) {
      return ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        isNetworkError: true,
      );
    }

    return ApiException(
      e.message ?? 'Terjadi kesalahan jaringan.',
      statusCode: status,
    );
  }
}
