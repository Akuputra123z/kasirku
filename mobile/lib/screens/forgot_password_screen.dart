import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/auth_theme_tokens.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;

enum _ResetStep { email, otp, newPassword }

/// Halaman Lupa & Atur Ulang Password MejaKas (Mode Terang & Mode Gelap Navy + Organic Accent):
/// 1. Input Email (kirim OTP 6 digit)
/// 2. Verifikasi Kode OTP (6 kotak terpisah + countdown kirim ulang)
/// 3. Atur Ulang Password (2 input pill + live checklist kekuatan password)
class ForgotPasswordScreen extends StatefulWidget {
  final String? initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailCtrl;
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
      List.generate(6, (_) => FocusNode());
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  _ResetStep _step = _ResetStep.email;
  bool _busy = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpFocusNodes) {
      n.dispose();
    }
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  bool get _hasMinLen => _passwordCtrl.text.length >= 8;

  bool get _hasLetterAndNumber =>
      RegExp(r'[a-zA-Z]').hasMatch(_passwordCtrl.text) &&
      RegExp(r'[0-9]').hasMatch(_passwordCtrl.text);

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

  void _startCooldown([int seconds = 45]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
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
      showFormValidationAlert(context, message, 'Periksa Kembali');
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
          backgroundColor:
              isSuccess ? const Color(0xFF14532D) : p.primaryBtnBg,
        ),
      );
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    if (_busy) return;
    if (_step == _ResetStep.email &&
        !(_emailFormKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(
        context,
        'Masukkan alamat email yang valid untuk menerima kode OTP.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final res = await auth.api.post(
        '/auth/forgot-password',
        data: {'email': _emailCtrl.text.trim()},
      );
      if (!mounted) return;
      for (final c in _otpCtrls) {
        c.clear();
      }
      setState(() {
        _step = _ResetStep.otp;
        _busy = false;
      });
      _startCooldown(45);
      _showNotice(
        res['message'] as String? ??
            'Kode OTP 6 digit telah dikirim ke email Anda.',
        isSuccess: true,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocusNodes.first.requestFocus();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showNotice(e.toString(), isError: true);
    }
  }

  void _proceedToNewPassword() {
    FocusScope.of(context).unfocus();
    if (_otpCode.length != 6) {
      _showNotice('Lengkapi 6 digit kode OTP terlebih dahulu.', isError: true);
      return;
    }
    setState(() => _step = _ResetStep.newPassword);
  }

  Future<void> _submitReset() async {
    FocusScope.of(context).unfocus();
    if (_busy) return;
    if (!(_resetFormKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(
        context,
        'Lengkapi password baru dan konfirmasi dengan benar.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = context.read<AuthProvider>();
      final email = _emailCtrl.text.trim();
      final res = await auth.api.post(
        '/auth/reset-password',
        data: {
          'email': email,
          'code': _otpCode,
          'password': _passwordCtrl.text,
          'password_confirmation': _confirmCtrl.text,
        },
      );
      if (!mounted) return;
      Navigator.of(context).pop<Map<String, String>>({
        'email': email,
        'message': res['message'] as String? ??
            'Password berhasil diperbarui. Silakan masuk dengan password baru.',
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final msg = e.toString();
      // Jika kode OTP salah/kedaluwarsa, arahkan kembali ke langkah OTP agar mudah diperbaiki
      if (msg.toLowerCase().contains('otp') ||
          msg.toLowerCase().contains('kode')) {
        setState(() => _step = _ResetStep.otp);
      }
      _showNotice(msg, isError: true);
    }
  }

  void _handleBack() {
    if (_busy) return;
    if (_step == _ResetStep.newPassword) {
      setState(() => _step = _ResetStep.otp);
    } else if (_step == _ResetStep.otp) {
      setState(() => _step = _ResetStep.email);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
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
                              // Top Header: Circular Back Button + MejaKas Brand Lockup + Toggle Mode Gelap Navy
                              FadeSlideIn(
                                delay: Duration.zero,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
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
                                            onTap: _handleBack,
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

                              // Main Step Content
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 28),
                                child: switch (_step) {
                                  _ResetStep.email => _buildEmailStep(p),
                                  _ResetStep.otp => _buildOtpStep(p),
                                  _ResetStep.newPassword =>
                                    _buildNewPasswordStep(p),
                                },
                              ),

                              // Footer Link
                              FadeSlideIn(
                                delay: const Duration(milliseconds: 240),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Ingat password Anda? ',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: p.mutedText,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: _busy
                                            ? null
                                            : () {
                                                if (Navigator.of(context)
                                                    .canPop()) {
                                                  Navigator.of(context).pop();
                                                }
                                              },
                                        child: Text(
                                          'Masuk',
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

  Widget _buildEmailStep(AuthPalette p) {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Lupa\nPassword?',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              height: 1.18,
              letterSpacing: -0.5,
              color: p.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Masukkan email akun toko Anda, kami akan mengirimkan 6 digit kode OTP untuk mengatur ulang password.',
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: p.mutedText,
            ),
          ),
          const SizedBox(height: 28),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
            onFieldSubmitted: (_) => _sendOtp(),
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
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _busy ? null : _sendOtp,
              style: FilledButton.styleFrom(
                backgroundColor: p.primaryBtnBg,
                foregroundColor: p.primaryBtnFg,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: _busy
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
                            'Kirim Kode OTP',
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
      ),
    );
  }

  Widget _buildOtpStep(AuthPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                text:
                    'Masukkan 6 digit kode verifikasi yang telah kami kirim ke ',
              ),
              TextSpan(
                text: _maskEmail(_emailCtrl.text.trim()),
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
                        enabled: !_busy,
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
                          if (idx == 5) _proceedToNewPassword();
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
              onPressed: (_cooldownSeconds > 0 || _busy) ? null : _sendOtp,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _cooldownSeconds > 0
                    ? 'Kirim Ulang (${_formatCountdown(_cooldownSeconds)})'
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
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: _busy ? null : _proceedToNewPassword,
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

  Widget _buildNewPasswordStep(AuthPalette p) {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Headline & Copy (sesuai template MejaKas — Reset Password)
          Text(
            'Atur Ulang\nPassword',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              height: 1.18,
              letterSpacing: -0.5,
              color: p.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Buat password baru yang kuat untuk menjaga keamanan akun toko MejaKas Anda.',
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: p.mutedText,
            ),
          ),
          const SizedBox(height: 28),

          // New Password Pill Input
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePass,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            enabled: !_busy,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 14, color: p.primaryText),
            decoration: _pillDecoration(
              p,
              hintText: 'Password Baru',
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscurePass = !_obscurePass),
                tooltip: _obscurePass
                    ? 'Tampilkan password baru'
                    : 'Sembunyikan password baru',
                icon: Icon(
                  _obscurePass
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: p.mutedText,
                ),
              ),
            ),
            validator: (val) => (val?.length ?? 0) < 8
                ? 'Password baru minimal 8 karakter'
                : null,
          ),
          const SizedBox(height: 12),

          // Confirm Password Pill Input
          TextFormField(
            controller: _confirmCtrl,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            enabled: !_busy,
            onFieldSubmitted: (_) => _submitReset(),
            style: TextStyle(fontSize: 14, color: p.primaryText),
            decoration: _pillDecoration(
              p,
              hintText: 'Konfirmasi Password Baru',
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                tooltip: _obscureConfirm
                    ? 'Tampilkan konfirmasi password'
                    : 'Sembunyikan konfirmasi password',
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: p.mutedText,
                ),
              ),
            ),
            validator: (val) {
              if (val == null || val.isEmpty) {
                return 'Konfirmasi password tidak boleh kosong';
              }
              if (val != _passwordCtrl.text) {
                return 'Konfirmasi password tidak cocok';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Password Rules Checklist Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.inputBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: p.border.withValues(alpha: p.isDark ? 0.9 : 0.5),
              ),
            ),
            child: Column(
              children: [
                _PasswordRuleRow(
                  label: 'Minimal 8 karakter',
                  satisfied: _hasMinLen,
                ),
                const SizedBox(height: 6),
                _PasswordRuleRow(
                  label: 'Kombinasi huruf dan angka',
                  satisfied: _hasLetterAndNumber,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Primary Save Pill CTA
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _busy ? null : _submitReset,
              style: FilledButton.styleFrom(
                backgroundColor: p.primaryBtnBg,
                foregroundColor: p.primaryBtnFg,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: _busy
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
                            'Simpan Password',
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
      ),
    );
  }
}

class _PasswordRuleRow extends StatelessWidget {
  const _PasswordRuleRow({
    required this.label,
    required this.satisfied,
  });

  final String label;
  final bool satisfied;

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    return Row(
      children: [
        Icon(
          Icons.check_circle_outline_rounded,
          size: 18,
          color: satisfied ? p.successText : p.mutedText,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: satisfied ? FontWeight.w600 : FontWeight.w500,
              color: satisfied ? p.successText : p.mutedText,
            ),
          ),
        ),
      ],
    );
  }
}
