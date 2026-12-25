import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Cache JSON ringan di SharedPreferences untuk strategi stale-while-revalidate
/// agar Home & Kasir langsung tampil instan saat aplikasi dibuka.
abstract final class LocalCache {
  static const String dashboardKey = 'mejakas_cache_dashboard_v1';
  static const String posBootstrapKey = 'mejakas_cache_pos_bootstrap_v1';

  static Future<Map<String, dynamic>?> readJson(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeJson(String key, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(data));
    } catch (_) {
      // Abaikan error storage agar tidak pernah mengganggu alur utama.
    }
  }

  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(dashboardKey);
      await prefs.remove(posBootstrapKey);
    } catch (_) {}
  }
}
