import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_checker.dart';

class AuthProvider extends ChangeNotifier {
  static const _rememberedEmailKey = 'kasirku_remembered_email';

  final ApiClient api;

  bool initialized = false;
  bool loading = false;
  UserProfile? user;
  StoreInfo? store;
  List<String> permissions = [];
  String? rememberedEmail;

  AuthProvider(this.api);

  bool get isAuthenticated => user != null && store != null;

  Future<void> initialize() async {
    await api.init();
    final prefs = await SharedPreferences.getInstance();
    rememberedEmail = prefs.getString(_rememberedEmailKey);

    final token = api.token;
    if (token != null && token.isNotEmpty) {
      if (TokenAuthChecker.isExpired(token)) {
        await api.setToken(null);
      } else {
        try {
          final data = await api.get('/auth/me');
          user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
          if (data['store'] is Map<String, dynamic>) {
            store = StoreInfo.fromJson(data['store'] as Map<String, dynamic>);
          }
          permissions = ((data['permissions'] as List?) ?? [])
              .map((e) => e.toString())
              .toList();
        } catch (_) {
          await api.setToken(null);
        }
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> login({
    required String serverUrl,
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);
      final normalizedEmail = email.trim();
      final data = await api.post('/auth/login', data: {
        'email': normalizedEmail,
        'password': password,
        'device_name': 'kasirku-flutter',
      });

      await _persistSession(data, normalizedEmail, rememberMe);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String serverUrl,
    required String storeName,
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);
      final normalizedEmail = email.trim();
      final data = await api.post('/auth/register', data: {
        'store_name': storeName.trim(),
        'email': normalizedEmail,
        'password': password,
        'device_name': 'kasirku-flutter',
      });

      await _persistSession(data, normalizedEmail, rememberMe);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _persistSession(
    Map<String, dynamic> data,
    String email,
    bool rememberMe,
  ) async {
    final token = data['token'] as String?;
    if (token == null || token.isEmpty) {
      throw ApiException('Token autentikasi tidak diterima.');
    }

    await api.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    if (rememberMe) {
      rememberedEmail = email;
      await prefs.setString(_rememberedEmailKey, email);
    } else {
      rememberedEmail = null;
      await prefs.remove(_rememberedEmailKey);
    }

    user = UserProfile.fromJson(data['user'] as Map<String, dynamic>);
    store = StoreInfo.fromJson(data['store'] as Map<String, dynamic>);
    permissions = ((data['permissions'] as List?) ?? [])
        .map((e) => e.toString())
        .toList();
  }

  void updateStore(StoreInfo updated) {
    store = updated;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } catch (_) {}
    await api.setToken(null);
    user = null;
    store = null;
    permissions = [];
    notifyListeners();
  }
}
