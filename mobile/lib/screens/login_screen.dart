import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Palet warna khusus halaman login MejaKas (selaras dengan onboarding & brand).
abstract final class _LoginPalette {
  static const Color navy = Color(0xFF111D4A);
  static const Color amber = Color(0xFFF5B727);
  static const Color creamBg = Color(0xFFFFFEF8);
  static const Color blobLight = Color(0xFFFDE68A);
  static const Color blobMid = Color(0xFFFCD34D);
  static const Color border = Color(0xFFE5E7EB);
  static const Color textMuted = Color(0xFF64748B);
  static const Color hint = Color(0xFF94A3B8);
  static const Color danger = Color(0xFFDC2626);
  static const Color success = Color(0xFF059669);
}

/// Halaman Login modern MejaKas dengan ilustrasi hero maskot,
/// dekorasi blob hangat, dan kartu form terintegrasi dengan AuthProvider.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onSubmit,
    this.onForgotPassword,
    this.onRegister,
    this.onGoogle,
    this.onApple,
  });

  /// Lempar exception bila gagal; pesan ditampilkan lewat SnackBar.
  final Future<void> Function(String email, String password, bool remember)?
      onSubmit;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onRegister;
  final VoidCallback? onGoogle;
  final VoidCallback? onApple;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _heroAsset = 'assets/images/login_hero.jpg';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _serverController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _busy = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _serverController.text = auth.api.baseUrl;
    if (auth.rememberedEmail != null && auth.rememberedEmail!.isNotEmpty) {
      _emailController.text = auth.rememberedEmail!;
      _rememberMe = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage(_heroAsset), context);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  void _showNotice(String message, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    if (isError) {
      showFormValidationAlert(context, message, 'Gagal Masuk');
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
              ? _LoginPalette.danger
              : isSuccess
                  ? _LoginPalette.success
                  : _LoginPalette.navy,
        ),
      );
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      showFormValidationAlert(
        context,
        'Lengkapi email dan kata sandi dengan benar terlebih dahulu.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.onSubmit != null) {
        await widget.onSubmit!(
          _emailController.text.trim(),
          _passwordController.text,
          _rememberMe,
        );
      } else {
        await context.read<AuthProvider>().login(
              serverUrl: _serverController.text,
              email: _emailController.text.trim(),
              password: _passwordController.text,
              rememberMe: _rememberMe,
            );
      }
      TextInput.finishAutofillContext();
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (widget.onGoogle != null) {
      widget.onGoogle!();
      return;
    }
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthProvider>().loginWithGoogle(
            serverUrl: _serverController.text,
            rememberMe: _rememberMe,
          );
    } catch (e) {
      _showNotice(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openRegister() {
    if (widget.onRegister != null) {
      widget.onRegister!();
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(initialServerUrl: _serverController.text),
      ),
    );
  }

  Future<void> _openForgotPassword() async {
    if (widget.onForgotPassword != null) {
      widget.onForgotPassword!();
      return;
    }
    final result = await Navigator.of(context).push<Map<String, String>>(
      MaterialPageRoute<Map<String, String>>(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );
    if (!mounted || result == null) return;
    final resetEmail = result['email'];
    final message = result['message'];
    if (resetEmail != null && resetEmail.isNotEmpty) {
      _emailController.text = resetEmail;
    }
    _passwordController.clear();
    if (message != null && message.isNotEmpty) {
      _showNotice(message, isSuccess: true);
    }
  }

  void _openServerConfigSheet() {
    final tempCtrl = TextEditingController(text: _serverController.text);

    showModalBottomSheet<void>(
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
            0,
            24,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pengaturan Server Backend',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _LoginPalette.navy,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Produksi: https://mejakas.com\nLokal: http://<IP-Laptop>:8000',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: _LoginPalette.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: tempCtrl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: 'URL Server',
                  hintText: 'https://mejakas.com',
                  prefixIcon: const Icon(Icons.dns_outlined, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final value = tempCtrl.text.trim();
                  if (!value.startsWith('http://') &&
                      !value.startsWith('https://')) {
                    _showNotice(
                      'URL server harus diawali http:// atau https://',
                      isError: true,
                    );
                    return;
                  }
                  setState(() => _serverController.text = value);
                  context.read<AuthProvider>().api.setBaseUrl(value);
                  Navigator.pop(ctx);
                  _showNotice('URL server disimpan: $value', isSuccess: true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: _LoginPalette.navy,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Simpan URL Server'),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(tempCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final providerLoading = context.select<AuthProvider, bool>((a) => a.loading);
    final isBusy = _busy || providerLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: _LoginPalette.creamBg,
          body: Stack(
            children: [
              // 1. Komponen: BackgroundDecoration
              const _BackgroundDecoration(),

              // 2. Konten Utama
              SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // BrandHeader (tekan lama untuk pengaturan URL server)
                      FadeSlideIn(
                        delay: Duration.zero,
                        child: GestureDetector(
                          onLongPress: _openServerConfigSheet,
                          child: const _BrandHeader(),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // HeroIllustration
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 70),
                        child: Center(
                          child: Container(
                            width: 172,
                            height: 172,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: _LoginPalette.blobLight.withValues(alpha: 0.7),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _LoginPalette.navy.withValues(alpha: 0.06),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(26.5),
                              child: Image.asset(
                                _heroAsset,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                filterQuality: FilterQuality.medium,
                                semanticLabel: 'Ilustrasi kasir MejaKas',
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // WelcomeHeader
                      const FadeSlideIn(
                        delay: Duration(milliseconds: 120),
                        child: _WelcomeHeader(),
                      ),
                      const SizedBox(height: 22),

                      // Card Form Login
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 170),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: Colors.grey.shade100),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.045),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: AutofillGroup(
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Input Email
                                  _InputField(
                                    label: 'Email',
                                    icon: Icons.mail_outline_rounded,
                                    hintText: 'Masukkan email Anda',
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    enabled: !isBusy,
                                    validator: (val) {
                                      final v = val?.trim() ?? '';
                                      if (v.isEmpty) {
                                        return 'Email tidak boleh kosong';
                                      }
                                      if (!v.contains('@') ||
                                          !v.contains('.')) {
                                        return 'Format email tidak valid';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 18),

                                  // Input Kata Sandi
                                  _InputField(
                                    label: 'Kata Sandi',
                                    icon: Icons.lock_outline_rounded,
                                    hintText: 'Masukkan kata sandi',
                                    controller: _passwordController,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
                                    enabled: !isBusy,
                                    onFieldSubmitted: (_) => _handleLogin(),
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: _LoginPalette.navy
                                            .withValues(alpha: 0.75),
                                        size: 22,
                                      ),
                                    ),
                                    validator: (val) =>
                                        val == null || val.isEmpty
                                            ? 'Kata sandi tidak boleh kosong'
                                            : null,
                                  ),
                                  const SizedBox(height: 14),

                                  // FormActionsRow (Ingat saya & Lupa kata sandi?)
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      InkWell(
                                        onTap: isBusy
                                            ? null
                                            : () {
                                                setState(() {
                                                  _rememberMe = !_rememberMe;
                                                });
                                              },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: Checkbox(
                                                value: _rememberMe,
                                                onChanged: isBusy
                                                    ? null
                                                    : (val) {
                                                        setState(() {
                                                          _rememberMe =
                                                              val ?? false;
                                                        });
                                                      },
                                                activeColor: _LoginPalette.navy,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                                side: const BorderSide(
                                                  color: _LoginPalette.border,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'Ingat saya',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: _LoginPalette.navy,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: isBusy
                                            ? null
                                            : _openForgotPassword,
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text(
                                          'Lupa kata sandi?',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: _LoginPalette.navy,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 24),

                                  // PrimaryButton (Masuk)
                                  _PrimaryButton(
                                    label: 'Masuk',
                                    loading: isBusy,
                                    onPressed: isBusy ? null : _handleLogin,
                                  ),
                                  const SizedBox(height: 24),

                                  // SocialLoginDivider
                                  const _SocialLoginDivider(),
                                  const SizedBox(height: 20),

                                  // SocialAuthButton (Full-Width khusus Google)
                                  _GoogleSignInButton(
                                    onPressed: isBusy
                                        ? null
                                        : _handleGoogleSignIn,
                                  ),
                                  const SizedBox(height: 24),

                                  // AuthFooterLink
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        'Belum punya akun? ',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: _LoginPalette.textMuted,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: isBusy ? null : _openRegister,
                                        child: const Text(
                                          'Daftar',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: _LoginPalette.navy,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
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
                color: _LoginPalette.blobLight.withValues(alpha: 0.45),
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
                color: _LoginPalette.blobMid.withValues(alpha: 0.30),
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
                color: _LoginPalette.blobLight.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _LoginPalette.navy,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'M',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 18,
                height: 2.5,
                decoration: BoxDecoration(
                  color: _LoginPalette.amber,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'mejakas',
          style: TextStyle(
            color: _LoginPalette.navy,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'Selamat Datang',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _LoginPalette.navy,
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Masuk untuk mulai melayani pelanggan',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _LoginPalette.textMuted,
            fontSize: 15,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 14),
        // PageIndicator accent
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 28,
              height: 6,
              decoration: BoxDecoration(
                color: _LoginPalette.amber,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.icon,
    required this.hintText,
    required this.controller,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.enabled = true,
    this.onFieldSubmitted,
    this.validator,
  });

  final String label;
  final IconData icon;
  final String hintText;
  final TextEditingController controller;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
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
            Icon(icon, size: 18, color: _LoginPalette.navy),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: _LoginPalette.navy,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          enabled: enabled,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          style: const TextStyle(color: _LoginPalette.navy, fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: _LoginPalette.hint, fontSize: 14),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _LoginPalette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: _LoginPalette.navy,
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

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _LoginPalette.navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _LoginPalette.navy.withValues(alpha: 0.65),
          disabledForegroundColor: Colors.white,
          elevation: 4,
          shadowColor: _LoginPalette.navy.withValues(alpha: 0.35),
          shape: const StadiumBorder(),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
      ),
    );
  }
}

class _SocialLoginDivider extends StatelessWidget {
  const _SocialLoginDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1)),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Atau masuk dengan',
            style: TextStyle(
              color: _LoginPalette.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: Colors.grey.shade200, thickness: 1)),
      ],
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({required this.onPressed});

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
          foregroundColor: _LoginPalette.navy,
          side: const BorderSide(color: _LoginPalette.border, width: 1.2),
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
            Text(
              'Lanjutkan dengan Google',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _LoginPalette.navy,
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

    // Merah (atas)
    canvas.drawArc(rect, -2.55, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    // Kuning (kiri)
    canvas.drawArc(rect, 2.35, 1.40, false, arcPaint(const Color(0xFFFBBC05)));
    // Hijau (bawah)
    canvas.drawArc(rect, 0.65, 1.75, false, arcPaint(const Color(0xFF34A853)));
    // Biru (kanan)
    canvas.drawArc(rect, -0.15, 0.88, false, arcPaint(const Color(0xFF4285F4)));

    // Batang horizontal biru huruf G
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
