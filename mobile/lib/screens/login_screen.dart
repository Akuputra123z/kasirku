import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Palet warna resmi template MejaKas — Login (Putih).
abstract final class _LoginPalette {
  static const Color navy = Color(0xFF131A38);
  static const Color orangeAccent = Color(0xFFFE932C);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inputBg = Color(0xFFF2F4EE);
  static const Color outlineVariant = Color(0xFFC0C9BE);
  static const Color onSurfaceVariant = Color(0xFF404941);
  static const Color danger = Color(0xFFBA1A1A);
  static const Color success = Color(0xFF14532D);
}

/// Halaman Login mobile MejaKas (Clean White + Organic Navy Accent + Pill Form),
/// terintegrasi penuh dengan AuthProvider, Google Sign-In, Lupa Password,
/// Daftar Toko, dan pengaturan Server URL (long-press logo MejaKas).
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onSubmit,
    this.onForgotPassword,
    this.onRegister,
    this.onGoogle,
    this.onApple,
  });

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
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _serverController = TextEditingController();

  bool _obscurePassword = true;
  final bool _rememberMe = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _serverController.text = auth.api.baseUrl;
    if (auth.rememberedEmail != null && auth.rememberedEmail!.isNotEmpty) {
      _emailController.text = auth.rememberedEmail!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  void _showNotice(
    String message, {
    bool isError = false,
    bool isSuccess = false,
  }) {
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
          shape: const StadiumBorder(),
          backgroundColor: isSuccess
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
        'Lengkapi email dan password dengan benar terlebih dahulu.',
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
        builder: (_) =>
            RegisterScreen(initialServerUrl: _serverController.text),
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
                  color: _LoginPalette.onSurfaceVariant,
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
                  shape: const StadiumBorder(),
                ),
                child: const Text('Simpan URL Server'),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(tempCtrl.dispose);
  }

  InputDecoration _pillDecoration({
    required String hintText,
    required Widget suffixIcon,
  }) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide(
        color: _LoginPalette.outlineVariant.withValues(alpha: 0.6),
      ),
    );
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 14,
        color: _LoginPalette.onSurfaceVariant.withValues(alpha: 0.75),
      ),
      filled: true,
      fillColor: _LoginPalette.inputBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      border: baseBorder,
      enabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _LoginPalette.navy, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _LoginPalette.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: _LoginPalette.danger, width: 1.5),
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
          backgroundColor: _LoginPalette.surface,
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
                            // Top-Left Brand Lockup (tekan lama untuk pengaturan URL server)
                            FadeSlideIn(
                              delay: Duration.zero,
                              child: GestureDetector(
                                onLongPress: _openServerConfigSheet,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: _LoginPalette.navy,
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
                                              color: _LoginPalette.surface,
                                              height: 1.0,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Container(
                                            width: 14,
                                            height: 2.2,
                                            decoration: BoxDecoration(
                                              color: _LoginPalette.orangeAccent,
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
                                        color: _LoginPalette.navy,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Main Greeting + Pill Form + Actions
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: AutofillGroup(
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Greeting Headline
                                      const FadeSlideIn(
                                        delay: Duration(milliseconds: 60),
                                        child: Text(
                                          'Halo,\nSilakan Masuk!',
                                          style: TextStyle(
                                            fontSize: 32,
                                            fontWeight: FontWeight.w700,
                                            height: 1.18,
                                            letterSpacing: -0.5,
                                            color: _LoginPalette.navy,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 28),

                                      // Email Pill Input
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 110),
                                        child: TextFormField(
                                          controller: _emailController,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.email,
                                          ],
                                          enabled: !isBusy,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: _LoginPalette.navy,
                                          ),
                                          decoration: _pillDecoration(
                                            hintText: 'Email',
                                            suffixIcon: const Icon(
                                              Icons.mail_outline_rounded,
                                              size: 20,
                                              color: _LoginPalette
                                                  .onSurfaceVariant,
                                            ),
                                          ),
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
                                      ),
                                      const SizedBox(height: 12),

                                      // Password Pill Input
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 150),
                                        child: TextFormField(
                                          controller: _passwordController,
                                          obscureText: _obscurePassword,
                                          textInputAction: TextInputAction.done,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          enabled: !isBusy,
                                          onFieldSubmitted: (_) =>
                                              _handleLogin(),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: _LoginPalette.navy,
                                          ),
                                          decoration: _pillDecoration(
                                            hintText: 'Password',
                                            suffixIcon: IconButton(
                                              onPressed: () {
                                                setState(() {
                                                  _obscurePassword =
                                                      !_obscurePassword;
                                                });
                                              },
                                              tooltip: _obscurePassword
                                                  ? 'Tampilkan password'
                                                  : 'Sembunyikan password',
                                              icon: Icon(
                                                _obscurePassword
                                                    ? Icons
                                                        .visibility_off_outlined
                                                    : Icons.visibility_outlined,
                                                size: 20,
                                                color: _LoginPalette
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                          validator: (val) =>
                                              val == null || val.isEmpty
                                                  ? 'Password tidak boleh kosong'
                                                  : null,
                                        ),
                                      ),
                                      const SizedBox(height: 8),

                                      // Lupa Password Link
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 180),
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: isBusy
                                                ? null
                                                : _openForgotPassword,
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: Text(
                                              'Lupa Password?',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w500,
                                                color: _LoginPalette.navy
                                                    .withValues(alpha: 0.8),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),

                                      // Primary MejaKas Navy Pill Button
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 210),
                                        child: SizedBox(
                                          height: 50,
                                          child: FilledButton(
                                            onPressed:
                                                isBusy ? null : _handleLogin,
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  _LoginPalette.navy,
                                              foregroundColor:
                                                  _LoginPalette.surface,
                                              elevation: 0,
                                              shape: const StadiumBorder(),
                                            ),
                                            child: isBusy
                                                ? const SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.2,
                                                      color: Colors.white,
                                                    ),
                                                  )
                                                : const Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        'Login',
                                                        style: TextStyle(
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      SizedBox(width: 8),
                                                      Icon(
                                                        Icons
                                                            .arrow_forward_rounded,
                                                        size: 18,
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 18),

                                      // Divider: Atau Masuk Dengan
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 240),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Divider(
                                                height: 1,
                                                color: _LoginPalette
                                                    .outlineVariant
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              child: Text(
                                                'Atau Masuk Dengan',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: _LoginPalette
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Divider(
                                                height: 1,
                                                color: _LoginPalette
                                                    .outlineVariant
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 18),

                                      // Clean White Google Login Pill Button
                                      FadeSlideIn(
                                        delay:
                                            const Duration(milliseconds: 270),
                                        child: SizedBox(
                                          height: 50,
                                          child: OutlinedButton(
                                            onPressed: isBusy
                                                ? null
                                                : _handleGoogleSignIn,
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor:
                                                  _LoginPalette.surface,
                                              foregroundColor:
                                                  _LoginPalette.navy,
                                              side: const BorderSide(
                                                color: _LoginPalette
                                                    .outlineVariant,
                                              ),
                                              shape: const StadiumBorder(),
                                            ),
                                            child: const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                _GoogleBrandGlyph(size: 18),
                                                SizedBox(width: 10),
                                                Text(
                                                  'Masuk dengan Google',
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: _LoginPalette.navy,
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
                              ),
                            ),

                            // Footer Sign Up Link
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 300),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'Belum punya akun? ',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _LoginPalette.onSurfaceVariant,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: isBusy ? null : _openRegister,
                                      child: const Text(
                                        'Daftar',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: _LoginPalette.navy,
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
      ..color = _LoginPalette.navy.withValues(alpha: 0.95)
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

    // Red (top)
    canvas.drawArc(arcRect, -2.55, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow (left)
    canvas.drawArc(arcRect, 2.35, 1.45, false, arcPaint(const Color(0xFFFBBC05)));
    // Green (bottom)
    canvas.drawArc(arcRect, 0.72, 1.70, false, arcPaint(const Color(0xFF34A853)));
    // Blue (right)
    canvas.drawArc(arcRect, -0.08, 0.92, false, arcPaint(const Color(0xFF4285F4)));

    // Blue crossbar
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
