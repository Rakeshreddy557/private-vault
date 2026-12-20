import 'package:material_ui/material_ui.dart';
import '../services/app_router.dart';
import '../services/auth_service.dart';
import '../services/theme_service.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  static const routeName = '/settings';

  String _themeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  @override
  Widget build(BuildContext context) {
    if (!AuthService.instance.isSignedIn) {
      return LoginScreen(onAuthenticated: AppRouter.showVault);
    }
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeService.instance.mode,
          builder: (context, mode, _) => ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Signed in as'),
                subtitle: Text(AuthService.instance.currentUser.username),
              ),
              ListTile(
                leading: const Icon(Icons.brightness_6_outlined),
                title: const Text('Theme'),
                subtitle: Text(_themeLabel(mode)),
                trailing: DropdownButton<ThemeMode>(
                  value: mode,
                  onChanged: (value) {
                    if (value != null) ThemeService.instance.setMode(value);
                  },
                  items: const [
                    DropdownMenuItem(
                        value: ThemeMode.system, child: Text('System')),
                    DropdownMenuItem(
                        value: ThemeMode.light, child: Text('Light')),
                    DropdownMenuItem(
                        value: ThemeMode.dark, child: Text('Dark')),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.password),
                title: const Text('Change password'),
                subtitle:
                    const Text('Re-encrypts your vault with the new password'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                ),
              ),
              const ListTile(
                leading: Icon(Icons.timer_outlined),
                title: Text('Automatic lock'),
                subtitle: Text('Locks after 2 minutes without activity'),
              ),
              const ListTile(
                leading: Icon(Icons.shield_outlined),
                title: Text('Screen protection'),
                subtitle:
                    Text('Screenshots and app-switcher previews are blocked'),
              ),
              const ListTile(
                leading: Icon(Icons.cloud_off_outlined),
                title: Text('On-device only'),
                subtitle: Text('No cloud sync, analytics, or advertising'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _newPassword.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await AuthService.instance.changePassword(
        _current.text,
        _newPassword.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on ValidationException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object {
      setState(
          () => _error = 'Password update failed. Your vault was not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(title: const Text('Change password')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _current,
                    obscureText: true,
                    decoration:
                        const InputDecoration(labelText: 'Current password'),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Enter your current password.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _newPassword,
                    obscureText: true,
                    decoration:
                        const InputDecoration(labelText: 'New password'),
                    validator: Validators.password,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Confirm new password'),
                    validator: (value) => Validators.passwordMatch(
                      value,
                      _newPassword.text,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Re-encrypting…' : 'Update password'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
