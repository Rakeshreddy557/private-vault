import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screen_protector/screen_protector.dart';

import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/vault_home_screen.dart';
import 'models/user.dart';
import 'services/app_router.dart';
import 'services/auth_service.dart';
import 'services/theme_service.dart';
import 'utils/constants.dart';
import 'utils/exceptions.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    PlatformDispatcher.instance.onError = (_, __) => true;
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
    };
    Object? initError;
    try {
      await AuthService.instance.init();
      await ThemeService.instance.load();
    } on Object catch (e) {
      initError = e;
    }
    ErrorWidget.builder = (details) {
      if (kDebugMode) {
        return ErrorWidget(details.exception);
      }
      return const Scaffold(
        body: Center(
            child: Text('Something went wrong. Please restart the app.')),
      );
    };
    runApp(PrivateVaultApp(initError: initError?.toString()));
  }, (_, __) {});
}

class PrivateVaultApp extends StatelessWidget {
  const PrivateVaultApp({super.key, this.initError});

  final String? initError;

  static const _publicRoutes = <String>{
    LoginScreen.routeName,
    SignupScreen.routeName,
    ForgotPasswordScreen.routeName,
  };

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final name = settings.name ?? '/';
    final isPublic = _publicRoutes.contains(name);
    final signedIn = AuthService.instance.isSignedIn;

    if (!signedIn && !isPublic) {
      return MaterialPageRoute<void>(
        settings: const RouteSettings(name: LoginScreen.routeName),
        builder: (_) => LoginScreen(onAuthenticated: AppRouter.showVault),
      );
    }
    if (signedIn && isPublic) {
      return MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/'),
        builder: (_) => VaultHomeScreen(
          onLock: AppRouter.lock,
          onSignedOut: AppRouter.showLogin,
        ),
      );
    }

    switch (name) {
      case LoginScreen.routeName:
        return MaterialPageRoute<void>(
          settings: const RouteSettings(name: LoginScreen.routeName),
          builder: (_) => LoginScreen(onAuthenticated: AppRouter.showVault),
        );
      case SignupScreen.routeName:
        return MaterialPageRoute<void>(
            settings: settings, builder: (_) => const SignupScreen());
      case ForgotPasswordScreen.routeName:
        return MaterialPageRoute<void>(
            settings: settings, builder: (_) => const ForgotPasswordScreen());
      case SettingsScreen.routeName:
        if (!signedIn) {
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: LoginScreen.routeName),
            builder: (_) => LoginScreen(onAuthenticated: AppRouter.showVault),
          );
        }
        return MaterialPageRoute<void>(
            settings: settings, builder: (_) => const SettingsScreen());
      case '/':
      default:
        if (signedIn) {
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/'),
            builder: (_) => VaultHomeScreen(
                onLock: AppRouter.lock, onSignedOut: AppRouter.showLogin),
          );
        }
        return MaterialPageRoute<void>(
          settings: const RouteSettings(name: LoginScreen.routeName),
          builder: (_) => LoginScreen(onAuthenticated: AppRouter.showVault),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.instance.mode,
      builder: (context, mode, _) => MaterialApp(
        navigatorKey: AppRouter.navigatorKey,
        title: 'Private Vault',
        debugShowCheckedModeBanner: false,
        themeMode: mode,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF673AB7)),
          useMaterial3: true,
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
          ),
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF673AB7),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
          ),
        ),
        builder: (context, child) => _SessionActivityGuard(
          child: child ?? const SizedBox.shrink(),
        ),
        home: initError != null
            ? _InitErrorScreen(message: initError!)
            : const SessionGate(),
        onGenerateRoute: _onGenerateRoute,
        onUnknownRoute: (_) => MaterialPageRoute<void>(
          settings: const RouteSettings(name: LoginScreen.routeName),
          builder: (_) => LoginScreen(onAuthenticated: AppRouter.showVault),
        ),
      ),
    );
  }
}

class _InitErrorScreen extends StatelessWidget {
  const _InitErrorScreen({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 56),
                  const SizedBox(height: 16),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  const Text(
                    'Open browser DevTools Console for details.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  User? _restoredUser;
  String? _error;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSession());
  }

  Future<void> _restoreSession() async {
    try {
      final user = await AuthService.instance.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _restoredUser = user;
        _checking = false;
      });
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _checking = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'Could not check the saved session.';
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 56),
                SizedBox(height: 16),
                CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      );
    }
    if (_error != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () {
                      setState(() {
                        _error = null;
                        _checking = true;
                      });
                      unawaited(_restoreSession());
                    },
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (AuthService.instance.isSignedIn) {
      return VaultHomeScreen(
        onLock: AppRouter.lock,
        onSignedOut: AppRouter.showLogin,
      );
    }
    return LoginScreen(
      initialUsername: _restoredUser?.username,
      onAuthenticated: AppRouter.showVault,
    );
  }
}

class _SessionActivityGuard extends StatefulWidget {
  const _SessionActivityGuard({required this.child});

  final Widget child;

  @override
  State<_SessionActivityGuard> createState() => _SessionActivityGuardState();
}

class _SessionActivityGuardState extends State<_SessionActivityGuard>
    with WidgetsBindingObserver {
  Timer? _inactivityTimer;
  DateTime? _lastPausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppRouter.onVaultOpened = _resetInactivityTimer;
    if (!kIsWeb) {
      unawaited(ScreenProtector.preventScreenshotOn());
      unawaited(ScreenProtector.protectDataLeakageOn());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    AppRouter.onVaultOpened = null;
    if (!kIsWeb) {
      unawaited(ScreenProtector.preventScreenshotOff());
      unawaited(ScreenProtector.protectDataLeakageOff());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _lastPausedAt = DateTime.now();
      return;
    }
    if (state == AppLifecycleState.resumed && _lastPausedAt != null) {
      final elapsed = DateTime.now().difference(_lastPausedAt!);
      _lastPausedAt = null;
      if (elapsed >= VaultConstants.autoLockDuration &&
          AuthService.instance.isSignedIn) {
        AppRouter.lock();
      } else {
        _resetInactivityTimer();
      }
    }
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    if (!AuthService.instance.isSignedIn) return;
    _inactivityTimer = Timer(VaultConstants.autoLockDuration, () {
      if (mounted && AuthService.instance.isSignedIn) AppRouter.lock();
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _resetInactivityTimer(),
        child: widget.child,
      );
}
