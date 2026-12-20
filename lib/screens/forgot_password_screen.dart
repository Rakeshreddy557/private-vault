import 'package:material_ui/material_ui.dart';

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});
  static const routeName = '/forgot-password';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Forgot password')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.key_off, size: 48),
                const SizedBox(height: 16),
                Text(
                  'Your password cannot be reset',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                const Text(
                  'It is used to derive the key that encrypts your vault. No password '
                  'or recovery key is stored, so changing it without the current '
                  'password would make your files permanently unreadable. If you '
                  'cannot remember it, clear this app’s local data to start a new vault.',
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Return to sign in'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
