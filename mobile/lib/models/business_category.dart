import 'package:flutter/material.dart';

/// 6 Kategori Usaha resmi MejaKas (selaras dengan `App\Support\BusinessCategories`).
class BusinessCategoryOption {
  const BusinessCategoryOption({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.icon,
    required this.prioritizePpob,
    required this.tileOrder,
    required this.productNoun,
    required this.productNameHint,
    required this.stockLabel,
    required this.skuLabel,
    required this.barcodeLabel,
    required this.descriptionHint,
    required this.isServiceBased,
    required this.receiptCustomerLabel,
    required this.defaultReceiptNote,
    required this.checkoutNoteLabel,
    required this.checkoutNoteHint,
    required this.defaultUnits,
    required this.variantPresets,
  });

  final String key;
  final String label;
  final String shortLabel;
  final String subtitle;
  final IconData icon;

  /// Jika true (mis. Konter HP & Agen PPOB), kartu PPOB dinaikkan ke atas kartu Piutang
  /// dan tombol sekunder di Home mengarah langsung ke Pulsa & PPOB.
  final bool prioritizePpob;

  /// Urutan prioritas tile Operasional Toko di HomeMenuScreen.
  final List<String> tileOrder;

  // ── Adaptive Form Produk & Kasir/Struk (Tahap 2) ──────────────────────────
  final String productNoun;
  final String productNameHint;
  final String stockLabel;
  final String skuLabel;
  final String barcodeLabel;
  final String descriptionHint;
  final bool isServiceBased;
  final String receiptCustomerLabel;
  final String defaultReceiptNote;
  final String checkoutNoteLabel;
  final String checkoutNoteHint;
  final List<String> defaultUnits;
  final List<String> variantPresets;
}

abstract final class BusinessCategories {
  static const String defaultKey = 'retail';

  static const List<BusinessCategoryOption> all = [
    BusinessCategoryOption(
      key: 'fnb',
      label: 'Kuliner / F&B',
      shortLabel: 'Kuliner & F&B',
      subtitle: 'Coffee shop, rumah makan, bakery, minuman & restoran',
      icon: Icons.restaurant_rounded,
      prioritizePpob: false,
      tileOrder: ['shift', 'katalog', 'promo', 'laporan', 'pelanggan', 'karyawan'],
      productNoun: 'Menu',
      productNameHint: 'Contoh: Es Kopi Susu Gula Aren / Ayam Geprek',
      stockLabel: 'Porsi / Stok Awal *',
      skuLabel: 'Kode Menu (Opsional)',
      barcodeLabel: 'Barcode (Opsional)',
      descriptionHint: 'Contoh: Pedas sedang, bisa panas/dingin (opsional)',
      isServiceBased: false,
      receiptCustomerLabel: 'Meja/Plgn',
      defaultReceiptNote: 'Selamat menikmati! Terima kasih.',
      checkoutNoteLabel: 'No. Meja / Catatan Pesanan',
      checkoutNoteHint: 'Contoh: Meja 4 · Less Ice · Bungkus',
      defaultUnits: ['porsi', 'cup', 'gelas', 'pcs', 'paket'],
      variantPresets: ['Regular', 'Large', 'Panas', 'Dingin'],
    ),
    BusinessCategoryOption(
      key: 'retail',
      label: 'Ritel & Toko Kelontong',
      shortLabel: 'Ritel & Kelontong',
      subtitle: 'Minimarket, warung sembako, frozen food & ATK',
      icon: Icons.storefront_rounded,
      prioritizePpob: false,
      tileOrder: ['katalog', 'laporan', 'pelanggan', 'shift', 'promo', 'karyawan'],
      productNoun: 'Produk',
      productNameHint: 'Contoh: Beras 5kg / Minyak Goreng 1L',
      stockLabel: 'Stok Awal *',
      skuLabel: 'SKU (Opsional)',
      barcodeLabel: 'Barcode Produk (Scan)',
      descriptionHint: 'Contoh: Kemasan dus/pcs, rak lorong 2 (opsional)',
      isServiceBased: false,
      receiptCustomerLabel: 'Pelanggan',
      defaultReceiptNote: 'Barang yang sudah dibeli tidak dapat ditukar.',
      checkoutNoteLabel: 'Catatan Transaksi',
      checkoutNoteHint: 'Contoh: Antar ke rumah / titip barang',
      defaultUnits: ['pcs', 'pack', 'dus', 'kg', 'liter', 'botol'],
      variantPresets: ['Eceran', 'Pack', 'Dus'],
    ),
    BusinessCategoryOption(
      key: 'ppob_counter',
      label: 'Konter HP, Aksesoris & Agen PPOB',
      shortLabel: 'Konter HP & PPOB',
      subtitle: 'Pulsa, kuota, token PLN, aksesoris & servis HP',
      icon: Icons.phone_android_rounded,
      prioritizePpob: true,
      tileOrder: ['laporan', 'katalog', 'pelanggan', 'shift', 'promo', 'karyawan'],
      productNoun: 'Barang / Voucher',
      productNameHint: 'Contoh: Kabel Type-C Fast Charge / Voucher 5GB',
      stockLabel: 'Stok Awal *',
      skuLabel: 'IMEI / SN / SKU (Opsional)',
      barcodeLabel: 'Barcode / IMEI (Scan)',
      descriptionHint: 'Contoh: Garansi toko 7 hari, warna hitam (opsional)',
      isServiceBased: false,
      receiptCustomerLabel: 'Pelanggan',
      defaultReceiptNote: 'Simpan struk ini untuk klaim garansi/kendala.',
      checkoutNoteLabel: 'Catatan / IMEI / Garansi',
      checkoutNoteHint: 'Contoh: Garansi 7 hari · No HP tujuan',
      defaultUnits: ['pcs', 'unit', 'paket', 'kartu'],
      variantPresets: ['Hitam', 'Putih', 'Original'],
    ),
    BusinessCategoryOption(
      key: 'fashion',
      label: 'Fashion, Kosmetik & Skincare',
      shortLabel: 'Fashion & Kosmetik',
      subtitle: 'Baju, hijab, sepatu, skincare & parfum',
      icon: Icons.checkroom_rounded,
      prioritizePpob: false,
      tileOrder: ['katalog', 'promo', 'pelanggan', 'laporan', 'shift', 'karyawan'],
      productNoun: 'Produk',
      productNameHint: 'Contoh: Gamis Katun L / Sunscreen SPF 50',
      stockLabel: 'Stok Awal *',
      skuLabel: 'Kode Artikel / SKU',
      barcodeLabel: 'Barcode Tag (Opsional)',
      descriptionHint: 'Contoh: Bahan katun combed, shade 02 (opsional)',
      isServiceBased: false,
      receiptCustomerLabel: 'Pelanggan',
      defaultReceiptNote: 'Tukar ukuran maks. 3 hari dengan struk & tag.',
      checkoutNoteLabel: 'Catatan Ukuran / Warna',
      checkoutNoteHint: 'Contoh: Size L · Warna Sage · Bungkus kado',
      defaultUnits: ['pcs', 'pasang', 'botol', 'box', 'set'],
      variantPresets: ['S', 'M', 'L', 'XL'],
    ),
    BusinessCategoryOption(
      key: 'service',
      label: 'Jasa & Layanan Harian',
      shortLabel: 'Jasa & Layanan',
      subtitle: 'Laundry, barbershop, salon, bengkel & cuci motor',
      icon: Icons.build_circle_outlined,
      prioritizePpob: false,
      tileOrder: ['pelanggan', 'shift', 'laporan', 'katalog', 'promo', 'karyawan'],
      productNoun: 'Layanan',
      productNameHint: 'Contoh: Cuci Setrika Express (kg) / Potong Rambut',
      stockLabel: 'Kuota Layanan',
      skuLabel: 'Kode Layanan (Opsional)',
      barcodeLabel: 'Kode QR (Opsional)',
      descriptionHint: 'Contoh: Estimasi selesai 24 jam, parfum sakura',
      isServiceBased: true,
      receiptCustomerLabel: 'Pelanggan',
      defaultReceiptNote: 'Simpan nota ini sebagai bukti pengambilan.',
      checkoutNoteLabel: 'Catatan Layanan / Estimasi Selesai',
      checkoutNoteHint: 'Contoh: Selesai besok jam 17.00 · Parfum lembut',
      defaultUnits: ['layanan', 'kg', 'sesi', 'jam', 'paket'],
      variantPresets: ['Reguler', 'Express'],
    ),
    BusinessCategoryOption(
      key: 'pharmacy_hardware',
      label: 'Apotek, Toko Obat & Bangunan / Pertanian',
      shortLabel: 'Apotek & Bangunan',
      subtitle: 'Apotek rakyat, herbal, bahan bangunan & pertanian',
      icon: Icons.medical_services_outlined,
      prioritizePpob: false,
      tileOrder: ['katalog', 'pelanggan', 'laporan', 'shift', 'promo', 'karyawan'],
      productNoun: 'Produk / Obat',
      productNameHint: 'Contoh: Vitamin C 500mg Strip / Semen 50kg',
      stockLabel: 'Stok Awal *',
      skuLabel: 'Kode / Batch / SKU',
      barcodeLabel: 'Barcode Kemasan (Scan)',
      descriptionHint: 'Contoh: Satuan strip/sak, dosis atau spek barang',
      isServiceBased: false,
      receiptCustomerLabel: 'Pelanggan',
      defaultReceiptNote: 'Terima kasih, semoga sehat & lancar selalu.',
      checkoutNoteLabel: 'Catatan / Pengiriman',
      checkoutNoteHint: 'Contoh: Kirim ke alamat proyek / aturan pakai',
      defaultUnits: ['strip', 'botol', 'pcs', 'box', 'sak', 'kg', 'meter'],
      variantPresets: ['Strip', 'Box', 'Botol'],
    ),
  ];

  static BusinessCategoryOption byKey(String? key) {
    final normalized = (key ?? '').trim().toLowerCase();
    for (final item in all) {
      if (item.key == normalized) return item;
    }
    return all[1]; // default: retail
  }
}

/// Bottom sheet pemilih Kategori Usaha (dipakai di Register & Pengaturan Toko).
Future<BusinessCategoryOption?> showBusinessCategoryPicker(
  BuildContext context, {
  required String selectedKey,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? const Color(0xFF162044) : Colors.white;
  final textPrimary = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF131A38);
  final textMuted = isDark ? const Color(0xFF9BA6C4) : const Color(0xFF475569);
  final borderCol = isDark ? const Color(0xFF2B3A6E) : const Color(0xFFE2E8F0);
  final activeBg = isDark
      ? const Color(0xFF1F2D5C)
      : const Color(0xFF131A38).withValues(alpha: 0.06);

  return showModalBottomSheet<BusinessCategoryOption>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pilih Kategori Usaha',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Kategori produk awal & prioritas menu akan disesuaikan otomatis.',
                style: TextStyle(fontSize: 12.5, color: textMuted),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: BusinessCategories.all.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final item = BusinessCategories.all[index];
                    final selected = item.key == selectedKey;
                    return Material(
                      color: selected ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(ctx).pop(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? (isDark
                                      ? const Color(0xFFFE932C)
                                      : const Color(0xFF131A38))
                                  : borderCol,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (isDark
                                          ? Colors.white
                                          : const Color(0xFF131A38))
                                      : (isDark
                                          ? const Color(0xFF0E152E)
                                          : const Color(0xFFF1F5F9)),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  item.icon,
                                  size: 20,
                                  color: selected
                                      ? (isDark
                                          ? const Color(0xFF131A38)
                                          : Colors.white)
                                      : textPrimary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: isDark
                                      ? const Color(0xFFFE932C)
                                      : const Color(0xFF131A38),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
