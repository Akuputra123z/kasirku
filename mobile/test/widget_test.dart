import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku_pos/main.dart';
import 'package:kasirku_pos/models/models.dart';
import 'package:kasirku_pos/providers/auth_provider.dart';
import 'package:kasirku_pos/providers/pos_provider.dart';
import 'package:kasirku_pos/providers/theme_provider.dart';
import 'package:kasirku_pos/screens/catalog_screen.dart';
import 'package:kasirku_pos/screens/forgot_password_screen.dart';
import 'package:kasirku_pos/screens/history_screen.dart';
import 'package:kasirku_pos/screens/home_menu_screen.dart';
import 'package:kasirku_pos/screens/login_screen.dart';
import 'package:kasirku_pos/screens/onboarding_screen.dart';
import 'package:kasirku_pos/screens/pos_screen.dart';
import 'package:kasirku_pos/screens/register_screen.dart';
import 'package:kasirku_pos/screens/report_screen.dart';
import 'package:kasirku_pos/screens/shift_screen.dart';
import 'package:kasirku_pos/screens/splash_screen.dart';
import 'package:kasirku_pos/services/api_client.dart';
import 'package:kasirku_pos/services/auth_checker.dart';
import 'package:kasirku_pos/theme/app_theme.dart';
import 'package:kasirku_pos/widgets/auth_theme_tokens.dart';
import 'package:kasirku_pos/widgets/login_animations.dart';
import 'package:kasirku_pos/widgets/payment_success_overlay.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApiClient extends ApiClient {
  int transactionsFetchCount = 0;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    if (path == '/shifts/current') {
      return {
        'active_shift': null,
        'recent_shifts': <Map<String, dynamic>>[],
      };
    }
    if (path == '/transactions') {
      transactionsFetchCount++;
      return {
        'summary': {
          'today_revenue': transactionsFetchCount * 22000,
          'today_transactions': transactionsFetchCount,
        },
        'data': <Map<String, dynamic>>[],
      };
    }
    if (path == '/catalog') {
      return {
        'products': [
          {
            'id': 1,
            'name': 'Kopi Susu',
            'sku': 'KOP-001',
            'price': 18000,
            'cost_price': 9000,
            'stock': 20,
            'category_id': 1,
            'category_name': 'Minuman',
            'brand_id': 1,
            'brand_name': 'Nusantara',
            'status': 'active',
          },
        ],
        'categories': [
          {'id': 1, 'name': 'Minuman', 'description': '', 'products_count': 1},
        ],
        'brands': [
          {'id': 1, 'name': 'Nusantara', 'description': '', 'products_count': 1},
        ],
      };
    }
    if (path == '/reports') {
      return {
        'period': query?['period'] ?? 'today',
        'start_date': '2026-12-11',
        'end_date': '2026-12-11',
        'summary': {
          'total_revenue': 180000,
          'total_transactions': 6,
          'avg_transaction': 30000,
          'total_discount': 5000,
        },
        'payment_breakdown': [
          {'name': 'Tunai', 'count': 4, 'total': 120000},
          {'name': 'QRIS', 'count': 2, 'total': 60000},
        ],
        'top_products': [],
        'daily': [
          {'date': '2026-12-11', 'count': 6, 'revenue': 180000},
        ],
        'chart_series': [
          {
            'key': '09',
            'label': '09:00',
            'full_label': '09:00 – 12:00',
            'count': 2,
            'revenue': 60000,
          },
          {
            'key': '12',
            'label': '12:00',
            'full_label': '12:00 – 15:00',
            'count': 4,
            'revenue': 120000,
          },
        ],
      };
    }
    return <String, dynamic>{};
  }
}

class _FakeAuthChecker implements AuthChecker {
  const _FakeAuthChecker(this.status);

  final AuthStatus status;

  @override
  Future<AuthStatus> check() async => status;
}

void main() {
  testWidgets('KasirkuApp shows SplashScreen then completes auth flow', (
    WidgetTester tester,
  ) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);
    AuthStatus? completedStatus;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: MaterialApp(
          home: SplashScreen(
            authChecker: const _FakeAuthChecker(AuthStatus.unauthenticated),
            duration: const Duration(milliseconds: 200),
            onCompleted: (status) => completedStatus = status,
          ),
        ),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('mejakas'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(completedStatus, AuthStatus.unauthenticated);
  });

  testWidgets('KasirkuApp initially renders SplashScreen', (
    WidgetTester tester,
  ) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const KasirkuApp(
          authChecker: _FakeAuthChecker(AuthStatus.unauthenticated),
          splashDuration: Duration(seconds: 3),
        ),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('mejakas'), findsOneWidget);
  });

  testWidgets(
      'ShiftScreen renders AppBar and RefreshIndicator without MaterialLocalizations error',
      (WidgetTester tester) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const MaterialApp(home: ShiftScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Shift Kasir'), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(find.text('Belum Ada Shift Aktif'), findsOneWidget);
  });

  test('TokenAuthChecker.isExpired validates JWT exp and allows non-JWT tokens',
      () {
    String buildJwt(int exp) {
      final header = base64Url.encode(utf8.encode('{"alg":"HS256"}'));
      final payload = base64Url.encode(utf8.encode('{"exp":$exp}'));
      return '$header.$payload.sig';
    }

    final pastExp = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 60;
    final futureExp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;

    expect(TokenAuthChecker.isExpired(buildJwt(pastExp)), isTrue);
    expect(TokenAuthChecker.isExpired(buildJwt(futureExp)), isFalse);
    expect(TokenAuthChecker.isExpired('1|sanctum_plain_token'), isFalse);
  });

  testWidgets('LoginScreen renders clean white MejaKas template and FadeSlideIn cleanly',
      (WidgetTester tester) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.pump(const Duration(milliseconds: 900));

    expect(find.byType(FadeSlideIn), findsWidgets);
    expect(find.text('MejaKas'), findsOneWidget);
    expect(find.text('Halo,\nSilakan Masuk!'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
  });

  testWidgets('HistoryScreen auto-refreshes when tab becomes active', (
    WidgetTester tester,
  ) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);
    final posProvider = PosProvider(api);

    Widget buildHost(bool active) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: posProvider),
          ],
          child: MaterialApp(home: HistoryScreen(isActive: active)),
        );

    await tester.pumpWidget(buildHost(false));
    await tester.pumpAndSettle();
    expect(api.transactionsFetchCount, 1);

    await tester.pumpWidget(buildHost(true));
    await tester.pumpAndSettle();
    expect(api.transactionsFetchCount, 2);
  });

  testWidgets('CatalogScreen renders Produk, Kategori, and Brand tabs', (
    WidgetTester tester,
  ) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const MaterialApp(home: CatalogScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kelola Produk'), findsOneWidget);
    expect(find.text('Kopi Susu'), findsOneWidget);
    expect(find.text('Tambah Produk'), findsOneWidget);

    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    expect(find.text('Minuman'), findsOneWidget);
    expect(find.text('Tambah Kategori'), findsOneWidget);

    await tester.tap(find.text('Brand'));
    await tester.pumpAndSettle();
    expect(find.text('Nusantara'), findsOneWidget);
    expect(find.text('Tambah Brand'), findsOneWidget);
  });

  testWidgets('ReportScreen renders interactive Grafik Penjualan', (
    WidgetTester tester,
  ) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Laporan Penjualan'), findsOneWidget);
    expect(find.text('Grafik Penjualan'), findsOneWidget);
    expect(find.text('12:00 – 15:00'), findsOneWidget);
  });

  testWidgets(
      'OnboardingScreen navigates 3 slides, supports Dark Navy, and avoids overflow on all devices',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    var loginTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.darkNavy,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: OnboardingScreen(
            onLogin: () => loginTapped = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MejaKas'), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('Kasir Cepat, Struk Langsung Jadi'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Cuan Tambahan dari Transaksi PPOB'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pantau Omzet & Shift Real-Time'), findsOneWidget);
    expect(find.text('Siap Mulai'), findsOneWidget);
    expect(find.text('Masuk Sekarang'), findsOneWidget);

    await tester.tap(find.text('Masuk Sekarang'));
    await tester.pumpAndSettle();
    expect(loginTapped, isTrue);

    // Multi-device + Dark Navy verification (320px, landscape, tablet)
    for (final size in const <Size>[
      Size(320, 568),
      Size(667, 375),
      Size(834, 1194),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.darkNavy,
          themeMode: ThemeMode.dark,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: size.width <= 320
                  ? const TextScaler.linear(1.15)
                  : TextScaler.noScaling,
              disableAnimations: true,
            ),
            child: OnboardingScreen(onLogin: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  test('AuthProvider.mapGoogleSignInError returns null on popup_closed and friendly messages otherwise', () {
    expect(
      AuthProvider.mapGoogleSignInError(
        Exception('[google_sign_in_web] Error on TokenResponse: popup_closed'),
      ),
      isNull,
    );
    expect(
      AuthProvider.mapGoogleSignInError(
        Exception('popup_failed_to_open'),
      ),
      contains('diblokir browser'),
    );
    expect(
      AuthProvider.mapGoogleSignInError(
        Exception('PlatformException(sign_in_failed, ApiException: 10)'),
      ),
      contains('email dan kata sandi'),
    );
    expect(
      AuthProvider.mapGoogleSignInError(
        ApiException('Email Google ini belum terdaftar.'),
      ),
      'Email Google ini belum terdaftar.',
    );
  });

  testWidgets('showPaymentSuccessAnimation renders dialog template and actions cleanly',
      (WidgetTester tester) async {
    PaymentSuccessAction? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  selected = await showPaymentSuccessAnimation(
                    context,
                    amount: 220000,
                    paymentMethod: 'Tunai (Cash)',
                    changeAmount: 30000,
                    invoiceId: 'TRX-20261224-3DDB67',
                  );
                },
                child: const Text('Bayar'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bayar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Transaksi Berhasil!'), findsOneWidget);
    expect(find.text('Rp 220.000'), findsOneWidget);
    expect(find.text('Tunai (Cash)'), findsOneWidget);
    expect(find.text('#TRX-20261224-3DDB67'), findsOneWidget);
    expect(find.text('Cetak Struk & Selesai'), findsOneWidget);
    expect(find.text('Detail Struk'), findsNothing);
    expect(find.text('Kirim WA'), findsNothing);

    await tester.tap(find.text('Cetak Struk & Selesai'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(selected, PaymentSuccessAction.print);
  });

  testWidgets('RegisterScreen renders cleanly on compact 320px phone viewport',
      (WidgetTester tester) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 568),
              disableAnimations: true,
            ),
            child: RegisterScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun\nMejaKas Baru'), findsOneWidget);
    expect(find.text('Daftar Sekarang'), findsOneWidget);
    expect(find.text('Daftar dengan Google'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets(
      'Auth suite (Login, Register, Forgot/OTP/Reset) renders without overflow across 320px, 390px, landscape, and tablet',
      (WidgetTester tester) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);
    const viewports = <Size>[
      Size(320, 568), // Compact phone (iPhone SE / mini Android)
      Size(390, 844), // Standard phone
      Size(667, 375), // Landscape phone
      Size(834, 1194), // Tablet
    ];

    for (final size in viewports) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final screen in <Widget>[
        const LoginScreen(),
        const RegisterScreen(),
        const ForgotPasswordScreen(initialEmail: 'ismail@mejakas.id'),
      ]) {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: authProvider),
              ChangeNotifierProvider(create: (_) => PosProvider(api)),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: size.width <= 320
                      ? const TextScaler.linear(1.15)
                      : TextScaler.noScaling,
                  disableAnimations: true,
                ),
                child: screen,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
      'Dark Navy mode toggles cleanly via ThemeProvider and renders Auth suite without overflow',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);
    final themeProvider = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider(create: (_) => PosProvider(api)),
          ChangeNotifierProvider.value(value: themeProvider),
        ],
        child: Consumer<ThemeProvider>(
          builder: (_, theme, __) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.darkNavy,
            themeMode: theme.themeMode,
            home: const LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(themeProvider.isDark, isFalse);
    expect(find.byType(AuthThemeToggleButton), findsOneWidget);

    await tester.tap(find.byType(AuthThemeToggleButton));
    await tester.pumpAndSettle();

    expect(themeProvider.isDark, isTrue);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, AppColors.darkCanvas);
    expect(tester.takeException(), isNull);

    // Verify RegisterScreen and ForgotPasswordScreen also render cleanly in Dark Navy
    for (final screen in const <Widget>[
      RegisterScreen(),
      ForgotPasswordScreen(initialEmail: 'ismail@mejakas.id'),
    ]) {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => PosProvider(api)),
            ChangeNotifierProvider.value(value: themeProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.darkNavy,
            themeMode: ThemeMode.dark,
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final s = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(s.backgroundColor, AppColors.darkCanvas);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('HomeMenuScreen renders cleanly across 320px, 390px, and 834px devices',
      (WidgetTester tester) async {
    await initializeDateFormatting('id_ID', null);
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);

    for (final size in const [
      Size(320, 568), // Compact phone (iPhone SE / small Android)
      Size(390, 844), // Standard phone
      Size(834, 1194), // Tablet / iPad
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => PosProvider(api)),
          ],
          child: MaterialApp(
            home: HomeMenuScreen(
              isActive: true,
              onOpenPos: () {},
              onOpenHistory: () {},
              onOpenShift: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('OMZET HARI INI'), findsOneWidget);
      expect(find.text('Piutang / Kasbon'), findsOneWidget);
      expect(find.text('Pulsa, Token PLN & PPOB'), findsOneWidget);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'PosScreen renders cleanly across 320px, 390px, and 834px with cart stepper',
      (WidgetTester tester) async {
    final api = _FakeApiClient();
    final authProvider = AuthProvider(api);
    final posProvider = PosProvider(api)
      ..categories = [CategoryItem(id: 1, name: 'Minuman')]
      ..products = [
        ProductItem(
          id: 10,
          name: 'Es Kopi Susu Gula Aren',
          price: 18000,
          stock: 15,
          categoryId: 1,
          categoryName: 'Minuman',
          variants: const [],
        ),
        ProductItem(
          id: 11,
          name: 'Roti Bakar Coklat',
          price: 15000,
          stock: 3,
          categoryId: 1,
          categoryName: 'Minuman',
          variants: const [],
        ),
      ];

    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(834, 1194),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: posProvider),
          ],
          child: const MaterialApp(home: PosScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Foto'), findsOneWidget);
      expect(find.text('Member 15%'), findsOneWidget);
      expect(find.text('Es Kopi Susu Gula Aren'), findsOneWidget);
    }

    // Tap "+ Tambah" on first product to verify stepper & floating cart bar
    await tester.tap(find.text('+ Tambah').first);
    await tester.pumpAndSettle();
    expect(find.text('Bayar'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'PosProvider queues offline checkout on network loss and auto-syncs when online',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    var simulateOffline = true;
    final sentClientRefs = <String>[];

    final api = _OfflineTestableApiClient(
      isOffline: () => simulateOffline,
      onTransactionPost: (data) {
        final ref = (data['client_ref'] ?? '').toString();
        if (ref.isNotEmpty) sentClientRefs.add(ref);
      },
    );

    final authProvider = AuthProvider(api);
    final posProvider = PosProvider(api)
      ..paymentMethods = [
        PaymentMethodItem(id: 1, name: 'Tunai', type: 'cash'),
      ]
      ..products = [
        ProductItem(
          id: 99,
          name: 'Kopi Susu Offline',
          price: 20000,
          stock: 10,
          categoryId: 1,
          categoryName: 'Minuman',
          variants: const [],
        ),
      ];

    posProvider.addToCart(posProvider.products.first);
    posProvider.addToCart(posProvider.products.first);

    // 1. Checkout saat offline -> masuk antrean lokal & stok lokal berkurang 2
    final offlineTrx = await posProvider.checkout(
      paymentMethodId: 1,
      paidAmount: 50000,
    );
    expect(offlineTrx.status, 'offline_queued');
    expect(offlineTrx.changeAmount, 10000);
    expect(posProvider.pendingOfflineCount, 1);
    expect(posProvider.products.first.stock, 8);
    expect(posProvider.cart, isEmpty);

    // Render PosScreen -> banner offline harus tampil
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: posProvider),
        ],
        child: const MaterialApp(home: PosScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1 transaksi menunggu sinkronisasi'),
        findsOneWidget);

    // 2. Internet kembali -> syncOfflineQueue berhasil & antrean kosong
    simulateOffline = false;
    final syncRes = await posProvider.syncOfflineQueue(silent: false);
    expect(syncRes.syncedCount, 1);
    expect(syncRes.failedCount, 0);
    expect(syncRes.stoppedByNetwork, isFalse);
    expect(posProvider.pendingOfflineCount, 0);
    expect(sentClientRefs, contains(offlineTrx.transactionCode));

    await tester.pumpAndSettle();
    expect(find.textContaining('menunggu sinkronisasi'), findsNothing);
  });
}

class _OfflineTestableApiClient extends _FakeApiClient {
  final bool Function() isOffline;
  final void Function(Map<String, dynamic> data) onTransactionPost;

  _OfflineTestableApiClient({
    required this.isOffline,
    required this.onTransactionPost,
  });

  @override
  String? get token => 'test-token';

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    if (isOffline()) {
      throw ApiException('Offline', isNetworkError: true);
    }
    if (path == '/pos/transactions' && data != null) {
      onTransactionPost(data);
      return {
        'message': 'OK',
        'transaction': {
          'id': 500,
          'transaction_code': 'TRX-SYNCED-001',
          'subtotal_amount': 40000,
          'tax_amount': 0,
          'discount_amount': 0,
          'total_amount': 40000,
          'paid_amount': 50000,
          'change_amount': 10000,
          'status': 'completed',
          'payment_method': {'name': 'Tunai'},
          'user': {'name': 'Kasir'},
          'items': const [],
        },
      };
    }
    return <String, dynamic>{};
  }
}
