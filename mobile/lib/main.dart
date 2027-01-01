import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/pos_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/register_screen.dart';
import 'screens/splash_screen.dart';
import 'services/api_client.dart';
import 'services/auth_checker.dart';
import 'services/local_notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  final api = ApiClient();
  final authProvider = AuthProvider(api);
  final hasSeenOnboarding = await OnboardingScreen.hasCompleted();
  final initialThemeMode = await ThemeProvider.loadSavedMode();
  LocalNotificationService.instance.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => PosProvider(api)),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(initialMode: initialThemeMode),
        ),
      ],
      child: KasirkuApp(initialHasSeenOnboarding: hasSeenOnboarding),
    ),
  );
}

class KasirkuApp extends StatefulWidget {
  const KasirkuApp({
    super.key,
    this.splashDuration = const Duration(milliseconds: 3200),
    this.authChecker,
    this.initialHasSeenOnboarding = true,
  });

  final Duration splashDuration;
  final AuthChecker? authChecker;
  final bool initialHasSeenOnboarding;

  @override
  State<KasirkuApp> createState() => _KasirkuAppState();
}

class _KasirkuAppState extends State<KasirkuApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _splashCompleted = false;
  late bool _hasSeenOnboarding = widget.initialHasSeenOnboarding;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    final isAuthenticated =
        context.select<AuthProvider, bool>((a) => a.isAuthenticated);
    final themeMode = context.select<ThemeProvider?, ThemeMode>(
      (t) => t?.themeMode ?? ThemeMode.light,
    );

    final Widget screen;
    if (!_splashCompleted) {
      screen = SplashScreen(
        key: const ValueKey('splash'),
        authChecker: widget.authChecker ?? ProviderAuthChecker(authProvider),
        duration: widget.splashDuration,
        onCompleted: (_) {
          if (mounted) {
            setState(() => _splashCompleted = true);
          }
        },
      );
    } else if (isAuthenticated) {
      screen = const HomeShell(key: ValueKey('home'));
    } else if (!_hasSeenOnboarding) {
      screen = OnboardingScreen(
        key: const ValueKey('onboarding'),
        onLogin: () {
          if (mounted) {
            setState(() => _hasSeenOnboarding = true);
          }
        },
        onRegister: () {
          if (!mounted) return;
          setState(() => _hasSeenOnboarding = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _navigatorKey.currentState?.pushNamed('/register');
          });
        },
      );
    } else {
      screen = const LoginScreen(key: ValueKey('login'));
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: AppColors.brandName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.darkNavy,
      themeMode: themeMode,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: 0.9,
        maxScaleFactor: 1.12,
        child: child ?? const SizedBox.shrink(),
      ),
      routes: {
        '/home': (_) => const HomeShell(),
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: screen,
      ),
    );
  }
}
