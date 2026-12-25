import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

/// Alur lengkap AI Kamera Foto Barang (Gemini Vision):
/// 1. Ambil foto (dikompres 768px JPEG 70% ≈ 70 KB di HP agar upload <150 ms).
/// 2. Kirim ke `POST /pos/ai-scan` untuk pencocokan ketat ke katalog toko.
/// 3. Tampilkan Bottom Sheet Konfirmasi 1-Ketuk sebelum masuk keranjang.
Future<void> runAiProductScanFlow(
  BuildContext context, {
  required void Function(String message, {bool isError}) onToast,
}) async {
  final picker = ImagePicker();
  XFile? picked;

  try {
    picked = await picker.pickImage(
      source: kIsWeb ? ImageSource.gallery : ImageSource.camera,
      maxWidth: 768,
      maxHeight: 768,
      imageQuality: 70,
      preferredCameraDevice: CameraDevice.rear,
    );
  } catch (_) {
    try {
      picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 768,
        maxHeight: 768,
        imageQuality: 70,
      );
    } catch (_) {
      onToast('Tidak dapat membuka kamera/galeri.', isError: true);
      return;
    }
  }

  if (picked == null || !context.mounted) return;

  // Tampilkan dialog loading ringan selama proses AI Vision (~1 detik)
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: _AiScanningLoader(),
        ),
      ),
    ),
  );

  Map<String, dynamic>? response;
  String? errorMessage;

  try {
    final bytes = await picked.readAsBytes();
    if (!context.mounted) return;
    response = await context.read<AuthProvider>().api.postMultipart(
          '/pos/ai-scan',
          fields: const {},
          fileBytes: bytes,
          fileName: picked.name.isNotEmpty ? picked.name : 'ai_scan.jpg',
          fileField: 'image',
        );
  } catch (e) {
    errorMessage = e.toString().replaceFirst('Exception: ', '');
  } finally {
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  if (!context.mounted) return;

  if (errorMessage != null || response == null) {
    onToast(errorMessage ?? 'Gagal memindai foto barang.', isError: true);
    return;
  }

  final matched = ((response['matched_items'] as List?) ?? [])
      .whereType<Map<String, dynamic>>()
      .toList();
  final unmatched = ((response['unmatched_labels'] as List?) ?? [])
      .map((e) => e.toString())
      .where((e) => e.isNotEmpty)
      .toList();
  final quota = response['quota'] is Map<String, dynamic>
      ? response['quota'] as Map<String, dynamic>
      : const <String, dynamic>{};

  if (matched.isEmpty) {
    final hint = unmatched.isNotEmpty
        ? 'Terdeteksi "${unmatched.join(', ')}", tapi belum ada di katalog toko.'
        : 'Barang tidak dikenali. Pastikan cahaya cukup & label terlihat jelas.';
    onToast(hint, isError: true);
    return;
  }

  final addedCount = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AiScanResultSheet(
      matchedItems: matched,
      unmatchedLabels: unmatched,
      remainingQuota: (quota['remaining'] as num?)?.toInt(),
      dailyLimit: (quota['limit'] as num?)?.toInt(),
    ),
  );

  if (addedCount != null && addedCount > 0 && context.mounted) {
    onToast('$addedCount item berhasil dimasukkan ke keranjang!');
  }
}

class _AiScanningLoader extends StatelessWidget {
  const _AiScanningLoader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.8,
              color: AppColors.navy,
            ),
          ),
          SizedBox(height: 14),
          Text(
            'Mengenali barang dengan AI...',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          SizedBox(height: 2),
          Text(
            'Mencocokkan ke katalog toko Anda',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.slate500,
            ),
          ),
        ],
      ),
    );
  }
}

class _AiDetectedDraft {
  _AiDetectedDraft({
    required this.productId,
    required this.name,
    required this.price,
    required this.stock,
    required this.confidence,
    required this.selected,
    required this.quantity,
  });

  final int productId;
  final String name;
  final double price;
  final int stock;
  final double confidence;
  bool selected;
  int quantity;
}

class _AiScanResultSheet extends StatefulWidget {
  const _AiScanResultSheet({
    required this.matchedItems,
    required this.unmatchedLabels,
    this.remainingQuota,
    this.dailyLimit,
  });

  final List<Map<String, dynamic>> matchedItems;
  final List<String> unmatchedLabels;
  final int? remainingQuota;
  final int? dailyLimit;

  @override
  State<_AiScanResultSheet> createState() => _AiScanResultSheetState();
}

class _AiScanResultSheetState extends State<_AiScanResultSheet> {
  late final List<_AiDetectedDraft> _drafts;

  @override
  void initState() {
    super.initState();
    _drafts = widget.matchedItems.map((m) {
      return _AiDetectedDraft(
        productId: (m['product_id'] as num).toInt(),
        name: (m['name'] ?? '-') as String,
        price: (m['price'] as num?)?.toDouble() ?? 0,
        stock: (m['stock'] as num?)?.toInt() ?? 0,
        confidence: (m['confidence'] as num?)?.toDouble() ?? 0,
        selected: m['auto_selected'] == true,
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
      );
    }).toList();

    // Jika tidak ada yang auto_selected, centang item teratas otomatis bila stok > 0
    if (_drafts.every((d) => !d.selected) &&
        _drafts.isNotEmpty &&
        _drafts.first.stock > 0) {
      _drafts.first.selected = true;
    }
  }

  int get _selectedQtyTotal => _drafts
      .where((d) => d.selected && d.stock > 0)
      .fold<int>(0, (sum, d) => sum + d.quantity);

  void _commitToCart() {
    final pos = context.read<PosProvider>();
    final productMap = <int, ProductItem>{
      for (final p in pos.products) p.id: p,
    };

    var totalAdded = 0;
    for (final d in _drafts) {
      if (!d.selected || d.stock <= 0) continue;
      final product = productMap[d.productId];
      if (product == null) continue;
      for (var i = 0; i < d.quantity; i++) {
        final err = pos.addToCart(product);
        if (err == null) {
          totalAdded++;
        } else {
          break;
        }
      }
    }

    Navigator.of(context).pop(totalAdded);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: AppColors.amber,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hasil AI Kamera',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        if (widget.remainingQuota != null &&
                            widget.dailyLimit != null)
                          Text(
                            'Sisa kuota hari ini: ${widget.remainingQuota}/${widget.dailyLimit} scan',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.slate500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _drafts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final d = _drafts[i];
                    final pct = (d.confidence * 100).round();
                    final highConf = d.confidence >= 0.75;
                    final outOfStock = d.stock <= 0;

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: d.selected ? Colors.white : AppColors.slate50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: d.selected
                              ? AppColors.navy.withValues(alpha: 0.35)
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: d.selected && !outOfStock,
                            activeColor: AppColors.navy,
                            onChanged: outOfStock
                                ? null
                                : (v) => setState(() => d.selected = v ?? false),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    Text(
                                      formatRupiah(d.price),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: outOfStock
                                            ? const Color(0xFFFEF2F2)
                                            : highConf
                                                ? AppColors.greenSoft
                                                : AppColors.orangeSoft,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        outOfStock
                                            ? 'Stok Habis'
                                            : highConf
                                                ? 'Akurat $pct%'
                                                : 'Perlu Cek $pct%',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: outOfStock
                                              ? AppColors.danger
                                              : highConf
                                                  ? AppColors.green
                                                  : AppColors.amberDeep,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (!outOfStock)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 20,
                                    color: AppColors.slate500,
                                  ),
                                  onPressed: d.quantity > 1
                                      ? () => setState(() => d.quantity--)
                                      : null,
                                ),
                                Text(
                                  '${d.quantity}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 20,
                                    color: AppColors.navy,
                                  ),
                                  onPressed: d.quantity < d.stock
                                      ? () => setState(() => d.quantity++)
                                      : null,
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              if (widget.unmatchedLabels.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Belum ada di katalog: ${widget.unmatchedLabels.join(', ')}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.slate500,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _selectedQtyTotal > 0 ? _commitToCart : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    _selectedQtyTotal > 0
                        ? 'Masukkan ke Keranjang ($_selectedQtyTotal item)'
                        : 'Pilih minimal 1 barang',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
