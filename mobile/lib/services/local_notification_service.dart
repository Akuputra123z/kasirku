import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service terpusat untuk notifikasi lokal Android & iOS (banner + suara).
/// Menghormati 3 preferensi di Pengaturan → Notifikasi (`mejakas_notif_*`)
/// dan aman dipanggil di Web maupun environment unit test (no-op).
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const String prefTxKey = 'mejakas_notif_tx';
  static const String prefLowStockKey = 'mejakas_notif_low_stock';
  static const String prefSoundKey = 'mejakas_notif_sound';

  static const String _txChannelId = 'mejakas_transactions';
  static const String _txChannelName = 'Transaksi & PPOB';
  static const String _stockChannelId = 'mejakas_low_stock';
  static const String _stockChannelName = 'Peringatan Stok Menipis';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  int _nextId = 1000;
  final Set<String> _alertedLowStockKeys = <String>{};

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      await _plugin.initialize(
        const InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
        ),
      );
      _initialized = true;
    } catch (_) {
      // Aman diabaikan di lingkungan test atau platform tanpa channel native.
    }
  }

  /// Meminta izin notifikasi runtime (Android 13+ & iOS).
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    if (!_initialized) return false;

    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        return granted ?? true;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final granted = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<({bool txEnabled, bool lowStockEnabled, bool soundEnabled})>
      _readPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        txEnabled: prefs.getBool(prefTxKey) ?? true,
        lowStockEnabled: prefs.getBool(prefLowStockKey) ?? true,
        soundEnabled: prefs.getBool(prefSoundKey) ?? true,
      );
    } catch (_) {
      return (txEnabled: true, lowStockEnabled: true, soundEnabled: true);
    }
  }

  Future<void> _show({
    required String channelId,
    required String channelName,
    required String title,
    required String body,
    required bool playSound,
  }) async {
    if (kIsWeb) return;
    await init();
    if (!_initialized) return;

    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          playSound: playSound,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: playSound,
        ),
      );

      await _plugin.show(_nextId++, title, body, details);
    } catch (_) {
      // Jangan pernah ganggu alur transaksi kasir jika OS menolak notifikasi.
    }
  }

  /// Notifikasi saat transaksi POS kasir berhasil.
  Future<void> showTransactionSuccess({
    required String amountLabel,
    required String paymentMethod,
    String? invoiceCode,
  }) async {
    final prefs = await _readPrefs();
    if (!prefs.txEnabled) return;

    final inv = (invoiceCode != null && invoiceCode.isNotEmpty)
        ? ' • $invoiceCode'
        : '';
    await _show(
      channelId: _txChannelId,
      channelName: _txChannelName,
      title: 'Pembayaran Diterima ($paymentMethod)',
      body: '$amountLabel berhasil tercatat$inv',
      playSound: prefs.soundEnabled,
    );
  }

  /// Notifikasi saat transaksi Pulsa / Token PLN / PPOB berhasil.
  Future<void> showPpobSuccess({
    required String productName,
    required String target,
    required String amountLabel,
  }) async {
    final prefs = await _readPrefs();
    if (!prefs.txEnabled) return;

    await _show(
      channelId: _txChannelId,
      channelName: _txChannelName,
      title: 'Transaksi PPOB Berhasil',
      body: '$productName ($target) • $amountLabel',
      playSound: prefs.soundEnabled,
    );
  }

  /// Notifikasi peringatan stok menipis (deduplikasi per sesi agar tidak spam).
  Future<void> showLowStockAlert({
    required int productId,
    required String productName,
    required int remainingStock,
  }) async {
    final prefs = await _readPrefs();
    if (!prefs.lowStockEnabled) return;

    final key = '$productId:$remainingStock';
    if (!_alertedLowStockKeys.add(key)) return;

    await _show(
      channelId: _stockChannelId,
      channelName: _stockChannelName,
      title: 'Stok Menipis: $productName',
      body: remainingStock <= 0
          ? 'Stok produk ini sudah habis. Segera restok di Katalog.'
          : 'Sisa stok tinggal $remainingStock pcs. Segera restok.',
      playSound: prefs.soundEnabled,
    );
  }

  /// Notifikasi uji coba dari halaman Pengaturan → Notifikasi.
  Future<bool> showTestNotification() async {
    final granted = await requestPermission();
    final prefs = await _readPrefs();
    await _show(
      channelId: _txChannelId,
      channelName: _txChannelName,
      title: 'Notifikasi MejaKas Aktif',
      body: 'Banner dan suara notifikasi kasir siap digunakan di perangkat ini.',
      playSound: prefs.soundEnabled,
    );
    return granted;
  }
}
