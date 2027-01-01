import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/business_category.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/local_notification_service.dart';
import '../utils/form_feedback.dart';
import '../services/receipt_printer_service.dart';
import '../theme/app_theme.dart';
import 'scanner_screen.dart';

const String kNotifTxKey = 'mejakas_notif_tx';
const String kNotifLowStockKey = 'mejakas_notif_low_stock';
const String kNotifSoundKey = 'mejakas_notif_sound';

void _showSettingsToast(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: isError ? AppColors.danger : AppColors.navy,
      ),
    );
}

InputDecoration _pageInputDecoration(String label, {String? hint, Widget? suffix}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.paper,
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
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  );
}

class _SettingsPageScaffold extends StatelessWidget {
  final String title;
  final Widget body;

  const _SettingsPageScaffold({
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SettingsCard({
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _FieldSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _FieldSectionTitle({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.slate500,
            ),
          ),
        ],
      ],
    );
  }
}

class _PrimarySaveButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback onPressed;

  const _PrimarySaveButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 1A. FULL PAGE: PROFIL AKUN
// ═════════════════════════════════════════════════════════════════════════════
class ProfileSettingsPage extends StatefulWidget {
  const ProfileSettingsPage({super.key});

  @override
  State<ProfileSettingsPage> createState() => _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends State<ProfileSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _emailCtrl = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(context);
      return;
    }
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.put(
        '/account/profile',
        data: {
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
        },
      );
      if (res['user'] is Map<String, dynamic>) {
        auth.updateUser(
          UserProfile.fromJson(res['user'] as Map<String, dynamic>),
        );
      }
      if (!mounted) return;
      _showSettingsToast(
        context,
        res['message'] as String? ?? 'Profil berhasil diperbarui.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSettingsToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final initial = (user?.name.isNotEmpty == true ? user!.name[0] : 'M')
        .toUpperCase();

    return _SettingsPageScaffold(
      title: 'Profil Akun',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SettingsCard(
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.amber,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? '-',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (user?.storeRole ?? 'staff').toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldSectionTitle(
                    title: 'Informasi Akun',
                    subtitle: 'Nama dan email digunakan untuk masuk ke Mejakas',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _pageInputDecoration('Nama Lengkap'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _pageInputDecoration('Email'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Format email tidak valid'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  _PrimarySaveButton(
                    label: 'Simpan Perubahan',
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 1B. FULL PAGE: UBAH KATA SANDI
// ═════════════════════════════════════════════════════════════════════════════
class PasswordSettingsPage extends StatefulWidget {
  const PasswordSettingsPage({super.key});

  @override
  State<PasswordSettingsPage> createState() => _PasswordSettingsPageState();
}

class _PasswordSettingsPageState extends State<PasswordSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _saving = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(context);
      return;
    }
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.put(
        '/account/password',
        data: {
          'current_password': _currentCtrl.text,
          'password': _newCtrl.text,
          'password_confirmation': _confirmCtrl.text,
        },
      );
      if (!mounted) return;
      _showSettingsToast(
        context,
        res['message'] as String? ?? 'Kata sandi berhasil diperbarui.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSettingsToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: 'Ubah Kata Sandi',
      body: Form(
        key: _formKey,
        child: _SettingsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FieldSectionTitle(
                title: 'Keamanan Akun',
                subtitle: 'Gunakan minimal 8 karakter dengan kombinasi huruf & angka',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _currentCtrl,
                obscureText: _obscureCurrent,
                decoration: _pageInputDecoration(
                  'Kata Sandi Saat Ini',
                  suffix: IconButton(
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                      color: AppColors.slate500,
                    ),
                    onPressed: () =>
                        setState(() => _obscureCurrent = !_obscureCurrent),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Kata sandi saat ini wajib diisi'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _newCtrl,
                obscureText: _obscureNew,
                decoration: _pageInputDecoration(
                  'Kata Sandi Baru',
                  suffix: IconButton(
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                      color: AppColors.slate500,
                    ),
                    onPressed: () => setState(() => _obscureNew = !_obscureNew),
                  ),
                ),
                validator: (v) => (v == null || v.length < 8)
                    ? 'Kata sandi baru minimal 8 karakter'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscureConfirm,
                decoration: _pageInputDecoration(
                  'Konfirmasi Kata Sandi Baru',
                  suffix: IconButton(
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                      color: AppColors.slate500,
                    ),
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
                validator: (v) => (v != _newCtrl.text)
                    ? 'Konfirmasi kata sandi tidak cocok'
                    : null,
              ),
              const SizedBox(height: 20),
              _PrimarySaveButton(
                label: 'Perbarui Kata Sandi',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 2A. FULL PAGE: PROFIL TOKO + UPLOAD LOGO + QRIS
// ═════════════════════════════════════════════════════════════════════════════
class StoreProfileSettingsPage extends StatefulWidget {
  const StoreProfileSettingsPage({super.key});

  @override
  State<StoreProfileSettingsPage> createState() =>
      _StoreProfileSettingsPageState();
}

class _StoreProfileSettingsPageState extends State<StoreProfileSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _phoneCtrl;
  late String _businessCategory;

  Uint8List? _pickedLogoBytes;
  String? _pickedLogoName;
  bool _removeLogo = false;
  bool _saving = false;
  bool _qrisBusy = false;

  @override
  void initState() {
    super.initState();
    final pos = context.read<PosProvider>();
    final auth = context.read<AuthProvider>();
    final store = pos.store ?? auth.store;
    _nameCtrl = TextEditingController(text: store?.name ?? '');
    _addressCtrl = TextEditingController(text: store?.address ?? '');
    _phoneCtrl = TextEditingController(text: store?.phone ?? '');
    _businessCategory =
        BusinessCategories.byKey(store?.businessCategory).key;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _showSettingsToast(context, 'File gambar kosong.', isError: true);
        return;
      }
      setState(() {
        _pickedLogoBytes = bytes;
        _pickedLogoName = picked.name.isNotEmpty ? picked.name : 'logo.jpg';
        _removeLogo = false;
      });
    } catch (e) {
      if (!mounted) return;
      _showSettingsToast(context, 'Gagal memilih gambar: $e', isError: true);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(context);
      return;
    }
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final pos = context.read<PosProvider>();

      final Map<String, dynamic> res;
      if (_pickedLogoBytes != null || _removeLogo) {
        res = await auth.api.postMultipart(
          '/store/profile',
          fields: {
            'name': _nameCtrl.text.trim(),
            'business_category': _businessCategory,
            'address': _addressCtrl.text.trim(),
            'phone': _phoneCtrl.text.trim(),
            if (_removeLogo && _pickedLogoBytes == null) 'remove_logo': '1',
          },
          fileBytes: _pickedLogoBytes,
          fileName: _pickedLogoName,
          fileField: 'logo',
        );
      } else {
        res = await auth.api.put(
          '/store/profile',
          data: {
            'name': _nameCtrl.text.trim(),
            'business_category': _businessCategory,
            'address': _addressCtrl.text.trim(),
            'phone': _phoneCtrl.text.trim(),
          },
        );
      }

      if (res['store'] is Map<String, dynamic>) {
        final updated = StoreInfo.fromJson(res['store'] as Map<String, dynamic>);
        auth.updateStore(updated);
        pos.setStore(updated);
      }
      if (!mounted) return;
      _showSettingsToast(
        context,
        res['message'] as String? ?? 'Profil toko berhasil disimpan.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSettingsToast(context, e.toString(), isError: true);
    }
  }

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
    if (payload.trim().isEmpty) return;
    setState(() => _qrisBusy = true);
    try {
      final auth = context.read<AuthProvider>();
      final pos = context.read<PosProvider>();
      final res = await auth.api.post(
        '/store/qris',
        data: {'qris_static_payload': payload.trim()},
      );
      final currentStore = pos.store ?? auth.store;
      if (currentStore != null) {
        final updated = currentStore.copyWith(
          qrisConfigured: res['qris_configured'] == true,
          qrisMerchantName: res['qris_merchant_name'] as String?,
          qrisMerchantCity: res['qris_merchant_city'] as String?,
        );
        auth.updateStore(updated);
        pos.setStore(updated);
      }
      if (!mounted) return;
      _showSettingsToast(
        context,
        res['message'] as String? ?? 'QRIS berhasil disimpan!',
      );
    } catch (e) {
      if (!mounted) return;
      _showSettingsToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _qrisBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final auth = context.watch<AuthProvider>();
    final store = pos.store ?? auth.store;
    final existingLogoUrl = _removeLogo ? null : store?.logoUrl;
    final hasAnyLogo =
        _pickedLogoBytes != null ||
        (existingLogoUrl != null && existingLogoUrl.isNotEmpty);

    return _SettingsPageScaffold(
      title: 'Profil Toko',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Logo Toko Card ──────────────────────────────────────────────
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldSectionTitle(
                    title: 'Logo Toko',
                    subtitle: 'Tampil pada struk digital dan struk thermal',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _buildLogoPreview(existingLogoUrl),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _saving ? null : _pickLogo,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.upload_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    hasAnyLogo ? 'Ganti Logo' : 'Upload Logo',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (hasAnyLogo)
                                  TextButton(
                                    onPressed: _saving
                                        ? null
                                        : () => setState(() {
                                              _pickedLogoBytes = null;
                                              _pickedLogoName = null;
                                              _removeLogo = true;
                                            }),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.danger,
                                    ),
                                    child: const Text(
                                      'Hapus',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Format PNG/JPG, disarankan rasio 1:1 (maks. 2 MB)',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.slate500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Identitas Toko Card ─────────────────────────────────────────
            _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldSectionTitle(
                    title: 'Identitas Toko',
                    subtitle: 'Ditampilkan di header struk dan halaman kasir',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _pageInputDecoration('Nama Toko'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama toko minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _saving
                        ? null
                        : () async {
                            final picked = await showBusinessCategoryPicker(
                              context,
                              selectedKey: _businessCategory,
                            );
                            if (picked != null && mounted) {
                              setState(() => _businessCategory = picked.key);
                            }
                          },
                    child: InputDecorator(
                      decoration: _pageInputDecoration('Kategori Usaha'),
                      child: Row(
                        children: [
                          Icon(
                            BusinessCategories.byKey(_businessCategory).icon,
                            size: 18,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              BusinessCategories.byKey(_businessCategory).label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: AppColors.slate500,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    decoration: _pageInputDecoration('Alamat Toko'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: _pageInputDecoration('No. Telepon / WhatsApp'),
                  ),
                  const SizedBox(height: 20),
                  _PrimarySaveButton(
                    label: 'Simpan Profil Toko',
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── QRIS Statis Card ────────────────────────────────────────────
            _SettingsCard(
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
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (store?.qrisConfigured ?? false)
                              ? AppColors.greenSoft
                              : AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          (store?.qrisConfigured ?? false)
                              ? 'Aktif'
                              : 'Belum diatur',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: (store?.qrisConfigured ?? false)
                                ? AppColors.green
                                : AppColors.amberDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (store?.qrisMerchantName != null &&
                      store!.qrisMerchantName!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${store.qrisMerchantName}${store.qrisMerchantCity?.isNotEmpty == true ? ' · ${store.qrisMerchantCity}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.slate500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _qrisBusy ? null : _configureQrisViaCamera,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            'Scan QRIS',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _qrisBusy ? null : _configureQrisManual,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            side: const BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.paste_rounded, size: 16),
                          label: const Text(
                            'Tempel Kode',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPreview(String? existingLogoUrl) {
    if (_pickedLogoBytes != null) {
      return Image.memory(
        _pickedLogoBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _logoPlaceholder(),
      );
    }
    if (existingLogoUrl != null && existingLogoUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: existingLogoUrl,
        fit: BoxFit.cover,
        placeholder: (_, __) => const Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (_, __, ___) => _logoPlaceholder(),
      );
    }
    return _logoPlaceholder();
  }

  Widget _logoPlaceholder() {
    return const Center(
      child: Icon(
        Icons.storefront_outlined,
        size: 30,
        color: AppColors.slate400,
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 2B. FULL PAGE: STRUK & PRINTER THERMAL (WITH LIVE RECEIPT PREVIEW)
// ═════════════════════════════════════════════════════════════════════════════
class ReceiptSettingsPage extends StatefulWidget {
  const ReceiptSettingsPage({super.key});

  @override
  State<ReceiptSettingsPage> createState() => _ReceiptSettingsPageState();
}

class _ReceiptSettingsPageState extends State<ReceiptSettingsPage> {
  final _printer = ReceiptPrinterService();
  late final TextEditingController _footerCtrl;
  late int _paperSize;
  String? _savedPrinterName;
  bool _saving = false;
  bool _printerBusy = false;

  @override
  void initState() {
    super.initState();
    final pos = context.read<PosProvider>();
    final auth = context.read<AuthProvider>();
    final store = pos.store ?? auth.store;
    _paperSize = store?.paperSize ?? 58;
    _footerCtrl = TextEditingController(
      text: store?.receiptFooter ?? 'TERIMA KASIH',
    );
    _footerCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadPrinter();
  }

  Future<void> _loadPrinter() async {
    final name = await _printer.getSavedPrinterName();
    if (mounted) setState(() => _savedPrinterName = name);
  }

  @override
  void dispose() {
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final pos = context.read<PosProvider>();
      final res = await auth.api.put(
        '/store/profile',
        data: {
          'paper_size': _paperSize,
          'receipt_footer': _footerCtrl.text.trim(),
        },
      );
      if (res['store'] is Map<String, dynamic>) {
        final updated = StoreInfo.fromJson(res['store'] as Map<String, dynamic>);
        auth.updateStore(updated);
        pos.setStore(updated);
      }
      if (!mounted) return;
      _showSettingsToast(context, 'Pengaturan struk berhasil disimpan.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSettingsToast(context, e.toString(), isError: true);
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
        _showSettingsToast(
          context,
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
                        _showSettingsToast(
                          context,
                          ok
                              ? 'Printer "${d.name}" terhubung dan disimpan.'
                              : 'Gagal terhubung ke printer "${d.name}".',
                          isError: !ok,
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        setState(() => _printerBusy = false);
                        _showSettingsToast(context, e.toString(), isError: true);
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
        _showSettingsToast(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _testPrint() async {
    final pos = context.read<PosProvider>();
    final auth = context.read<AuthProvider>();
    final baseStore = pos.store ?? auth.store;
    if (baseStore == null) {
      _showSettingsToast(context, 'Data toko belum dimuat.', isError: true);
      return;
    }
    final storeForTest = StoreInfo(
      id: baseStore.id,
      slug: baseStore.slug,
      name: baseStore.name,
      address: baseStore.address,
      phone: baseStore.phone,
      logoUrl: baseStore.logoUrl,
      receiptFooter: _footerCtrl.text.trim().isNotEmpty
          ? _footerCtrl.text.trim()
          : baseStore.receiptFooter,
      paperSize: _paperSize,
      qrisConfigured: baseStore.qrisConfigured,
      qrisMerchantName: baseStore.qrisMerchantName,
      qrisMerchantCity: baseStore.qrisMerchantCity,
    );
    try {
      await _printer.printTest(storeForTest);
      if (mounted) {
        _showSettingsToast(context, 'Tes cetak berhasil dikirim ke printer.');
      }
    } catch (e) {
      if (mounted) {
        _showSettingsToast(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final auth = context.watch<AuthProvider>();
    final store = pos.store ?? auth.store;

    return _SettingsPageScaffold(
      title: 'Struk & Printer',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Live Mini Preview Struk ───────────────────────────────────────
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'PREVIEW STRUK',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AppColors.slate500,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: _paperSize == 80 ? 290 : 235,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      if (store?.logoUrl != null &&
                          store!.logoUrl!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: store.logoUrl!,
                            width: 48,
                            height: 48,
                            fit: BoxFit.contain,
                            errorWidget: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        (store?.name ?? 'MEJAKAS').toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      if (store != null && store.address.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          store.address,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.slate600,
                          ),
                        ),
                      ],
                      if (store != null && store.phone.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          'Telp: ${store.phone}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.slate600,
                          ),
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1, color: AppColors.slate300),
                      ),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '1x Kopi Susu',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            'Rp 18.000',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1, color: AppColors.slate300),
                      ),
                      Text(
                        _footerCtrl.text.trim().isNotEmpty
                            ? _footerCtrl.text.trim()
                            : 'TERIMA KASIH',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Pengaturan Kertas & Footer ────────────────────────────────────
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _FieldSectionTitle(
                  title: 'Format Struk',
                  subtitle: 'Sesuaikan lebar kertas thermal dan pesan bawah struk',
                ),
                const SizedBox(height: 14),
                const Text(
                  'Ukuran Kertas Thermal',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [58, 80].map((size) {
                    final selected = _paperSize == size;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: size == 58 ? 10 : 0),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _paperSize = size),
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
                              '$size mm',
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
                TextFormField(
                  controller: _footerCtrl,
                  maxLines: 2,
                  decoration: _pageInputDecoration(
                    'Pesan Footer Struk',
                    hint: 'Contoh: Terima kasih telah berbelanja!',
                  ),
                ),
                const SizedBox(height: 20),
                _PrimarySaveButton(
                  label: 'Simpan Pengaturan Struk',
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Printer Bluetooth Thermal ─────────────────────────────────────
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldSectionTitle(
                  title: 'Printer Bluetooth Thermal',
                  subtitle: 'Hubungkan printer ESC/POS 58mm atau 80mm',
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.print_outlined,
                        size: 20,
                        color: AppColors.navy,
                      ),
                      const SizedBox(width: 10),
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
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _printerBusy ? null : _selectBluetoothPrinter,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.navy,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          _printerBusy ? 'Mencari...' : 'Pilih Printer',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _savedPrinterName == null ? null : _testPrint,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.navy,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Tes Cetak',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 3. FULL PAGE: PREFERENSI → NOTIFIKASI
// ═════════════════════════════════════════════════════════════════════════════
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  bool _notifTx = true;
  bool _notifLowStock = true;
  bool _notifSound = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifTx = prefs.getBool(kNotifTxKey) ?? true;
      _notifLowStock = prefs.getBool(kNotifLowStockKey) ?? true;
      _notifSound = prefs.getBool(kNotifSoundKey) ?? true;
    });
  }

  Future<void> _set(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    if (value) {
      await LocalNotificationService.instance.requestPermission();
    }
  }

  Future<void> _sendTestNotification() async {
    final granted = await LocalNotificationService.instance.showTestNotification();
    if (!mounted) return;
    _showSettingsToast(
      context,
      granted
          ? 'Notifikasi tes dikirim! Periksa bilah notifikasi HP Anda.'
          : 'Izin notifikasi belum aktif. Aktifkan di Pengaturan HP.',
      isError: !granted,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: 'Notifikasi',
      body: _SettingsCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.navy,
              title: const Text(
                'Notifikasi Transaksi Baru',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              subtitle: const Text(
                'Tampilkan pemberitahuan saat transaksi selesai',
                style: TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
              value: _notifTx,
              onChanged: (v) {
                setState(() => _notifTx = v);
                _set(kNotifTxKey, v);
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
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              subtitle: const Text(
                'Tandai produk dengan sisa stok ≤ 5 di beranda',
                style: TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
              value: _notifLowStock,
              onChanged: (v) {
                setState(() => _notifLowStock = v);
                _set(kNotifLowStockKey, v);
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
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              subtitle: const Text(
                'Bunyi konfirmasi saat barcode berhasil dipindai',
                style: TextStyle(fontSize: 12, color: AppColors.slate500),
              ),
              value: _notifSound,
              onChanged: (v) {
                setState(() => _notifSound = v);
                _set(kNotifSoundKey, v);
              },
            ),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 10),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: OutlinedButton.icon(
                  onPressed: _sendTestNotification,
                  icon: const Icon(Icons.notifications_active_outlined, size: 18),
                  label: const Text(
                    'Kirim Notifikasi Tes',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    side: const BorderSide(color: AppColors.border),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ═════════════════════════════════════════════════════════════════════════════
// 3B. FULL PAGE: PIN KEAMANAN OWNER (OTORISASI VOID / RETUR)
// ═════════════════════════════════════════════════════════════════════════════
class OwnerPinSettingsPage extends StatefulWidget {
  const OwnerPinSettingsPage({super.key});

  @override
  State<OwnerPinSettingsPage> createState() => _OwnerPinSettingsPageState();
}

class _OwnerPinSettingsPageState extends State<OwnerPinSettingsPage> {
  final _currentCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _hasPin = false;
  bool _canManage = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _currentCtrl.dispose();
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final res =
          await context.read<AuthProvider>().api.get('/store/owner-pin');
      if (!mounted) return;
      setState(() {
        _hasPin = res['has_pin'] == true;
        _canManage = res['can_manage'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _savePin() async {
    FocusScope.of(context).unfocus();
    final pin = _pinCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    final current = _currentCtrl.text.trim();

    if (_hasPin && current.length != 6) {
      _showSettingsToast(context, 'Masukkan 6 digit PIN saat ini.', isError: true);
      return;
    }
    if (pin.length != 6) {
      _showSettingsToast(context, 'PIN baru harus 6 digit angka.', isError: true);
      return;
    }
    if (pin != confirm) {
      _showSettingsToast(context, 'Konfirmasi PIN tidak cocok.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await context.read<AuthProvider>().api.put(
        '/store/owner-pin',
        data: {
          'pin': pin,
          if (_hasPin) 'current_pin': current,
        },
      );
      if (!mounted) return;
      _currentCtrl.clear();
      _pinCtrl.clear();
      _confirmCtrl.clear();
      setState(() => _hasPin = true);
      _showSettingsToast(context, 'PIN Keamanan Owner berhasil disimpan.');
    } catch (e) {
      if (mounted) {
        _showSettingsToast(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: 'PIN Keamanan Owner',
      body: _loading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: AppColors.navy),
              ),
            )
          : _SettingsCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _hasPin
                              ? AppColors.greenSoft
                              : AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _hasPin
                              ? Icons.verified_user_rounded
                              : Icons.pin_outlined,
                          color: _hasPin ? AppColors.green : AppColors.navy,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _hasPin
                                  ? 'PIN Owner Aktif'
                                  : 'PIN Owner Belum Diatur',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Diminta setiap kali kasir membatalkan / retur transaksi.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.slate500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!_canManage) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Hanya Pemilik atau Admin toko yang dapat mengatur PIN Keamanan.',
                      style: TextStyle(fontSize: 13, color: AppColors.slate500),
                    ),
                  ] else ...[
                    const SizedBox(height: 18),
                    if (_hasPin) ...[
                      TextField(
                        controller: _currentCtrl,
                        obscureText: true,
                        maxLength: 6,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          counterText: '',
                          labelText: 'PIN Saat Ini (6 digit)',
                          hintText: '••••••',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _pinCtrl,
                      obscureText: true,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        counterText: '',
                        labelText: 'PIN Baru (6 digit angka)',
                        hintText: '••••••',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirmCtrl,
                      obscureText: true,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        counterText: '',
                        labelText: 'Konfirmasi PIN Baru',
                        hintText: '••••••',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _saving ? null : _savePin,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _hasPin ? 'Perbarui PIN Owner' : 'Simpan PIN Owner',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 4. FULL PAGE: KEBIJAKAN PRIVASI (IN-APP PLAY STORE COMPLIANCE)
// ═════════════════════════════════════════════════════════════════════════════
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  static const _webUrl = 'https://mejakas.com/privacy-policy';

  @override
  Widget build(BuildContext context) {
    return _SettingsPageScaffold(
      title: 'Kebijakan Privasi',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldSectionTitle(
                  title: 'Kebijakan Privasi Mejakas',
                  subtitle: 'Aplikasi Web & Mobile (com.mejakas.pos)',
                ),
                const SizedBox(height: 14),
                const _PolicyBlock(
                  heading: '1. Data yang Kami Kumpulkan',
                  body:
                      'Kami mengumpulkan informasi akun (nama, email, peran pengguna, serta profil dasar jika masuk dengan Google Sign-In) dan data operasional toko Anda (produk, foto produk, logo toko, pelanggan, promo, shift, serta transaksi POS).',
                ),
                const _PolicyBlock(
                  heading: '2. Penggunaan Izin Perangkat',
                  body:
                      '• Kamera: khusus untuk memindai barcode produk, QRIS statis toko, dan foto produk atas perintah pengguna.\n'
                      '• Galeri: khusus saat pengguna memilih foto produk atau logo toko.\n'
                      '• Bluetooth: khusus untuk koneksi ke printer struk thermal ESC/POS.\n'
                      '• Internet: untuk sinkronisasi aman (HTTPS/TLS) dengan server Mejakas.',
                ),
                const _PolicyBlock(
                  heading: '3. Keamanan & Perlindungan Data',
                  body:
                      'Seluruh komunikasi dilindungi enkripsi HTTPS/TLS, kata sandi di-hash dengan bcrypt, token login disimpan pada penyimpanan aman perangkat (Keystore/Keychain), dan data setiap toko terisolasi ketat. Kami tidak pernah menjual data Anda kepada pihak ketiga.',
                ),
                const _PolicyBlock(
                  heading: '4. Hak Pengguna & Kontak',
                  body:
                      'Anda dapat memperbarui profil atau menghapus akun secara permanen kapan saja melalui menu Pengaturan → Hapus Akun, atau melalui email support@mejakas.com.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(const ClipboardData(text: _webUrl));
                    if (context.mounted) {
                      _showSettingsToast(
                        context,
                        'Tautan $_webUrl disalin ke clipboard.',
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text(
                    'Salin Tautan Kebijakan Privasi Web',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  final String heading;
  final String body;

  const _PolicyBlock({required this.heading, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.55,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 5. FULL PAGE: HAPUS AKUN PERMANEN (IN-APP PLAY STORE COMPLIANCE)
// ═════════════════════════════════════════════════════════════════════════════
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _formKey = GlobalKey<FormState>();
  final _confirmCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());

  bool _otpSent = false;
  bool _sendingOtp = false;
  bool _deleting = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _confirmCtrl.dispose();
    _reasonCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpFocusNodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  void _clearOtpBoxes() {
    for (final c in _otpCtrls) {
      c.clear();
    }
  }

  String _maskEmail(String email) {
    final parts = email.split('@');
    if (parts.length != 2 || parts[0].isEmpty) return email;
    final name = parts[0];
    final visible =
        name.length <= 3 ? name.substring(0, 1) : name.substring(0, 3);
    return '$visible***@${parts[1]}';
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  void _handleOtpBoxChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _otpCtrls[i].text = i < digits.length ? digits[i] : '';
      }
      final nextFocus = digits.length >= 6 ? 5 : digits.length;
      _otpFocusNodes[nextFocus].requestFocus();
      setState(() {});
      return;
    }

    if (digits != value) {
      _otpCtrls[index].text = digits;
      _otpCtrls[index].selection =
          TextSelection.collapsed(offset: digits.length);
    }

    if (digits.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (digits.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
    setState(() {});
  }

  Future<void> _requestOtp({bool isResend = false}) async {
    FocusScope.of(context).unfocus();
    if (_sendingOtp || _deleting) return;
    if (!isResend && !(_formKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(
        context,
        'Ketik "HAPUS" terlebih dahulu sebelum meminta kode OTP.',
      );
      return;
    }
    if (isResend && _resendCooldown > 0) return;

    setState(() => _sendingOtp = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post('/account/delete/send-otp');
      if (!mounted) return;
      final cooldown = (res['cooldown_seconds'] as num?)?.toInt() ?? 60;
      setState(() {
        _otpSent = true;
        _sendingOtp = false;
        _clearOtpBoxes();
      });
      _startCooldown(cooldown);
      _showSettingsToast(
        context,
        res['message'] as String? ??
            'Kode OTP 6 digit telah dikirim ke email Anda.',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocusNodes.first.requestFocus();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingOtp = false);
      _showSettingsToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _submitDelete() async {
    FocusScope.of(context).unfocus();
    if (_deleting || _sendingOtp) return;

    final code = _otpCode;
    if (code.length != 6) {
      showFormValidationAlert(
        context,
        'Lengkapi 6 digit kode OTP yang dikirim ke email Anda.',
      );
      return;
    }

    setState(() => _deleting = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post(
        '/account/delete',
        data: {
          'confirmation': _confirmCtrl.text.trim().toUpperCase(),
          'otp_code': code,
          'reason': _reasonCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      _showSettingsToast(
        context,
        res['message'] as String? ?? 'Akun Anda berhasil dihapus.',
      );
      await auth.logout();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      _showSettingsToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final busy = _sendingOtp || _deleting;

    return _SettingsPageScaffold(
      title: 'Hapus Akun',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: AppColors.danger,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Tindakan Permanen',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Menghapus akun akan mencabut seluruh sesi login, menghapus profil akun, dan menghapus akses Anda ke toko MejaKas secara permanen. Verifikasi kode OTP email diperlukan demi keamanan.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SettingsCard(
              child: _otpSent
                  ? _buildOtpVerificationStep(user?.email ?? '', busy)
                  : _buildConfirmationStep(user?.email, busy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmationStep(String? email, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldSectionTitle(
          title: 'Langkah 1 dari 2 · Konfirmasi',
          subtitle: email != null && email.isNotEmpty
              ? 'Kode OTP akan dikirim ke ${_maskEmail(email)}'
              : 'Masukkan konfirmasi untuk menerima kode OTP',
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _reasonCtrl,
          enabled: !busy,
          maxLines: 2,
          decoration: _pageInputDecoration(
            'Alasan (Opsional)',
            hint: 'Masukan Anda membantu kami berkembang',
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _confirmCtrl,
          enabled: !busy,
          textCapitalization: TextCapitalization.characters,
          decoration: _pageInputDecoration(
            'Ketik "HAPUS" untuk konfirmasi',
            hint: 'HAPUS',
          ),
          validator: (v) => (v?.trim().toUpperCase() != 'HAPUS')
              ? 'Ketik HAPUS dengan benar untuk melanjutkan'
              : null,
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy ? null : () => _requestOtp(),
            child: _sendingOtp
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Kirim Kode OTP ke Email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtpVerificationStep(String email, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldSectionTitle(
          title: 'Langkah 2 dari 2 · Verifikasi OTP',
          subtitle: email.isNotEmpty
              ? 'Masukkan 6 digit kode OTP yang dikirim ke ${_maskEmail(email)}'
              : 'Masukkan 6 digit kode OTP dari email Anda',
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (ctx, constraints) {
            final gap = constraints.maxWidth < 300 ? 5.0 : 8.0;
            final fontSize = constraints.maxWidth < 300 ? 18.0 : 21.0;
            return Row(
              children: List.generate(6, (idx) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: idx == 5 ? 0 : gap),
                    child: SizedBox(
                      height: 52,
                      child: TextField(
                        controller: _otpCtrls[idx],
                        focusNode: _otpFocusNodes[idx],
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        textInputAction: idx == 5
                            ? TextInputAction.done
                            : TextInputAction.next,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '•',
                          filled: true,
                          fillColor: AppColors.slate50,
                          contentPadding: EdgeInsets.zero,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.slate200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.slate200),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.danger,
                              width: 1.5,
                            ),
                          ),
                        ),
                        onChanged: (v) => _handleOtpBoxChanged(idx, v),
                        onSubmitted: (_) {
                          if (idx == 5) _submitDelete();
                        },
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Belum menerima kode?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: (_resendCooldown > 0 || busy)
                  ? null
                  : () => _requestOtp(isResend: true),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _resendCooldown > 0
                    ? 'Kirim Ulang (${_formatCountdown(_resendCooldown)})'
                    : 'Kirim Ulang Sekarang',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: busy ? null : _submitDelete,
            child: _deleting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Verifikasi & Hapus Akun Permanen',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                    _otpSent = false;
                    _clearOtpBoxes();
                  }),
          child: const Text(
            'Kembali ke Konfirmasi',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.slate600,
            ),
          ),
        ),
      ],
    );
  }
}
