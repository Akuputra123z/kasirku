import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;

/// Palet warna resmi template MejaKas — Daftar (Putih), selaras 100% dengan LoginScreen.
abstract final class _RegPalette {
  static const Color navy = Color(0xFF131A38);
  static const Color orangeAccent = Color(0xFFFE932C);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inputBg = Color(0xFFF2F4EE);
  static const Color outlineVariant = Color(0xFFC0C9BE);
  static const Color onSurfaceVariant = Color(0xFF404941);
  static const Color danger = Color(0xFFBA1A1A);
  static const Color success = Color(0xFF14532D);
}

/// Halaman Registrasi Toko Baru MejaKas (Clean White + Organic Navy Accent + Pill Form),
/// mendukung pendaftaran manual + verifikasi OTP 6-digit dan Daftar dengan Google.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.initialServerUrl,
  });

  final String? initialServerUrl;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _storeName = TextEditingController();
  final _ownerName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();

  bool _hidePass = true;
  bool _busy = false;

  // Step 2: Verifikasi OTP Email (bila diaktifkan backend)
  bool _awaitingOtp = false;
  String _pendingEmail = '';
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _storeName.dispose();
    _ownerName.dispose();
    _email.dispose();
    _password.dispose();
    _otpCtrl.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  String _resolvedServerUrl() {
    final auth = context.read<AuthProvider>();
    return widget.initialServerUrl?.trim().isNotEmpty == true
        ? widget.initialServerUrl!.trim()
        : auth.api.baseUrl;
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

  void _showNotice(
    String message, {
    bool isError = false,
    bool isSuccess = false,
  }) {
    if (!mounted) return;
    if (isError) {
      showFormValidationAlert(context, message, 'Pendaftaran Gagal');
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: const StadiumBorder(),
          backgroundColor: isSuccess
              ? _RegPalette.success
              : _RegPalette.navy,
        ),
      );
  }

  Future<void> _submitManual() async {
    FocusScope.of(context).unfocus();
    if (_busy) return;
    if (!(_form.currentState?.validate() ?? false)) {
      showFormValidationAlert(
        context,
        'Lengkapi semua data pendaftaran dengan benar terlebih dahulu.',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final requiresOtp = await auth.register(
        serverUrl: _resolvedServerUrl(),
        storeName: _storeName.text.trim(),
        ownerName: _ownerName.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        rememberMe: true,
      );

      TextInput.finishAutofillContext();

      if (requiresOtp) {
        if (!mounted) return;
        setState(() {
          _awaitingOtp = true;
          _pendingEmail = _email.text.trim();
          _otpCtrl.clear();
        });
        _startCooldown(60);
        _showNotice(
          'Kode OTP 6 digit telah dikirim ke $_pendingEmail',
          isSuccess: true,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _otpFocus.requestFocus();
        });
      } else if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitOtp() async {
    FocusScope.of(context).unfocus();
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      _showNotice('Masukkan 6 digit kode OTP dari email Anda.', isError: true);
      return;
    }
    if (_busy) return;

    setState(() => _busy = true);
    try {
      await context.read<AuthProvider>().verifyRegistrationOtp(
            email: _pendingEmail,
            code: code,
            rememberMe: true,
          );
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendOtp() async {
    if (_resendCooldown > 0 || _busy) return;
    setState(() => _busy = true);
    try {
      await context
          .read<AuthProvider>()
          .resendRegistrationOtp(email: _pendingEmail);
      _startCooldown(60);
      _showNotice(
        'Kode OTP baru telah dikirim ke $_pendingEmail',
        isSuccess: true,
      );
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _registerWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    String? storeName = _storeName.text.trim();
    if (storeName.length < 2) {
      final storeCtrl = TextEditingController(text: storeName);
      storeName = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              4,
              24,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Daftar dengan Google',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _RegPalette.navy,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masukkan nama toko Anda dulu, lalu pilih akun Google.',
                  style: TextStyle(
                    fontSize: 13,
                    color: _RegPalette.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: storeCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                  decoration: _pillDecoration(
                    hintText: 'Nama Toko / Usaha',
                    suffixIcon: const Icon(
                      Icons.storefront_outlined,
                      size: 20,
                      color: _RegPalette.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(ctx).pop(storeCtrl.text.trim()),
                    style: FilledButton.styleFrom(
                      backgroundColor: _RegPalette.navy,
                      foregroundColor: _RegPalette.surface,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Lanjut Pilih Akun Google',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      Future<void>.delayed(const Duration(milliseconds: 400), storeCtrl.dispose);
    }

    if (storeName == null || !mounted) return;
    if (storeName.length < 2) {
      _showNotice('Nama toko minimal 2 karakter.', isError: true);
      return;
    }

    setState(() => _busy = true);
    try {
      final ok = await context.read<AuthProvider>().registerWithGoogle(
            serverUrl: _resolvedServerUrl(),
            storeName: storeName,
            rememberMe: true,
          );
      if (ok && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _pillDecoration({
    required String hintText,
    required Widget suffixIcon,
  }) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide(
        color: _RegPalette.outlineVariant.withValues(alpha: 0.6),
      ),
    );
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 14,
        color: _RegPalette.onSurfaceVariant.withValues(alpha: 0.75),
      ),
      filled: true,
      fillColor: _RegPalette.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      border: baseBorder,
      enabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _RegPalette.navy, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _RegPalette.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _RegPalette.danger, width: 1.5),
      ),
      suffixIcon: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: suffixIcon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final providerLoading =
        context.select<AuthProvider, bool>((a) => a.loading);
    final isBusy = _busy || providerLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: _RegPalette.surface,
          body: Stack(
            children: [
              // Top-Right Organic Accent Shape (MejaKas Navy #131A38 on Clean White)
              Positioned(
                top: -24,
                right: -24,
                child: IgnorePointer(
                  child: CustomPaint(
                    size: const Size(224, 224),
                    painter: _TopRightOrganicAccentPainter(),
                  ),
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - 40)
                              .clamp(0.0, double.infinity),
                          maxWidth: 448,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top-Left Brand Lockup
                            FadeSlideIn(
                              delay: Duration.zero,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: _RegPalette.navy,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Text(
                                          'M',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: _RegPalette.surface,
                                            height: 1.0,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Container(
                                          width: 14,
                                          height: 2.2,
                                          decoration: BoxDecoration(
                                            color: _RegPalette.orangeAccent,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'MejaKas',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                      color: _RegPalette.navy,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Main Content (Step 1 Form or Step 2 OTP)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: _awaitingOtp
                                  ? _buildOtpStep(isBusy)
                                  : _buildRegisterForm(isBusy),
                            ),

                            // Footer Sign In Link
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 300),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'Sudah punya akun? ',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _RegPalette.onSurfaceVariant,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: isBusy
                                          ? null
                                          : () {
                                              if (Navigator.of(context)
                                                  .canPop()) {
                                                Navigator.of(context).pop();
                                              }
                                            },
                                      child: const Text(
                                        'Masuk',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: _RegPalette.navy,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildRegisterForm(bool isBusy) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Headline + Subtitle
            const FadeSlideIn(
              delay: Duration(milliseconds: 50),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Buat Akun\nMejaKas Baru',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      height: 1.18,
                      letterSpacing: -0.5,
                      color: _RegPalette.navy,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Mulai kelola kasir dan laporan toko dalam satu menit.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: _RegPalette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Store Name Pill Input
            FadeSlideIn(
              delay: const Duration(milliseconds: 90),
              child: TextFormField(
                controller: _storeName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.organizationName],
                enabled: !isBusy,
                style: const TextStyle(fontSize: 14, color: _RegPalette.navy),
                decoration: _pillDecoration(
                  hintText: 'Nama Toko / Usaha',
                  suffixIcon: const Icon(
                    Icons.storefront_outlined,
                    size: 20,
                    color: _RegPalette.onSurfaceVariant,
                  ),
                ),
                validator: (val) => (val?.trim().length ?? 0) < 2
                    ? 'Nama toko minimal 2 karakter'
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Full Name Pill Input
            FadeSlideIn(
              delay: const Duration(milliseconds: 120),
              child: TextFormField(
                controller: _ownerName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                enabled: !isBusy,
                style: const TextStyle(fontSize: 14, color: _RegPalette.navy),
                decoration: _pillDecoration(
                  hintText: 'Nama Lengkap',
                  suffixIcon: const Icon(
                    Icons.person_outline_rounded,
                    size: 20,
                    color: _RegPalette.onSurfaceVariant,
                  ),
                ),
                validator: (val) => (val?.trim().length ?? 0) < 2
                    ? 'Nama lengkap minimal 2 karakter'
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Email Pill Input
            FadeSlideIn(
              delay: const Duration(milliseconds: 150),
              child: TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !isBusy,
                style: const TextStyle(fontSize: 14, color: _RegPalette.navy),
                decoration: _pillDecoration(
                  hintText: 'Email',
                  suffixIcon: const Icon(
                    Icons.mail_outline_rounded,
                    size: 20,
                    color: _RegPalette.onSurfaceVariant,
                  ),
                ),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty) return 'Email tidak boleh kosong';
                  if (!v.contains('@') || !v.contains('.')) {
                    return 'Format email tidak valid';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 12),

            // Password Pill Input
            FadeSlideIn(
              delay: const Duration(milliseconds: 180),
              child: TextFormField(
                controller: _password,
                obscureText: _hidePass,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !isBusy,
                onFieldSubmitted: (_) => _submitManual(),
                style: const TextStyle(fontSize: 14, color: _RegPalette.navy),
                decoration: _pillDecoration(
                  hintText: 'Buat Password',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _hidePass = !_hidePass),
                    tooltip: _hidePass
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    icon: Icon(
                      _hidePass
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: _RegPalette.onSurfaceVariant,
                    ),
                  ),
                ),
                validator: (val) => (val?.length ?? 0) < 8
                    ? 'Password minimal 8 karakter'
                    : null,
              ),
            ),
            const SizedBox(height: 20),

            // Primary Register Pill Button
            FadeSlideIn(
              delay: const Duration(milliseconds: 210),
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: isBusy ? null : _submitManual,
                  style: FilledButton.styleFrom(
                    backgroundColor: _RegPalette.navy,
                    foregroundColor: _RegPalette.surface,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: isBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Daftar Sekarang',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Divider: Atau Daftar Dengan
            FadeSlideIn(
              delay: const Duration(milliseconds: 240),
              child: Row(
                children: [
                  Expanded(
                    child: Divider(
                      height: 1,
                      color: _RegPalette.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'Atau Daftar Dengan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _RegPalette.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      height: 1,
                      color: _RegPalette.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Clean White Google Register Pill Button
            FadeSlideIn(
              delay: const Duration(milliseconds: 270),
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: isBusy ? null : _registerWithGoogle,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _RegPalette.surface,
                    foregroundColor: _RegPalette.navy,
                    side: const BorderSide(color: _RegPalette.outlineVariant),
                    shape: const StadiumBorder(),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _GoogleBrandGlyph(size: 18),
                      SizedBox(width: 10),
                      Text(
                        'Daftar dengan Google',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _RegPalette.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpStep(bool isBusy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Verifikasi\nEmail Anda',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.18,
            letterSpacing: -0.5,
            color: _RegPalette.navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Masukkan 6 digit kode OTP yang dikirim ke $_pendingEmail.',
          style: const TextStyle(
            fontSize: 14,
            height: 1.4,
            color: _RegPalette.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _otpCtrl,
          focusNode: _otpFocus,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 10,
            color: _RegPalette.navy,
          ),
          decoration: _pillDecoration(
            hintText: '000000',
            suffixIcon: const Icon(
              Icons.mark_email_read_outlined,
              size: 20,
              color: _RegPalette.onSurfaceVariant,
            ),
          ).copyWith(counterText: ''),
          onSubmitted: (_) => _submitOtp(),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: isBusy ? null : _submitOtp,
            style: FilledButton.styleFrom(
              backgroundColor: _RegPalette.navy,
              foregroundColor: _RegPalette.surface,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: isBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Verifikasi & Masuk',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: isBusy
                  ? null
                  : () => setState(() => _awaitingOtp = false),
              child: const Text(
                'Ubah Email',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _RegPalette.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: (_resendCooldown > 0 || isBusy) ? null : _resendOtp,
              child: Text(
                _resendCooldown > 0
                    ? 'Kirim Ulang (${_resendCooldown}d)'
                    : 'Kirim Ulang OTP',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _RegPalette.navy,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bentuk organik Navy MejaKas di pojok kanan atas (sesuai path SVG template).
class _TopRightOrganicAccentPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 220.0;
    final sy = size.height / 220.0;

    final path = Path()
      ..moveTo(110 * sx, 0)
      ..lineTo(220 * sx, 0)
      ..lineTo(220 * sx, 145 * sy)
      ..cubicTo(192 * sx, 140 * sy, 175 * sx, 112 * sy, 152 * sx, 128 * sy)
      ..cubicTo(128 * sx, 145 * sy, 104 * sx, 176 * sy, 76 * sx, 156 * sy)
      ..cubicTo(48 * sx, 136 * sy, 86 * sx, 78 * sy, 96 * sx, 48 * sy)
      ..cubicTo(104 * sx, 24 * sy, 102 * sx, 10 * sy, 110 * sx, 0)
      ..close();

    final paint = Paint()
      ..color = _RegPalette.navy.withValues(alpha: 0.95)
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ikon Google "G" 4 warna presisi (tanpa aset eksternal).
class _GoogleBrandGlyph extends StatelessWidget {
  const _GoogleBrandGlyph({this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleGlyphPainter(),
    );
  }
}

class _GoogleGlyphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final strokeWidth = size.width * 0.21;
    final arcRect = rect.deflate(strokeWidth / 2);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(arcRect, -2.55, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    canvas.drawArc(arcRect, 2.35, 1.45, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(arcRect, 0.72, 1.70, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(arcRect, -0.08, 0.92, false, arcPaint(const Color(0xFF4285F4)));

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        size.height * 0.41,
        size.width * 0.48,
        strokeWidth * 0.92,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
