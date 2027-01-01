import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/form_feedback.dart';
import '../widgets/auth_theme_tokens.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Halaman Login mobile MejaKas (Mode Terang & Mode Gelap Navy + Organic Accent + Pill Form),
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
    final p = AuthPalette.of(context);
    final tempCtrl = TextEditingController(text: _serverController.text);

    showModalBottomSheet<void>(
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
            0,
            24,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pengaturan Server Backend',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.primaryText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Produksi: https://mejakas.com\nLokal: http://<IP-Laptop>:8000',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: p.mutedText,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: tempCtrl,
                keyboardType: TextInputType.url,
                style: TextStyle(color: p.primaryText),
                decoration: InputDecoration(
                  labelText: 'URL Server',
                  hintText: 'https://mejakas.com',
                  prefixIcon: Icon(
                    Icons.dns_outlined,
                    size: 20,
                    color: p.mutedText,
                  ),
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
                  backgroundColor: p.primaryBtnBg,
                  foregroundColor: p.primaryBtnFg,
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
                              // Top Header: Brand Lockup + Toggle Mode Gelap Navy
                              FadeSlideIn(
                                delay: Duration.zero,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    GestureDetector(
                                      onLongPress: _openServerConfigSheet,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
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
                                    ),
                                    const AuthThemeToggleButton(),
                                  ],
                                ),
                              ),

                              // Main Greeting + Pill Form + Actions
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 32),
                                child: AutofillGroup(
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // Greeting Headline
                                        FadeSlideIn(
                                          delay:
                                              const Duration(milliseconds: 60),
                                          child: Text(
                                            'Halo,\nSilakan Masuk!',
                                            style: TextStyle(
                                              fontSize: 32,
                                              fontWeight: FontWeight.w700,
                                              height: 1.18,
                                              letterSpacing: -0.5,
                                              color: p.primaryText,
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
                                            textInputAction:
                                                TextInputAction.next,
                                            autofillHints: const [
                                              AutofillHints.email,
                                            ],
                                            enabled: !isBusy,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: p.primaryText,
                                            ),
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
                                            textInputAction:
                                                TextInputAction.done,
                                            autofillHints: const [
                                              AutofillHints.password,
                                            ],
                                            enabled: !isBusy,
                                            onFieldSubmitted: (_) =>
                                                _handleLogin(),
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: p.primaryText,
                                            ),
                                            decoration: _pillDecoration(
                                              p,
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
                                                      : Icons
                                                          .visibility_outlined,
                                                  size: 20,
                                                  color: p.mutedText,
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
                                                  color: p.primaryText
                                                      .withValues(alpha: 0.85),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),

                                        // Primary Pill Button
                                        FadeSlideIn(
                                          delay:
                                              const Duration(milliseconds: 210),
                                          child: SizedBox(
                                            height: 50,
                                            child: FilledButton(
                                              onPressed:
                                                  isBusy ? null : _handleLogin,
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
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2.2,
                                                        color: p.primaryBtnFg,
                                                      ),
                                                    )
                                                  : const Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            'Login',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 14.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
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
                                                  color: p.border
                                                      .withValues(alpha: 0.7),
                                                ),
                                              ),
                                              Flexible(
                                                flex: 0,
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                  ),
                                                  child: Text(
                                                    'Atau Masuk Dengan',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: p.mutedText,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Divider(
                                                  height: 1,
                                                  color: p.border
                                                      .withValues(alpha: 0.7),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 18),

                                        // Google Login Pill Button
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
                                                backgroundColor: p.googleBtnBg,
                                                foregroundColor: p.primaryText,
                                                side: BorderSide(
                                                  color: p.googleBtnBorder,
                                                ),
                                                shape: const StadiumBorder(),
                                              ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const _GoogleBrandGlyph(
                                                    size: 18,
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Flexible(
                                                    child: Text(
                                                      'Masuk dengan Google',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight:
                                                            FontWeight.w600,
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
                                ),
                              ),

                              // Footer Sign Up Link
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
                                        'Belum punya akun? ',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: p.mutedText,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: isBusy ? null : _openRegister,
                                        child: Text(
                                          'Daftar',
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
