import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Satu transaksi kasir yang tersimpan di antrean offline lokal
/// sambil menunggu koneksi internet kembali untuk disinkronkan ke server.
class OfflineTransactionEntry {
  final String clientRef;
  final DateTime createdAt;
  final Map<String, dynamic> payload;
  final double totalAmount;
  final double paidAmount;
  final int itemCount;
  final String paymentMethodName;
  final bool isKasbon;
  final String? customerName;
  final int attempts;
  final String? lastError;

  const OfflineTransactionEntry({
    required this.clientRef,
    required this.createdAt,
    required this.payload,
    required this.totalAmount,
    required this.paidAmount,
    required this.itemCount,
    required this.paymentMethodName,
    required this.isKasbon,
    this.customerName,
    this.attempts = 0,
    this.lastError,
  });

  bool get hasValidationError => lastError != null && lastError!.isNotEmpty;

  OfflineTransactionEntry copyWith({
    int? attempts,
    String? lastError,
    bool clearError = false,
  }) {
    return OfflineTransactionEntry(
      clientRef: clientRef,
      createdAt: createdAt,
      payload: payload,
      totalAmount: totalAmount,
      paidAmount: paidAmount,
      itemCount: itemCount,
      paymentMethodName: paymentMethodName,
      isKasbon: isKasbon,
      customerName: customerName,
      attempts: attempts ?? this.attempts,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() => {
        'client_ref': clientRef,
        'created_at': createdAt.toIso8601String(),
        'payload': payload,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'item_count': itemCount,
        'payment_method_name': paymentMethodName,
        'is_kasbon': isKasbon,
        'customer_name': customerName,
        'attempts': attempts,
        'last_error': lastError,
      };

  factory OfflineTransactionEntry.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return OfflineTransactionEntry(
      clientRef: (json['client_ref'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      payload: rawPayload is Map<String, dynamic>
          ? Map<String, dynamic>.from(rawPayload)
          : <String, dynamic>{},
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0,
      itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
      paymentMethodName: (json['payment_method_name'] ?? 'Tunai').toString(),
      isKasbon: json['is_kasbon'] == true,
      customerName: json['customer_name'] as String?,
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      lastError: json['last_error'] as String?,
    );
  }
}

class OfflineSyncResult {
  final int syncedCount;
  final int failedCount;
  final bool stoppedByNetwork;

  const OfflineSyncResult({
    required this.syncedCount,
    required this.failedCount,
    required this.stoppedByNetwork,
  });
}

/// Service crash-safe untuk menyimpan & menyinkronkan antrean transaksi offline
/// secara FIFO dengan idempotency key (`client_ref`) agar tidak pernah duplikat.
class OfflineQueueService {
  static const String storageKey = 'mejakas_offline_tx_queue_v1';
  static final _random = Random();

  static String generateClientRef() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = 1000 + _random.nextInt(9000);
    return 'OFF-$ts-$rand';
  }

  Future<List<OfflineTransactionEntry>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(OfflineTransactionEntry.fromJson)
          .where((e) => e.clientRef.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAll(List<OfflineTransactionEntry> entries) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (entries.isEmpty) {
        await prefs.remove(storageKey);
      } else {
        await prefs.setString(
          storageKey,
          jsonEncode(entries.map((e) => e.toJson()).toList()),
        );
      }
    } catch (_) {}
  }

  Future<List<OfflineTransactionEntry>> enqueue(
    OfflineTransactionEntry entry,
  ) async {
    final current = await loadAll();
    current.add(entry);
    await saveAll(current);
    return current;
  }

  Future<List<OfflineTransactionEntry>> removeByRef(String clientRef) async {
    final current = await loadAll();
    current.removeWhere((e) => e.clientRef == clientRef);
    await saveAll(current);
    return current;
  }

  /// Menyinkronkan antrean secara FIFO.
  /// - Jika offline lagi (`isNetworkError`), hentikan segera tanpa membuang antrean.
  /// - Jika gagal validasi bisnis (422, mis. stok habis / shift tutup), tandai error
  ///   pada item tersebut dan lanjut ke item berikutnya agar tidak memblokir antrean.
  Future<({List<OfflineTransactionEntry> remaining, OfflineSyncResult result})>
      syncAll(ApiClient api) async {
    final queue = await loadAll();
    if (queue.isEmpty) {
      return (
        remaining: const <OfflineTransactionEntry>[],
        result: const OfflineSyncResult(
          syncedCount: 0,
          failedCount: 0,
          stoppedByNetwork: false,
        ),
      );
    }

    final remaining = <OfflineTransactionEntry>[];
    var syncedCount = 0;
    var failedCount = 0;
    var stoppedByNetwork = false;

    for (var i = 0; i < queue.length; i++) {
      final entry = queue[i];
      if (stoppedByNetwork) {
        remaining.add(entry);
        continue;
      }

      try {
        final payload = Map<String, dynamic>.from(entry.payload)
          ..['client_ref'] = entry.clientRef;
        await api.post('/pos/transactions', data: payload);
        syncedCount++;
      } on ApiException catch (e) {
        if (e.isNetworkError) {
          stoppedByNetwork = true;
          remaining.add(entry);
        } else {
          failedCount++;
          remaining.add(
            entry.copyWith(
              attempts: entry.attempts + 1,
              lastError: e.message,
            ),
          );
        }
      } catch (e) {
        // Error tak terduga dianggap gangguan jaringan sementara agar aman.
        stoppedByNetwork = true;
        remaining.add(entry);
      }
    }

    await saveAll(remaining);
    return (
      remaining: remaining,
      result: OfflineSyncResult(
        syncedCount: syncedCount,
        failedCount: failedCount,
        stoppedByNetwork: stoppedByNetwork,
      ),
    );
  }
}
