import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
    String businessCategory = 'retail',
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
        'business_category': businessCategory,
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

  /// Menerjemahkan error teknis Google Sign-In menjadi pesan singkat yang
  /// ramah pengguna. Mengembalikan `null` jika pengguna hanya menutup popup
  /// atau membatalkan pilihan akun (tidak perlu tampilkan alert error).
  static String? mapGoogleSignInError(Object error) {
    if (error is ApiException) {
      return error.message;
    }

    final raw = (error is PlatformException
            ? '${error.code} ${error.message ?? ''} ${error.details ?? ''}'
            : error.toString())
        .toLowerCase();

    if (raw.contains('popup_closed') ||
        raw.contains('sign_in_canceled') ||
        raw.contains('sign_in_cancelled') ||
        raw.contains('access_denied') ||
        raw.contains('canceled') ||
        raw.contains('cancelled')) {
      return null;
    }

    if (raw.contains('popup_failed_to_open') || raw.contains('popup_blocked')) {
      return 'Jendela login Google diblokir browser. Izinkan pop-up lalu coba lagi.';
    }

    if (raw.contains('network_error') ||
        raw.contains('socketexception') ||
        raw.contains('timeout') ||
        raw.contains('xmlhttprequest')) {
      return 'Koneksi internet terputus. Periksa jaringan Anda lalu coba lagi.';
    }

    if (raw.contains('apiexception: 10') ||
        raw.contains('origin_mismatch') ||
        raw.contains('invalid_client') ||
        raw.contains('redirect_uri_mismatch')) {
      return 'Login Google sedang terkendala. Silakan masuk dengan email dan kata sandi.';
    }

    return 'Gagal masuk dengan Google. Coba lagi sebentar atau gunakan email.';
  }

  Future<({GoogleSignInAccount account, String? idToken, String? accessToken})?>
      _pickGoogleAccount({required String unavailableMessage}) async {
    String? serverClientId = const String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
    );
    if (serverClientId.isEmpty) {
      final cfg = await api.get('/auth/google-config');
      if (cfg['enabled'] != true ||
          cfg['client_id'] == null ||
          (cfg['client_id'] as String).isEmpty) {
        throw ApiException(unavailableMessage);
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

    final GoogleSignInAccount? account;
    final GoogleSignInAuthentication googleAuth;
    try {
      account = await googleSignIn.signIn();
      if (account == null) {
        return null;
      }
      googleAuth = await account.authentication;
    } catch (e) {
      final friendly = mapGoogleSignInError(e);
      if (friendly == null) {
        return null;
      }
      throw ApiException(friendly);
    }

    final idToken = googleAuth.idToken;
    final accessToken = googleAuth.accessToken;
    if ((idToken == null || idToken.isEmpty) &&
        (accessToken == null || accessToken.isEmpty)) {
      throw ApiException(
        'Gagal memverifikasi akun Google. Coba lagi sebentar atau gunakan email.',
      );
    }

    return (account: account, idToken: idToken, accessToken: accessToken);
  }

  Future<bool> registerWithGoogle({
    required String serverUrl,
    required String storeName,
    String businessCategory = 'retail',
    bool rememberMe = true,
  }) async {
    loading = true;
    notifyListeners();

    try {
      await api.setBaseUrl(serverUrl);

      final picked = await _pickGoogleAccount(
        unavailableMessage: 'Daftar dengan Google belum aktif saat ini.',
      );
      if (picked == null) {
        return false;
      }

      final data = await api.post('/auth/google-register', data: {
        'store_name': storeName.trim(),
        'business_category': businessCategory,
        if (picked.idToken != null && picked.idToken!.isNotEmpty)
          'id_token': picked.idToken,
        if (picked.accessToken != null && picked.accessToken!.isNotEmpty)
          'access_token': picked.accessToken,
        'device_name': kIsWeb ? 'mejakas-google-web' : 'mejakas-google-flutter',
      });

      await _persistSession(data, picked.account.email, rememberMe);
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

      final picked = await _pickGoogleAccount(
        unavailableMessage: 'Login Google belum aktif saat ini.',
      );
      if (picked == null) {
        return false;
      }

      final data = await api.post('/auth/google', data: {
        if (picked.idToken != null && picked.idToken!.isNotEmpty)
          'id_token': picked.idToken,
        if (picked.accessToken != null && picked.accessToken!.isNotEmpty)
          'access_token': picked.accessToken,
        'device_name': kIsWeb ? 'mejakas-google-web' : 'mejakas-google-flutter',
      });

      await _persistSession(data, picked.account.email, rememberMe);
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
