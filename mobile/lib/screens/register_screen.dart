import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;

/// Palet warna halaman registrasi MejaKas (selaras 100% dengan LoginScreen).
abstract final class _RegPalette {
  static const Color navy = Color(0xFF111D4A);
  static const Color amber = Color(0xFFF5B727);
  static const Color creamBg = Color(0xFFFFFEF8);
  static const Color blobLight = Color(0xFFFDE68A);
  static const Color blobMid = Color(0xFFFCD34D);
  static const Color border = Color(0xFFE5E7EB);
  static const Color textMuted = Color(0xFF64748B);
  static const Color hint = Color(0xFF94A3B8);
  static const Color softBg = Color(0xFFF8FAFC);
  static const Color danger = Color(0xFFDC2626);
  static const Color success = Color(0xFF059669);
}

/// Halaman Registrasi Toko Baru MejaKas yang responsif di semua ukuran HP,
/// selaras dengan LoginScreen, dan mendukung Daftar Cepat Google + OTP 6-digit.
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
  final _confirmPassword = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();

  bool _hidePass = true;
  bool _hideConfirm = true;
  bool _busy = false;

  // Step 2: Verifikasi OTP Email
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
    _confirmPassword.dispose();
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

  void _showNotice(String message, {bool isError = false, bool isSuccess = false}) {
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError
              ? _RegPalette.danger
              : isSuccess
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
        'Periksa kembali nama toko, email, dan kata sandi yang wajib diisi.',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final requiresOtp = await auth.register(
        serverUrl: _resolvedServerUrl(),
        storeName: _storeName.text,
        ownerName: _ownerName.text,
        email: _email.text,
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
      _showNotice('Kode OTP baru telah dikirim ke $_pendingEmail', isSuccess: true);
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Bottom sheet modern (keyboard-safe di semua ukuran HP) untuk input nama
  /// toko sebelum memilih akun Google.
  Future<void> _registerWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final storeCtrl = TextEditingController(text: _storeName.text.trim());
    final storeName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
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
                'Daftar Cepat dengan Google',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _RegPalette.navy,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tulis nama toko Anda dulu, lalu pilih akun Google tanpa perlu verifikasi OTP.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: _RegPalette.textMuted,
                ),
              ),
              const SizedBox(height: 18),
              _RegInputField(
                label: 'Nama Toko',
                icon: Icons.storefront_outlined,
                hintText: 'Contoh: Kopi Nusantara',
                controller: storeCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(storeCtrl.text.trim()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _RegPalette.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Lanjut Pilih Akun Google',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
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

  void _handleBack() {
    if (_busy) return;
    if (_awaitingOtp) {
      setState(() => _awaitingOtp = false);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: _RegPalette.creamBg,
          body: Stack(
            children: [
              const _BackgroundDecoration(),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 360;
                    final hPad = compact ? 16.0 : 24.0;
                    final cardPad = compact ? 18.0 : 24.0;

                    return Column(
                      children: [
                        // Top bar: Back button + brand + step indicator
                        Padding(
                          padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 6),
                          child: Row(
                            children: [
                              _CircleBackButton(
                                onTap: _busy ? null : _handleBack,
                              ),
                              const SizedBox(width: 12),
                              const _CompactBrandMark(),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: _RegPalette.border),
                                ),
                                child: Text(
                                  _awaitingOtp ? 'Langkah 2/2' : 'Langkah 1/2',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _RegPalette.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Scrollable content
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 28),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 440),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Header title
                                    FadeSlideIn(
                                      delay: Duration.zero,
                                      child: Column(
                                        children: [
                                          Text(
                                            _awaitingOtp
                                                ? 'Verifikasi Email'
                                                : 'Buat Akun Toko',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: _RegPalette.navy,
                                              fontSize: compact ? 23 : 26,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _awaitingOtp
                                                ? 'Masukkan 6 digit kode yang dikirim ke email Anda'
                                                : 'Kelola kasir, stok, dan PPOB langsung dari satu aplikasi',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: _RegPalette.textMuted,
                                              fontSize: 13.5,
                                              height: 1.45,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          // Step accent indicator
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 240,
                                                ),
                                                width: _awaitingOtp ? 8 : 28,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  color: _awaitingOtp
                                                      ? _RegPalette.success
                                                      : _RegPalette.amber,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 240,
                                                ),
                                                width: _awaitingOtp ? 28 : 8,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  color: _awaitingOtp
                                                      ? _RegPalette.amber
                                                      : Colors.grey.shade300,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // Main Form / OTP Card
                                    FadeSlideIn(
                                      delay: const Duration(milliseconds: 90),
                                      child: Container(
                                        padding: EdgeInsets.all(cardPad),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(28),
                                          border: Border.all(
                                            color: Colors.grey.shade100,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.045),
                                              blurRadius: 24,
                                              offset: const Offset(0, 8),
                                            ),
                                          ],
                                        ),
                                        child: AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 260,
                                          ),
                                          child: _awaitingOtp
                                              ? _buildOtpView(
                                                  key: const ValueKey('otp'),
                                                )
                                              : _buildFormView(
                                                  key: const ValueKey('form'),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildFormView({Key? key}) {
    return AutofillGroup(
      key: key,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Quick Google Register (Full-Width Capsule)
            _GoogleRegisterButton(
              onPressed: _busy ? null : _registerWithGoogle,
            ),
            const SizedBox(height: 18),

            // Divider
            Row(
              children: [
                Expanded(
                  child: Divider(color: Colors.grey.shade200, thickness: 1),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Atau daftar dengan email',
                    style: TextStyle(
                      color: _RegPalette.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(color: Colors.grey.shade200, thickness: 1),
                ),
              ],
            ),
            const SizedBox(height: 18),

            _RegInputField(
              label: 'Nama Toko',
              icon: Icons.storefront_outlined,
              hintText: 'Contoh: Kopi Nusantara',
              controller: _storeName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              enabled: !_busy,
              validator: (v) {
                if (v == null || v.trim().length < 2) {
                  return 'Nama toko minimal 2 karakter';
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            _RegInputField(
              label: 'Nama Pemilik',
              optionalTag: 'Opsional',
              icon: Icons.person_outline_rounded,
              hintText: 'Contoh: Budi Santoso',
              controller: _ownerName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              enabled: !_busy,
            ),
            const SizedBox(height: 15),

            _RegInputField(
              label: 'Email',
              icon: Icons.mail_outline_rounded,
              hintText: 'nama@toko.com',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              enabled: !_busy,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty || !t.contains('@') || !t.contains('.')) {
                  return 'Masukkan alamat email yang valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            _RegInputField(
              label: 'Kata Sandi',
              icon: Icons.lock_outline_rounded,
              hintText: 'Minimal 8 karakter',
              controller: _password,
              obscureText: _hidePass,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              enabled: !_busy,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hidePass = !_hidePass),
                icon: Icon(
                  _hidePass
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                  color: _RegPalette.navy.withValues(alpha: 0.72),
                ),
              ),
              validator: (v) {
                if (v == null || v.length < 8) {
                  return 'Kata sandi minimal 8 karakter';
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            _RegInputField(
              label: 'Konfirmasi Kata Sandi',
              icon: Icons.verified_user_outlined,
              hintText: 'Ulangi kata sandi',
              controller: _confirmPassword,
              obscureText: _hideConfirm,
              textInputAction: TextInputAction.done,
              enabled: !_busy,
              onFieldSubmitted: (_) => _submitManual(),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
                icon: Icon(
                  _hideConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 21,
                  color: _RegPalette.navy.withValues(alpha: 0.72),
                ),
              ),
              validator: (v) {
                if (v != _password.text) {
                  return 'Konfirmasi kata sandi tidak cocok';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Primary submit button (Stadium)
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _busy ? null : _submitManual,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _RegPalette.navy,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      _RegPalette.navy.withValues(alpha: 0.65),
                  disabledForegroundColor: Colors.white,
                  elevation: 4,
                  shadowColor: _RegPalette.navy.withValues(alpha: 0.35),
                  shape: const StadiumBorder(),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Daftar Sekarang',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 19),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),

            // Footer link back to login
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Sudah punya akun? ',
                  style: TextStyle(
                    fontSize: 13,
                    color: _RegPalette.textMuted,
                  ),
                ),
                GestureDetector(
                  onTap: _busy ? null : _handleBack,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Masuk',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _RegPalette.navy,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpView({Key? key}) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF5D88E)),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 30,
              color: _RegPalette.navy,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _RegPalette.softBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _RegPalette.border),
          ),
          child: Text(
            _pendingEmail,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _RegPalette.navy,
            ),
          ),
        ),
        const SizedBox(height: 22),

        // 6-box visual OTP input (100% responsive + paste/autofill friendly)
        _ResponsiveOtpBoxes(
          controller: _otpCtrl,
          focusNode: _otpFocus,
          enabled: !_busy,
          onCompleted: (_) => _submitOtp(),
        ),
        const SizedBox(height: 24),

        SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: _busy ? null : _submitOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: _RegPalette.navy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: _RegPalette.navy.withValues(alpha: 0.65),
              disabledForegroundColor: Colors.white,
              elevation: 4,
              shadowColor: _RegPalette.navy.withValues(alpha: 0.35),
              shape: const StadiumBorder(),
            ),
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Verifikasi & Masuk Kasir',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 14),

        Center(
          child: TextButton(
            onPressed: (_resendCooldown > 0 || _busy) ? null : _resendOtp,
            child: Text(
              _resendCooldown > 0
                  ? 'Kirim ulang kode dalam ${_resendCooldown}d'
                  : 'Kirim Ulang Kode OTP',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _resendCooldown > 0
                    ? _RegPalette.hint
                    : _RegPalette.navy,
              ),
            ),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: _busy ? null : () => setState(() => _awaitingOtp = false),
            style: TextButton.styleFrom(
              foregroundColor: _RegPalette.textMuted,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text(
              'Ganti alamat email',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ],
    );
  }
}

// =======================
// KOMPONEN MODULAR
// =======================

class _BackgroundDecoration extends StatelessWidget {
  const _BackgroundDecoration();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -70,
            right: -60,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                color: _RegPalette.blobLight.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: -30,
            right: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: _RegPalette.blobMid.withValues(alpha: 0.30),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                color: _RegPalette.blobLight.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleBackButton extends StatelessWidget {
  const _CircleBackButton({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _RegPalette.border),
          ),
          child: const Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: _RegPalette.navy,
          ),
        ),
      ),
    );
  }
}

class _CompactBrandMark extends StatelessWidget {
  const _CompactBrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: _RegPalette.navy,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'M',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 1.5),
              Container(
                width: 13,
                height: 2,
                decoration: BoxDecoration(
                  color: _RegPalette.amber,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'mejakas',
          style: TextStyle(
            color: _RegPalette.navy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

class _RegInputField extends StatelessWidget {
  const _RegInputField({
    required this.label,
    required this.icon,
    required this.hintText,
    required this.controller,
    this.optionalTag,
    this.obscureText = false,
    this.autofocus = false,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.enabled = true,
    this.onFieldSubmitted,
    this.validator,
  });

  final String label;
  final String? optionalTag;
  final IconData icon;
  final String hintText;
  final TextEditingController controller;
  final bool obscureText;
  final bool autofocus;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final ValueChanged<String>? onFieldSubmitted;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: _RegPalette.navy),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _RegPalette.navy,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (optionalTag != null)
              Text(
                optionalTag!,
                style: const TextStyle(
                  color: _RegPalette.hint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          autofocus: autofocus,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: textCapitalization,
          autofillHints: autofillHints,
          enabled: enabled,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          style: const TextStyle(color: _RegPalette.navy, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: _RegPalette.hint, fontSize: 14),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 13.5,
            ),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _RegPalette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: _RegPalette.navy,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _GoogleRegisterButton extends StatelessWidget {
  const _GoogleRegisterButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: _RegPalette.navy,
          side: const BorderSide(color: _RegPalette.border, width: 1.2),
          shape: const StadiumBorder(),
          elevation: 0,
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Daftar Cepat dengan Google',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _RegPalette.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.42;
    final stroke = s * 0.19;
    final rect = Rect.fromCircle(center: c, radius: r);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -2.55, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    canvas.drawArc(rect, 2.35, 1.40, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 0.65, 1.75, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, -0.15, 0.88, false, arcPaint(const Color(0xFF4285F4)));

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(c.dx, c.dy - stroke / 2, r + stroke / 2, stroke),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 6-kotak OTP visual yang responsif di semua ukuran layar (termasuk 320px),
/// memakai 1 TextField tersembunyi agar paste & autofill OTP bekerja mulus.
class _ResponsiveOtpBoxes extends StatelessWidget {
  const _ResponsiveOtpBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onCompleted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final ValueChanged<String> onCompleted;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const count = 6;
        const gap = 8.0;
        final boxW = ((constraints.maxWidth - gap * (count - 1)) / count)
            .clamp(38.0, 52.0);
        final boxH = (boxW * 1.15).clamp(46.0, 58.0);

        return GestureDetector(
          onTap: enabled ? () => focusNode.requestFocus() : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Hidden real TextField for full keyboard/autofill/paste support
              SizedBox(
                width: 1,
                height: 1,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  maxLength: count,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                  ),
                  onChanged: (v) {
                    if (v.length == count) onCompleted(v);
                  },
                ),
              ),
              // Visual boxes
              ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, _) {
                  final text = controller.text;
                  final activeIndex = text.length.clamp(0, count - 1);

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(count, (i) {
                      final hasChar = i < text.length;
                      final isFocused = focusNode.hasFocus && i == activeIndex;
                      return Container(
                        width: boxW,
                        height: boxH,
                        margin: EdgeInsets.only(right: i < count - 1 ? gap : 0),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: hasChar ? Colors.white : _RegPalette.softBg,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isFocused
                                ? _RegPalette.navy
                                : hasChar
                                    ? _RegPalette.navy.withValues(alpha: 0.45)
                                    : _RegPalette.border,
                            width: isFocused ? 1.8 : 1.2,
                          ),
                        ),
                        child: Text(
                          hasChar ? text[i] : '',
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: _RegPalette.navy,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
