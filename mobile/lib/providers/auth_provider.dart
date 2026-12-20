import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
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

  /// Mengembalikan `true` jika server mewajibkan verifikasi OTP email.
  Future<bool> register({
    required String serverUrl,
    required String storeName,
    String? ownerName,
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);
      final normalizedEmail = email.trim();
      final trimmedOwner = ownerName?.trim() ?? '';
      final data = await api.post('/auth/register', data: {
        'store_name': storeName.trim(),
        if (trimmedOwner.isNotEmpty) 'name': trimmedOwner,
        'email': normalizedEmail,
        'password': password,
        'device_name': 'mejakas-flutter',
      });

      if (data['requires_verification'] == true) {
        return true;
      }

      await _persistSession(data, normalizedEmail, rememberMe);
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> verifyRegistrationOtp({
    required String email,
    required String code,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      final normalizedEmail = email.trim();
      final data = await api.post('/auth/verify-otp', data: {
        'email': normalizedEmail,
        'code': code.trim(),
        'device_name': kIsWeb ? 'mejakas-web' : 'mejakas-flutter',
      });

      await _persistSession(data, normalizedEmail, rememberMe);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> resendRegistrationOtp({required String email}) async {
    await api.post('/auth/resend-otp', data: {
      'email': email.trim(),
    });
  }

  Future<bool> registerWithGoogle({
    required String serverUrl,
    required String storeName,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);

      String? serverClientId = const String.fromEnvironment(
        'GOOGLE_WEB_CLIENT_ID',
      );
      if (serverClientId.isEmpty) {
        final cfg = await api.get('/auth/google-config');
        if (cfg['enabled'] != true ||
            cfg['client_id'] == null ||
            (cfg['client_id'] as String).isEmpty) {
          throw ApiException('Daftar dengan Google belum diaktifkan di server.');
        }
        serverClientId = cfg['client_id'] as String;
      }

      final googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        clientId: kIsWeb ? serverClientId : null,
        serverClientId: kIsWeb ? null : serverClientId,
      );

      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final account = await googleSignIn.signIn();
      if (account == null) {
        return false;
      }

      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        throw ApiException(
          'Token Google tidak diterima. Pastikan OAuth Client ID sudah terdaftar.',
        );
      }

      final data = await api.post('/auth/google-register', data: {
        'store_name': storeName.trim(),
        if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
        if (accessToken != null && accessToken.isNotEmpty)
          'access_token': accessToken,
        'device_name': kIsWeb ? 'mejakas-google-web' : 'mejakas-google-flutter',
      });

      await _persistSession(data, account.email, rememberMe);
      return true;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> loginWithGoogle({
    required String serverUrl,
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);

      String? serverClientId = const String.fromEnvironment(
        'GOOGLE_WEB_CLIENT_ID',
      );
      if (serverClientId.isEmpty) {
        final cfg = await api.get('/auth/google-config');
        if (cfg['enabled'] != true ||
            cfg['client_id'] == null ||
            (cfg['client_id'] as String).isEmpty) {
          throw ApiException('Login Google belum diaktifkan di server.');
        }
        serverClientId = cfg['client_id'] as String;
      }

      final googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        clientId: kIsWeb ? serverClientId : null,
        serverClientId: kIsWeb ? null : serverClientId,
      );

      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final account = await googleSignIn.signIn();
      if (account == null) {
        return false; // Dibatalkan oleh pengguna
      }

      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        throw ApiException(
          'Token Google tidak diterima. Pastikan OAuth Client ID sudah terdaftar di Google Cloud Console.',
        );
      }

      final data = await api.post('/auth/google', data: {
        if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
        if (accessToken != null && accessToken.isNotEmpty)
          'access_token': accessToken,
        'device_name': kIsWeb ? 'mejakas-google-web' : 'mejakas-google-flutter',
      });

      await _persistSession(data, account.email, rememberMe);
      return true;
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

  void updateUser(UserProfile updated) {
    user = updated;
    notifyListeners();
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
