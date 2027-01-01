import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/business_category.dart';
import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/auth_theme_tokens.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;

/// Halaman Registrasi Toko Baru MejaKas (Mode Terang & Mode Gelap Navy + Organic Accent + Pill Form),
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
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());

  bool _hidePass = true;
  bool _busy = false;
  String _businessCategory = BusinessCategories.defaultKey;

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
    final visible = name.length <= 3 ? name.substring(0, 1) : name.substring(0, 3);
    return '$visible***@${parts[1]}';
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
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
    final p = AuthPalette.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(color: isSuccess ? Colors.white : p.primaryBtnFg),
          ),
          behavior: SnackBarBehavior.floating,
          shape: const StadiumBorder(),
          backgroundColor: isSuccess
              ? const Color(0xFF14532D)
              : p.primaryBtnBg,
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
        businessCategory: _businessCategory,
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
          _clearOtpBoxes();
        });
        _startCooldown(45);
        _showNotice(
          'Kode OTP 6 digit telah dikirim ke $_pendingEmail',
          isSuccess: true,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _otpFocusNodes.first.requestFocus();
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
    final code = _otpCode;
    if (code.length != 6) {
      _showNotice('Lengkapi 6 digit kode OTP dari email Anda.', isError: true);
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
      final p = AuthPalette.of(context);
      final storeCtrl = TextEditingController(text: storeName);
      storeName = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: p.isDark ? p.inputBg : p.surface,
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
                Text(
                  'Daftar dengan Google',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Masukkan nama toko Anda dulu, lalu pilih akun Google.',
                  style: TextStyle(
                    fontSize: 13,
                    color: p.mutedText,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: storeCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                  style: TextStyle(fontSize: 14, color: p.primaryText),
                  decoration: _pillDecoration(
                    p,
                    hintText: 'Nama Toko / Usaha',
                    suffixIcon: Icon(
                      Icons.storefront_outlined,
                      size: 20,
                      color: p.mutedText,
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
                      backgroundColor: p.primaryBtnBg,
                      foregroundColor: p.primaryBtnFg,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Lanjut Pilih Akun Google',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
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
            businessCategory: _businessCategory,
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

  InputDecoration _pillDecoration(
    AuthPalette p, {
    required String hintText,
    required Widget suffixIcon,
  }) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide(
        color: p.border.withValues(alpha: p.isDark ? 0.9 : 0.6),
      ),
    );
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 14,
        color: p.mutedText.withValues(alpha: 0.8),
      ),
      filled: true,
      fillColor: p.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      border: baseBorder,
      enabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(
          color: p.isDark ? p.orangeAccent : p.primaryText,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: p.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: p.danger, width: 1.5),
      ),
      suffixIcon: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: suffixIcon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final providerLoading =
        context.select<AuthProvider, bool>((a) => a.loading);
    final isBusy = _busy || providerLoading;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 360;
    final accentSize = isCompact ? 172.0 : 224.0;
    final hPad = isCompact ? 20.0 : 24.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (p.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: p.surface,
          body: Stack(
            children: [
              // Top-Right Organic Accent Shape (adaptif Terang & Gelap Navy)
              Positioned(
                top: -24,
                right: -24,
                child: IgnorePointer(
                  child: CustomPaint(
                    size: Size.square(accentSize),
                    painter: AuthOrganicAccentPainter(color: p.accentShape),
                  ),
                ),
              ),

              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.symmetric(
                        horizontal: hPad,
                        vertical: 20,
                      ),
                      child: Center(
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
                              // Top Header: Back Button (saat OTP) + Brand Lockup + Toggle Mode Gelap Navy
                              FadeSlideIn(
                                delay: Duration.zero,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_awaitingOtp || Navigator.of(context).canPop()) ...[
                                            Material(
                                              color: p.inputBg,
                                              shape: CircleBorder(
                                                side: BorderSide(
                                                  color: p.border.withValues(
                                                    alpha: p.isDark ? 0.9 : 0.6,
                                                  ),
                                                ),
                                              ),
                                              child: InkWell(
                                                customBorder: const CircleBorder(),
                                                onTap: isBusy
                                                    ? null
                                                    : () {
                                                        if (_awaitingOtp) {
                                                          setState(() => _awaitingOtp = false);
                                                        } else {
                                                          Navigator.of(context).pop();
                                                        }
                                                      },
                                                child: SizedBox(
                                                  width: 40,
                                                  height: 40,
                                                  child: Icon(
                                                    Icons.arrow_back_rounded,
                                                    size: 20,
                                                    color: p.primaryText,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                          ],
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: p.brandBoxBg,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'M',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: p.brandBoxText,
                                                  height: 1.0,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Container(
                                                width: 14,
                                                height: 2.2,
                                                decoration: BoxDecoration(
                                                  color: p.orangeAccent,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'MejaKas',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.2,
                                            color: p.primaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const AuthThemeToggleButton(),
                                  ],
                                ),
                              ),

                              // Main Content (Step 1 Form or Step 2 OTP)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 24),
                                child: _awaitingOtp
                                    ? _buildOtpStep(p, isBusy)
                                    : _buildRegisterForm(p, isBusy),
                              ),

                              // Footer Link (berubah sesuai langkah Register vs OTP)
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 300),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        _awaitingOtp
                                            ? 'Salah alamat email? '
                                            : 'Sudah punya akun? ',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: p.mutedText,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: isBusy
                                            ? null
                                            : () {
                                                if (_awaitingOtp) {
                                                  setState(
                                                    () => _awaitingOtp = false,
                                                  );
                                                } else if (Navigator.of(context)
                                                    .canPop()) {
                                                  Navigator.of(context).pop();
                                                }
                                              },
                                        child: Text(
                                          _awaitingOtp
                                              ? 'Ubah Email'
                                              : 'Masuk',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: p.primaryText,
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

  Widget _buildRegisterForm(AuthPalette p, bool isBusy) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Headline + Subtitle
            FadeSlideIn(
              delay: const Duration(milliseconds: 50),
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
                      color: p.primaryText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mulai kelola kasir dan laporan toko dalam satu menit.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: p.mutedText,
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
                style: TextStyle(fontSize: 14, color: p.primaryText),
                decoration: _pillDecoration(
                  p,
                  hintText: 'Nama Toko / Usaha',
                  suffixIcon: Icon(
                    Icons.storefront_outlined,
                    size: 20,
                    color: p.mutedText,
                  ),
                ),
                validator: (val) => (val?.trim().length ?? 0) < 2
                    ? 'Nama toko minimal 2 karakter'
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Business Category Pill Selector (6 Kategori Usaha MejaKas)
            FadeSlideIn(
              delay: const Duration(milliseconds: 105),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: isBusy
                    ? null
                    : () async {
                        FocusScope.of(context).unfocus();
                        final picked = await showBusinessCategoryPicker(
                          context,
                          selectedKey: _businessCategory,
                        );
                        if (picked != null && mounted) {
                          setState(() => _businessCategory = picked.key);
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.inputBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: p.border.withValues(alpha: p.isDark ? 0.9 : 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        BusinessCategories.byKey(_businessCategory).icon,
                        size: 19,
                        color: p.primaryText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          BusinessCategories.byKey(_businessCategory).label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: p.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: p.mutedText,
                      ),
                    ],
                  ),
                ),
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
                style: TextStyle(fontSize: 14, color: p.primaryText),
                decoration: _pillDecoration(
                  p,
                  hintText: 'Nama Lengkap',
                  suffixIcon: Icon(
                    Icons.person_outline_rounded,
                    size: 20,
                    color: p.mutedText,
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
                style: TextStyle(fontSize: 14, color: p.primaryText),
                decoration: _pillDecoration(
                  p,
                  hintText: 'Email',
                  suffixIcon: Icon(
                    Icons.mail_outline_rounded,
                    size: 20,
                    color: p.mutedText,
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
                style: TextStyle(fontSize: 14, color: p.primaryText),
                decoration: _pillDecoration(
                  p,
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
                      color: p.mutedText,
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
                    backgroundColor: p.primaryBtnBg,
                    foregroundColor: p.primaryBtnFg,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: isBusy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: p.primaryBtnFg,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Daftar Sekarang',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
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
                      color: p.border.withValues(alpha: 0.7),
                    ),
                  ),
                  Flexible(
                    flex: 0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'Atau Daftar Dengan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: p.mutedText,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      height: 1,
                      color: p.border.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Google Register Pill Button
            FadeSlideIn(
              delay: const Duration(milliseconds: 270),
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: isBusy ? null : _registerWithGoogle,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.googleBtnBg,
                    foregroundColor: p.primaryText,
                    side: BorderSide(color: p.googleBtnBorder),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _GoogleBrandGlyph(size: 18),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Daftar dengan Google',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.primaryText,
                          ),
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

  void _handleOtpBoxChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // Mendukung tempel (paste) langsung 6 digit OTP sekaligus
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

  Widget _buildOtpStep(AuthPalette p, bool isBusy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Headline & Target Email (sesuai template MejaKas — Verifikasi OTP)
        Text(
          'Verifikasi\nKode OTP',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.18,
            letterSpacing: -0.5,
            color: p.primaryText,
          ),
        ),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: p.mutedText,
            ),
            children: [
              const TextSpan(
                text: 'Masukkan 6 digit kode verifikasi yang telah kami kirim ke ',
              ),
              TextSpan(
                text: _maskEmail(_pendingEmail),
                style: TextStyle(
                  color: p.primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
        const SizedBox(height: 28),

        // 6 Kotak Input OTP Terpisah (adaptif di 320px hingga tablet)
        LayoutBuilder(
          builder: (ctx, boxConstraints) {
            final gap = boxConstraints.maxWidth < 310 ? 5.0 : 8.0;
            final digitSize = boxConstraints.maxWidth < 310 ? 19.0 : 22.0;
            return Row(
              children: List.generate(6, (idx) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: idx == 5 ? 0 : gap),
                    child: SizedBox(
                      height: 54,
                      child: TextField(
                        controller: _otpCtrls[idx],
                        focusNode: _otpFocusNodes[idx],
                        enabled: !isBusy,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        textInputAction: idx == 5
                            ? TextInputAction.done
                            : TextInputAction.next,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: TextStyle(
                          fontSize: digitSize,
                          fontWeight: FontWeight.w600,
                          color: p.primaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '•',
                          hintStyle: TextStyle(
                            fontSize: digitSize,
                            color: p.mutedText.withValues(alpha: 0.55),
                          ),
                          filled: true,
                          fillColor: p.inputBg,
                          contentPadding: EdgeInsets.zero,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: p.border
                                  .withValues(alpha: p.isDark ? 0.9 : 0.6),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: p.border
                                  .withValues(alpha: p.isDark ? 0.9 : 0.6),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: p.isDark ? p.orangeAccent : p.primaryText,
                              width: 1.5,
                            ),
                          ),
                        ),
                        onChanged: (v) => _handleOtpBoxChanged(idx, v),
                        onSubmitted: (_) {
                          if (idx == 5) _submitOtp();
                        },
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
        const SizedBox(height: 18),

        // Countdown & Resend Row (anti-overflow di font besar)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Belum menerima kode?',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: p.mutedText,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: (_resendCooldown > 0 || isBusy) ? null : _resendOtp,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _resendCooldown > 0
                    ? 'Kirim Ulang (${_formatCountdown(_resendCooldown)})'
                    : 'Kirim Ulang Sekarang',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.primaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // Primary Verify Pill CTA
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: isBusy ? null : _submitOtp,
            style: FilledButton.styleFrom(
              backgroundColor: p.primaryBtnBg,
              foregroundColor: p.primaryBtnFg,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: isBusy
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: p.primaryBtnFg,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Verifikasi Kode',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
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
