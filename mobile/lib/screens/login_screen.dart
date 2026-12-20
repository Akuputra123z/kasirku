import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/login_animations.dart' show FadeSlideIn;
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class _P {
  static const green = Color(0xFF1B1F3B); // Mejakas Navy
  static const saffron = Color(0xFFF5B83D); // Mejakas Amber
  static const ink = Color(0xFF1E1B4B); // Mejakas Ink
  static const paper = Color(0xFFFBFAF7); // Mejakas Paper
  static const border = Color(0xFFE4E6EE);
  static const muted = Color(0xFF646A82);
  static const danger = Color(0xFFDC2626);
}

/// Login bergaya "hero illustration": pemandangan kota kecil di pagi hari
/// (matahari, awan bergerak, deretan toko) + kartu putih berisi form.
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

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const _headerH = 330.0;
  static const _overlap = 32.0;

  late final AnimationController _loop;
  final _form = GlobalKey<FormState>();
  final _storeName = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _server = TextEditingController();

  bool _isRegister = false;
  bool _hide = true;
  bool _remember = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    final auth = context.read<AuthProvider>();
    _server.text = auth.api.baseUrl;
    if (auth.rememberedEmail != null && auth.rememberedEmail!.isNotEmpty) {
      _email.text = auth.rememberedEmail!;
      _remember = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
      _loop.value = 0.15;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _storeName.dispose();
    _email.dispose();
    _pass.dispose();
    _server.dispose();
    super.dispose();
  }

  void _toggleRegister() {
    if (widget.onRegister != null) {
      widget.onRegister!();
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(initialServerUrl: _server.text),
      ),
    );
  }

  void _showNotice(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError ? _P.danger : _P.ink,
        ),
      );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false) || _busy) return;
    setState(() => _busy = true);
    try {
      if (widget.onSubmit != null && !_isRegister) {
        await widget.onSubmit!(_email.text.trim(), _pass.text, _remember);
      } else {
        final auth = context.read<AuthProvider>();
        if (_isRegister) {
          await auth.register(
            serverUrl: _server.text,
            storeName: _storeName.text,
            email: _email.text,
            password: _pass.text,
            rememberMe: _remember,
          );
        } else {
          await auth.login(
            serverUrl: _server.text,
            email: _email.text,
            password: _pass.text,
            rememberMe: _remember,
          );
        }
      }
      TextInput.finishAutofillContext();
    } catch (e) {
      if (mounted) {
        _showNotice(e.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthProvider>().loginWithGoogle(
            serverUrl: _server.text,
            rememberMe: _remember,
          );
    } catch (e) {
      if (mounted) {
        _showNotice(e.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openForgotPassword() async {
    if (widget.onForgotPassword != null) {
      widget.onForgotPassword!();
      return;
    }
    final result = await Navigator.of(context).push<Map<String, String>>(
      MaterialPageRoute<Map<String, String>>(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: _email.text.trim(),
        ),
      ),
    );
    if (!mounted || result == null) return;
    final resetEmail = result['email'];
    final message = result['message'];
    if (resetEmail != null && resetEmail.isNotEmpty) {
      _email.text = resetEmail;
    }
    _pass.clear();
    if (message != null && message.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: _P.green,
          ),
        );
    }
  }

  void _openServerConfigSheet() {
    final tempCtrl = TextEditingController(text: _server.text);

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
                  color: _P.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'iOS Simulator / Web: http://127.0.0.1:8000\nHP fisik (Wi-Fi sama): http://<IP-Laptop>:8000',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: _P.muted,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: tempCtrl,
                keyboardType: TextInputType.url,
                decoration: _dec('http://127.0.0.1:8000', Icons.dns_outlined)
                    .copyWith(labelText: 'URL Server'),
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
                  setState(() => _server.text = value);
                  context.read<AuthProvider>().api.setBaseUrl(value);
                  Navigator.pop(ctx);
                  _showNotice('URL server disimpan: $value');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: _P.green,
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
      value: SystemUiOverlayStyle.dark,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: Colors.white,
          body: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: _headerH,
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _ScenePainter(_loop)),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 28),
                      child: FadeSlideIn(
                        delay: const Duration(milliseconds: 100),
                        child: const _Brand(),
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    children: [
                      const SizedBox(height: _headerH - _overlap),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 200),
                        dy: 48,
                        child: Container(
                          width: double.infinity,
                          constraints: BoxConstraints(
                            minHeight: math.max(
                              0.0,
                              c.maxHeight - (_headerH - _overlap),
                            ),
                          ),
                          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(_overlap),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x1A000000),
                                blurRadius: 24,
                                offset: Offset(0, -6),
                              ),
                            ],
                          ),
                          child: SafeArea(
                            top: false,
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 430),
                                child: _buildForm(isBusy),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 8,
                  child: SafeArea(
                    bottom: false,
                    child: IconButton(
                      tooltip: 'Atur URL Server',
                      onPressed: _openServerConfigSheet,
                      icon: const Icon(
                        Icons.tune_rounded,
                        color: _P.green,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(bool isBusy) {
    return AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                _isRegister ? 'Mulai Toko Anda' : 'Selamat Datang',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: _P.green,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                _isRegister
                    ? 'Daftarkan toko Anda untuk mulai mencatat transaksi'
                    : 'Masuk untuk mulai melayani pelanggan',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: _P.muted),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: !_isRegister
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('Nama Toko'),
                          TextFormField(
                            controller: _storeName,
                            textInputAction: TextInputAction.next,
                            decoration: _dec(
                              'Contoh: Kedai Kopi Nusantara',
                              Icons.storefront_outlined,
                            ),
                            validator: (v) {
                              if (!_isRegister) return null;
                              if (v == null || v.trim().length < 2) {
                                return 'Nama toko minimal 2 karakter';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
            ),
            const _Label('Email'),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: _dec('Masukkan email Anda', Icons.mail_outline),
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.isEmpty) return 'Email wajib diisi';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
                  return 'Format email tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const _Label('Kata Sandi'),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              autofillHints: [
                _isRegister
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: _dec(
                'Masukkan kata sandi',
                Icons.lock_outline,
                suffix: IconButton(
                  tooltip:
                      _hide ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                  icon: Icon(
                    _hide
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Kata sandi wajib diisi';
                if (_isRegister && v.length < 8) {
                  return 'Kata sandi minimal 8 karakter';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _remember = !_remember),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _remember,
                          activeColor: _P.green,
                          onChanged: (v) =>
                              setState(() => _remember = v ?? false),
                        ),
                        const Text(
                          'Ingat saya',
                          style: TextStyle(color: _P.ink),
                        ),
                      ],
                    ),
                  ),
                  if (!_isRegister)
                    TextButton(
                      onPressed: _openForgotPassword,
                      style: TextButton.styleFrom(foregroundColor: _P.green),
                      child: const Text(
                        'Lupa kata sandi?',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: isBusy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: _P.green,
                  disabledBackgroundColor: _P.green.withValues(alpha: 0.6),
                  shape: const StadiumBorder(),
                ),
                child: isBusy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isRegister ? 'Daftar Toko' : 'Masuk',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 22),
            const Row(
              children: [
                Expanded(child: Divider(color: _P.border)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Atau masuk dengan',
                    style: TextStyle(fontSize: 12, color: _P.muted),
                  ),
                ),
                Expanded(child: Divider(color: _P.border)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Social(
                  label: 'Masuk dengan Google',
                  onTap: widget.onGoogle ?? _handleGoogleSignIn,
                  child: const Text(
                    'G',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF4285F4),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                _Social(
                  label: 'Masuk dengan Apple',
                  onTap: widget.onApple ??
                      () => _showNotice(
                            'Login Apple akan segera tersedia di versi iOS.',
                          ),
                  child: const Icon(Icons.apple, size: 26, color: Colors.black),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _isRegister ? 'Sudah punya akun? ' : 'Belum punya akun? ',
                    style: const TextStyle(color: _P.muted),
                  ),
                  GestureDetector(
                    onTap: _toggleRegister,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _isRegister ? 'Masuk' : 'Daftar',
                        style: const TextStyle(
                          color: _P.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9AA5A0)),
      prefixIcon: Icon(icon, color: _P.muted),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFFAFBFA),
      contentPadding: const EdgeInsets.symmetric(vertical: 18),
      enabledBorder: b(_P.border),
      focusedBorder: b(_P.green, 1.6),
      errorBorder: b(Colors.red.shade400),
      focusedErrorBorder: b(Colors.red.shade400, 1.6),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: _P.ink,
            fontSize: 14,
          ),
        ),
      );
}

class _Social extends StatelessWidget {
  const _Social({required this.child, required this.label, this.onTap});
  final Widget child;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 32,
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _P.border),
              color: const Color(0xFFFAFBFA),
            ),
            child: child,
          ),
        ),
      );
}

/// Logo + nama Mejakas.
class _Brand extends StatelessWidget {
  const _Brand();
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/icon/mejakas-terang.png',
        height: 46,
        fit: BoxFit.contain,
      );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final r = Path()
      ..moveTo(24, 12)
      ..lineTo(96, 12)
      ..lineTo(96, 98);
    for (var x = 90.0; x >= 24; x -= 6) {
      r.lineTo(x, ((x - 24) / 6).round().isEven ? 98 : 92);
    }
    r.close();
    canvas.drawPath(r, Paint()..color = _P.green);
    Paint s(Color c) => Paint()
      ..color = c
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(45, 32), const Offset(45, 78), s(_P.paper));
    canvas.drawLine(const Offset(45, 57), const Offset(74, 32), s(_P.paper));
    canvas.drawLine(const Offset(52, 58), const Offset(76, 80), s(_P.saffron));
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}

/// Pemandangan: langit pagi, matahari berdenyut pelan, awan melayang,
/// bukit berlapis, deretan toko berkanopi, dan pohon.
/// t = 0..1 selama 60 detik; semua gerakan berulang mulus.
class _ScenePainter extends CustomPainter {
  _ScenePainter(this.anim) : super(repaint: anim);
  final Animation<double> anim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height, t = anim.value;
    final rect = Offset.zero & size;

    // Langit
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFBFE6F2), Color(0xFFF8F3E3), Color(0xFFFBD9A8)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );

    // Matahari + halo (denyut 15x per 60 dtk = 4 dtk sekali)
    final sun = Offset(w * 0.8, h * 0.3);
    final pulse = 1 + 0.07 * math.sin(t * 2 * math.pi * 15);
    canvas.drawCircle(
      sun,
      130 * pulse,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xAAFFF3B0), Color(0x00FFF3B0)],
        ).createShader(Rect.fromCircle(center: sun, radius: 130 * pulse)),
    );
    canvas.drawCircle(sun, 24, Paint()..color = const Color(0xFFFFF4C2));

    // Awan melayang (k bilangan bulat => loop mulus)
    final cp = Paint()..color = Colors.white.withValues(alpha: 0.9);
    for (final (x0, y, s, k) in const [
      (0.1, 0.2, 1.0, 1),
      (0.55, 0.38, 0.75, 2),
      (0.85, 0.12, 0.6, 1),
    ]) {
      final span = w + 200;
      final x = (x0 * w + k * t * span) % span - 100;
      _cloud(canvas, x, h * y, s, cp);
    }

    // Bukit
    _hill(canvas, size, h * 0.62, 1.2, 0.6, 0.04, const Color(0xFFD5DAEC));
    _hill(canvas, size, h * 0.72, 1.8, 2.0, 0.035, const Color(0xFFB3BCD9));

    // Deretan toko
    final y0 = h * 0.87;
    const walls = [
      Color(0xFFF3E3C7),
      Color(0xFFE9CBA7),
      Color(0xFFF7EFDC),
      Color(0xFFD9EBE4),
    ];
    const specs = [
      (-0.02, 0.2, 70.0),
      (0.17, 0.19, 98.0),
      (0.34, 0.17, 62.0),
      (0.49, 0.2, 88.0),
      (0.67, 0.18, 66.0),
      (0.83, 0.2, 82.0),
    ];
    for (var i = 0; i < specs.length; i++) {
      final (fx, fw, bh) = specs[i];
      final x = fx * w, bw = fw * w, top = y0 - bh;
      final wall = walls[i % walls.length];
      canvas.drawRect(Rect.fromLTWH(x, top, bw, bh), Paint()..color = wall);
      canvas.drawRect(
        Rect.fromLTWH(x - 2, top - 6, bw + 4, 8),
        Paint()..color = Color.lerp(wall, Colors.black, 0.14)!,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + bw * 0.15, top + bh * 0.16, bw * 0.7, 14),
          const Radius.circular(3),
        ),
        Paint()..color = _P.green,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + bw * 0.25, top + bh * 0.16 + 6, bw * 0.5, 2),
        Paint()..color = _P.saffron,
      );
      final ay = top + bh * 0.45;
      canvas.drawRect(
        Rect.fromLTRB(x + 6, ay + 14, x + bw - 6, y0),
        Paint()..color = const Color(0xFFBFE3D6).withValues(alpha: 0.85),
      );
      canvas.drawRect(
        Rect.fromLTWH(x + bw / 2 - 7, ay + 22, 14, y0 - ay - 22),
        Paint()..color = _P.green.withValues(alpha: 0.35),
      );
      _awning(canvas, x + 2, ay, bw - 4, i.isEven ? _P.green : _P.saffron);
    }

    // Trotoar
    canvas.drawRect(
      Rect.fromLTRB(0, y0, w, h),
      Paint()..color = const Color(0xFFD9C7A5),
    );

    // Pohon
    for (final fx in const [0.05, 0.95]) {
      final cx = fx * w;
      canvas.drawRect(
        Rect.fromLTWH(cx - 3, y0 - 30, 6, 32),
        Paint()..color = const Color(0xFF6B4A2E),
      );
      canvas.drawCircle(
        Offset(cx, y0 - 44),
        24,
        Paint()..color = const Color(0xFF3E8F68),
      );
      canvas.drawCircle(
        Offset(cx + 12, y0 - 34),
        16,
        Paint()..color = const Color(0xFF2F7A57),
      );
    }
  }

  void _cloud(Canvas c, double cx, double cy, double s, Paint p) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, cy + 6 * s),
          width: 96 * s,
          height: 22 * s,
        ),
        Radius.circular(11 * s),
      ),
      p,
    );
    c.drawCircle(Offset(cx - 18 * s, cy - 2 * s), 16 * s, p);
    c.drawCircle(Offset(cx + 8 * s, cy - 10 * s), 20 * s, p);
    c.drawCircle(Offset(cx + 30 * s, cy), 13 * s, p);
  }

  void _hill(
    Canvas c,
    Size size,
    double base,
    double freq,
    double phase,
    double amp,
    Color color,
  ) {
    final p = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 8; x += 8) {
      p.lineTo(
        x,
        base +
            math.sin(x / size.width * 2 * math.pi * freq + phase) *
                size.height *
                amp,
      );
    }
    p.lineTo(size.width, size.height);
    p.close();
    c.drawPath(p, Paint()..color = color);
  }

  void _awning(Canvas c, double x, double y, double w, Color col) {
    const sw = 10.0;
    final n = (w / sw).floor();
    final off = (w - n * sw) / 2;
    for (var i = 0; i < n; i++) {
      final p = Paint()..color = i.isEven ? col : Colors.white;
      final px = x + off + i * sw;
      c.drawRect(Rect.fromLTWH(px, y, sw, 11), p);
      c.drawArc(Rect.fromLTWH(px, y + 5, sw, 12), 0, math.pi, true, p);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => false;
}
