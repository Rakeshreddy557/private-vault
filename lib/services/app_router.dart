import 'package:material_ui/material_ui.dart';

import '../screens/login_screen.dart';
import '../screens/vault_home_screen.dart';
import 'auth_service.dart';
import 'file_preview_service.dart';

class AppRouter {
  AppRouter._();

  static final navigatorKey = GlobalKey<NavigatorState>();
  static VoidCallback? onVaultOpened;

  static void showLogin({String? initialUsername}) {
    navigatorKey.currentState?.pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          initialUsername: initialUsername,
          onAuthenticated: showVault,
        ),
      ),
    );
  }

  static void showVault() {
    navigatorKey.currentState?.pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => VaultHomeScreen(
          onLock: lock,
          onSignedOut: showLogin,
        ),
      ),
    );
    onVaultOpened?.call();
  }

  static void lock() {
    final username = AuthService.instance.currentUser.username;
    FilePreviewService.instance.clear();
    AuthService.instance.lock();
    showLogin(initialUsername: username);
  }
}
