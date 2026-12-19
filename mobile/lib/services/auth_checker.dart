import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/auth_provider.dart';
import 'api_client.dart';

enum AuthStatus { authenticated, unauthenticated }

/// Kontrak pengecekan autentikasi. Ganti implementasinya bila
/// project memakai mekanisme lain (Firebase, Supabase, dsb).
abstract class AuthChecker {
  Future<AuthStatus> check();
}

/// Implementasi default berbasis token: membaca token dari secure storage
/// (atau SharedPreferences pada Web) menggunakan key Kasirku dan
/// memeriksa masa berlaku bila token berformat JWT.
class TokenAuthChecker implements AuthChecker {
  TokenAuthChecker({
    FlutterSecureStorage? storage,
    this.tokenKey = ApiClient.tokenKey,
  }) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final String tokenKey;

  @override
  Future<AuthStatus> check() async {
    try {
      final String? token;
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString(tokenKey);
      } else {
        token = await _storage.read(key: tokenKey);
      }
      if (token == null || token.isEmpty) return AuthStatus.unauthenticated;
      if (isExpired(token)) return AuthStatus.unauthenticated;
      return AuthStatus.authenticated;
    } catch (_) {
      // Storage rusak / tidak terbaca: anggap belum login.
      return AuthStatus.unauthenticated;
    }
  }

  /// Mengembalikan `true` bila token berformat JWT dan klaim `exp` sudah lewat.
  /// Token non-JWT (seperti Laravel Sanctum) dianggap valid di sisi klien.
  static bool isExpired(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false; // bukan JWT, anggap valid
    try {
      final payload =
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final exp = (jsonDecode(payload) as Map<String, dynamic>)['exp'];
      if (exp is int) {
        return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= exp;
      }
    } catch (_) {}
    return false;
  }
}

/// Implementasi terintegrasi dengan [AuthProvider]:
/// memvalidasi token (termasuk masa berlaku JWT) dan memuat profil user/toko
/// melalui `/auth/me` sebelum masuk ke halaman utama.
class ProviderAuthChecker implements AuthChecker {
  const ProviderAuthChecker(this.authProvider);

  final AuthProvider authProvider;

  @override
  Future<AuthStatus> check() async {
    if (!authProvider.initialized) {
      await authProvider.initialize();
    }
    return authProvider.isAuthenticated
        ? AuthStatus.authenticated
        : AuthStatus.unauthenticated;
  }
}
