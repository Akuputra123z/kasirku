import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/receipt_printer_service.dart';
import '../theme/app_theme.dart';
import 'scanner_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _notifTxKey = 'mejakas_notif_tx';
  static const _notifLowStockKey = 'mejakas_notif_low_stock';
  static const _notifSoundKey = 'mejakas_notif_sound';

  final _printer = ReceiptPrinterService();
  String? _savedPrinterName;
  bool _printerBusy = false;

  bool _notifTx = true;
  bool _notifLowStock = true;
  bool _notifSound = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final printerName = await _printer.getSavedPrinterName();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedPrinterName = printerName;
      _notifTx = prefs.getBool(_notifTxKey) ?? true;
      _notifLowStock = prefs.getBool(_notifLowStockKey) ?? true;
      _notifSound = prefs.getBool(_notifSoundKey) ?? true;
    });
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError ? AppColors.danger : AppColors.navy,
        ),
      );
  }

  InputDecoration _inputDec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
        ),
      );

  // ── 1A. Profil Akun ────────────────────────────────────────────────────────
  Future<void> _openProfileSheet() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (!(formKey.currentState?.validate() ?? false) || saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await auth.api.put(
                '/account/profile',
                data: {
                  'name': nameCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                },
              );
              if (res['user'] is Map<String, dynamic>) {
                auth.updateUser(
                  UserProfile.fromJson(res['user'] as Map<String, dynamic>),
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _toast(res['message'] as String? ?? 'Profil diperbarui.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetScaffold(
            title: 'Profil Akun',
            subtitle: 'Ubah nama tampilan dan alamat email akun Anda',
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDec('Nama Lengkap'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDec('Email'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Email tidak valid'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: saving ? null : save,
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Simpan Profil',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      nameCtrl.dispose();
      emailCtrl.dispose();
    });
  }

  // ── 1B. Ubah Kata Sandi ────────────────────────────────────────────────────
  Future<void> _openPasswordSheet() async {
    final auth = context.read<AuthProvider>();
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool hideCurrent = true;
    bool hideNew = true;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (!(formKey.currentState?.validate() ?? false) || saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await auth.api.put(
                '/account/password',
                data: {
                  'current_password': currentCtrl.text,
                  'password': newCtrl.text,
                  'password_confirmation': confirmCtrl.text,
                },
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _toast(res['message'] as String? ?? 'Kata sandi diperbarui.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetScaffold(
            title: 'Ubah Kata Sandi',
            subtitle: 'Gunakan kata sandi minimal 8 karakter',
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: hideCurrent,
                    decoration: _inputDec('Kata Sandi Saat Ini').copyWith(
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setSheetState(() => hideCurrent = !hideCurrent),
                        icon: Icon(
                          hideCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Masukkan kata sandi saat ini'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: hideNew,
                    decoration: _inputDec('Kata Sandi Baru').copyWith(
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setSheetState(() => hideNew = !hideNew),
                        icon: Icon(
                          hideNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 8)
                        ? 'Kata sandi baru minimal 8 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: hideNew,
                    decoration: _inputDec('Konfirmasi Kata Sandi Baru'),
                    validator: (v) => v != newCtrl.text
                        ? 'Konfirmasi kata sandi tidak cocok'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: saving ? null : save,
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Perbarui Kata Sandi',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  // ── 2A. Profil Toko (+ QRIS Statis) ────────────────────────────────────────
  Future<void> _openStoreProfileSheet() async {
    final auth = context.read<AuthProvider>();
    final pos = context.read<PosProvider>();
    final store = pos.store ?? auth.store;
    if (store == null) return;

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: store.name);
    final addressCtrl = TextEditingController(text: store.address);
    final phoneCtrl = TextEditingController(text: store.phone);
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (!(formKey.currentState?.validate() ?? false) || saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await auth.api.put(
                '/store/profile',
                data: {
                  'name': nameCtrl.text.trim(),
                  'address': addressCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                },
              );
              if (res['store'] is Map<String, dynamic>) {
                final updated = StoreInfo.fromJson(
                  res['store'] as Map<String, dynamic>,
                );
                auth.updateStore(updated);
                pos.setStore(updated);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _toast(res['message'] as String? ?? 'Profil toko disimpan.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetScaffold(
            title: 'Profil Toko',
            subtitle: 'Identitas toko yang tampil di aplikasi dan struk',
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDec('Nama Toko'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama toko minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: addressCtrl,
                    maxLines: 2,
                    decoration: _inputDec('Alamat Toko'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: _inputDec('No. Telepon / WhatsApp'),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 20,
                              color: AppColors.navy,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'QRIS Statis Toko',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: store.qrisConfigured
                                    ? AppColors.greenSoft
                                    : AppColors.orangeSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                store.qrisConfigured ? 'Aktif' : 'Belum diatur',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: store.qrisConfigured
                                      ? AppColors.green
                                      : AppColors.amberDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _configureQrisViaCamera();
                                },
                                icon: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Scan QRIS',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _configureQrisManual();
                                },
                                icon: const Icon(
                                  Icons.paste_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Tempel Kode',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: saving ? null : save,
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Simpan Profil Toko',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      nameCtrl.dispose();
      addressCtrl.dispose();
      phoneCtrl.dispose();
    });
  }

  // ── 2B. Struk & Printer Thermal ────────────────────────────────────────────
  Future<void> _openReceiptSheet() async {
    final auth = context.read<AuthProvider>();
    final pos = context.read<PosProvider>();
    final store = pos.store ?? auth.store;
    if (store == null) return;

    final footerCtrl = TextEditingController(text: store.receiptFooter);
    int paperSize = store.paperSize == 80 ? 80 : 58;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> save() async {
            if (saving) return;
            setSheetState(() => saving = true);
            try {
              final res = await auth.api.put(
                '/store/profile',
                data: {
                  'receipt_footer': footerCtrl.text.trim(),
                  'paper_size': paperSize,
                },
              );
              if (res['store'] is Map<String, dynamic>) {
                final updated = StoreInfo.fromJson(
                  res['store'] as Map<String, dynamic>,
                );
                auth.updateStore(updated);
                pos.setStore(updated);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _toast('Pengaturan struk berhasil disimpan.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return _SheetScaffold(
            title: 'Struk & Printer',
            subtitle: 'Atur catatan kaki struk, lebar kertas & printer Bluetooth',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: footerCtrl,
                  maxLines: 2,
                  decoration: _inputDec(
                    'Pesan Footer Struk',
                    hint: 'Contoh: TERIMA KASIH TELAH BERBELANJA',
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Ukuran Kertas Thermal',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [58, 80].map((mm) {
                    final selected = paperSize == mm;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: mm == 58 ? 8 : 0),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setSheetState(() => paperSize = mm),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: selected ? AppColors.navy : AppColors.paper,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppColors.navy
                                    : AppColors.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${mm}mm',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.print_outlined,
                            size: 19,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _savedPrinterName ?? 'Printer belum dipilih',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _selectBluetoothPrinter();
                              },
                              child: const Text(
                                'Pilih Printer',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _savedPrinterName == null
                                  ? null
                                  : () {
                                      Navigator.pop(ctx);
                                      _testPrint(paperSize);
                                    },
                              child: const Text(
                                'Tes Cetak',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: saving ? null : save,
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Simpan Pengaturan Struk',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), footerCtrl.dispose);
  }

  // ── 3. Preferensi → Notifikasi ─────────────────────────────────────────────
  Future<void> _openNotificationSheet() async {
    bool tx = _notifTx;
    bool lowStock = _notifLowStock;
    bool sound = _notifSound;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> toggle(String key, bool val) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool(key, val);
          }

          return _SheetScaffold(
            title: 'Notifikasi',
            subtitle: 'Atur pemberitahuan dan suara di perangkat ini',
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.navy,
                  title: const Text(
                    'Notifikasi Transaksi Baru',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Tampilkan pemberitahuan saat transaksi selesai',
                    style: TextStyle(fontSize: 12, color: AppColors.slate500),
                  ),
                  value: tx,
                  onChanged: (v) {
                    setSheetState(() => tx = v);
                    setState(() => _notifTx = v);
                    toggle(_notifTxKey, v);
                  },
                ),
                const Divider(height: 1, color: AppColors.border),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.navy,
                  title: const Text(
                    'Peringatan Stok Menipis',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Tandai produk dengan sisa stok ≤ 5 di beranda',
                    style: TextStyle(fontSize: 12, color: AppColors.slate500),
                  ),
                  value: lowStock,
                  onChanged: (v) {
                    setSheetState(() => lowStock = v);
                    setState(() => _notifLowStock = v);
                    toggle(_notifLowStockKey, v);
                  },
                ),
                const Divider(height: 1, color: AppColors.border),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.navy,
                  title: const Text(
                    'Suara Scan & Kasir',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Bunyi konfirmasi saat barcode berhasil dipindai',
                    style: TextStyle(fontSize: 12, color: AppColors.slate500),
                  ),
                  value: sound,
                  onChanged: (v) {
                    setSheetState(() => sound = v);
                    setState(() => _notifSound = v);
                    toggle(_notifSoundKey, v);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── QRIS & Bluetooth helpers ───────────────────────────────────────────────
  Future<void> _configureQrisViaCamera() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(
          title: 'Scan QRIS Statis Toko',
          subtitle: 'Scan kertas/gambar QRIS statis milik toko Anda',
        ),
      ),
    );
    if (scanned == null || !mounted) return;
    await _saveQrisPayload(scanned);
  }

  Future<void> _configureQrisManual() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tempel Kode QRIS Statis'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: '00020101021126...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.navy),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan QRIS'),
          ),
        ],
      ),
    );
    final payload = ctrl.text;
    Future<void>.delayed(const Duration(milliseconds: 500), ctrl.dispose);
    if (ok == true && mounted) {
      await _saveQrisPayload(payload);
    }
  }

  Future<void> _saveQrisPayload(String payload) async {
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post(
        '/store/qris',
        data: {'qris_static_payload': payload.trim()},
      );
      if (auth.store != null) {
        final updated = auth.store!.copyWith(
          qrisConfigured: res['qris_configured'] == true,
          qrisMerchantName: res['qris_merchant_name'] as String?,
          qrisMerchantCity: res['qris_merchant_city'] as String?,
        );
        auth.updateStore(updated);
        if (mounted) context.read<PosProvider>().setStore(updated);
      }
      _toast(res['message'] as String? ?? 'QRIS berhasil disimpan!');
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  Future<void> _selectBluetoothPrinter() async {
    if (_printerBusy) return;
    setState(() => _printerBusy = true);
    try {
      final devices = await _printer.getPairedPrinters();
      if (!mounted) return;
      setState(() => _printerBusy = false);

      if (devices.isEmpty) {
        _toast(
          'Tidak ada printer Bluetooth ter-pair. Pair printer dulu di Pengaturan Bluetooth HP.',
          isError: true,
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Pilih Printer Bluetooth',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              ...devices.map(
                (d) => ListTile(
                  leading: const Icon(Icons.print_rounded),
                  title: Text(d.name),
                  subtitle: Text(d.macAdress),
                  onTap: () async {
                    Navigator.pop(ctx);
                    setState(() => _printerBusy = true);
                    try {
                      final ok = await _printer.connectAndSave(d);
                      if (mounted) {
                        setState(() {
                          _printerBusy = false;
                          if (ok) _savedPrinterName = d.name;
                        });
                        _toast(
                          ok
                              ? 'Printer "${d.name}" terhubung dan disimpan.'
                              : 'Gagal terhubung ke printer "${d.name}".',
                          isError: !ok,
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        setState(() => _printerBusy = false);
                        _toast(e.toString(), isError: true);
                      }
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _printerBusy = false);
        _toast(e.toString(), isError: true);
      }
    }
  }

  Future<void> _testPrint(int paperSize) async {
    final pos = context.read<PosProvider>();
    final auth = context.read<AuthProvider>();
    final baseStore = pos.store ?? auth.store;
    if (baseStore == null) {
      _toast('Data toko belum dimuat.', isError: true);
      return;
    }
    final storeForTest = StoreInfo(
      id: baseStore.id,
      slug: baseStore.slug,
      name: baseStore.name,
      address: baseStore.address,
      phone: baseStore.phone,
      logoUrl: baseStore.logoUrl,
      receiptFooter: baseStore.receiptFooter,
      paperSize: paperSize,
      qrisConfigured: baseStore.qrisConfigured,
      qrisMerchantName: baseStore.qrisMerchantName,
      qrisMerchantCity: baseStore.qrisMerchantCity,
    );
    try {
      await _printer.printTest(storeForTest);
      _toast('Tes cetak berhasil dikirim ke printer.');
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pos = context.watch<PosProvider>();
    final user = auth.user;
    final store = pos.store ?? auth.store;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Menu 1: Akun & Keamanan ────────────────────────────────
                  const _SettingsSectionLabel('AKUN & KEAMANAN'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.person_outline_rounded,
                        title: 'Profil',
                        subtitle: user != null
                            ? '${user.name} · ${user.email}'
                            : 'Ubah nama & email akun',
                        onTap: _openProfileSheet,
                      ),
                      _SettingsItem(
                        icon: Icons.lock_outline_rounded,
                        title: 'Ubah Kata Sandi',
                        subtitle: 'Perbarui kata sandi keamanan akun',
                        onTap: _openPasswordSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 2: Toko & Struk ───────────────────────────────────
                  const _SettingsSectionLabel('TOKO & STRUK'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.storefront_outlined,
                        title: 'Profil Toko',
                        subtitle: store != null
                            ? '${store.name}${store.qrisConfigured ? ' · QRIS Aktif' : ''}'
                            : 'Nama toko, alamat, telepon & QRIS',
                        onTap: _openStoreProfileSheet,
                      ),
                      _SettingsItem(
                        icon: Icons.receipt_long_outlined,
                        title: 'Struk',
                        subtitle:
                            '${store?.paperSize ?? 58}mm · ${_savedPrinterName ?? 'Printer belum dipilih'}',
                        onTap: _openReceiptSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 3: Preferensi ─────────────────────────────────────
                  const _SettingsSectionLabel('PREFERENSI'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notifikasi',
                        subtitle: _notifTx || _notifLowStock
                            ? 'Aktif · Transaksi & peringatan stok'
                            : 'Semua notifikasi dimatikan',
                        onTap: _openNotificationSheet,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  final String text;
  const _SettingsSectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: AppColors.slate500,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 58,
                endIndent: 16,
                color: AppColors.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, size: 19, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.slate400,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _SheetScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.slate300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    18,
                    20,
                    MediaQuery.of(context).viewInsets.bottom + 24,
                  ),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
