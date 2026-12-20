import 'package:material_ui/material_ui.dart';

class VaultSheetAction {
  const VaultSheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;
}

Future<T?> showVaultSheet<T>({
  required BuildContext context,
  required Widget child,
}) {
  final media = MediaQuery.sizeOf(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    enableDrag: true,
    showDragHandle: true,
    useSafeArea: false,
    constraints: BoxConstraints(maxHeight: media.height * 0.8),
    builder: (context) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(child: child),
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showVaultActionsSheet({
  required BuildContext context,
  required String title,
  required List<VaultSheetAction> actions,
}) async {
  await showVaultSheet<void>(
    context: context,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final action in actions)
          ListTile(
            minTileHeight: 56,
            minLeadingWidth: 48,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            leading: Icon(
              action.icon,
              size: 28,
              color: action.destructive
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              action.label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: action.destructive
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
            ),
            subtitle: action.subtitle == null ? null : Text(action.subtitle!),
            onTap: () {
              Navigator.pop(context);
              action.onTap();
            },
          ),
        const SizedBox(height: 12),
      ],
    ),
  );
}

Future<String?> showVaultInputSheet({
  required BuildContext context,
  required String title,
  required String label,
  String? initialValue,
  String? hintText,
  String? emptyValue,
  required String confirmLabel,
}) async {
  final controller = TextEditingController(text: initialValue ?? '');
  final formKey = GlobalKey<FormState>();
  final result = await showVaultSheet<String>(
    context: context,
    child: Form(
      key: formKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: label, hintText: hintText),
              validator: (value) {
                if (emptyValue != null) return null;
                return value == null || value.trim().isEmpty
                    ? 'Enter a value'
                    : null;
              },
              onFieldSubmitted: (_) {
                if (formKey.currentState?.validate() ?? false) {
                  final value = controller.text.trim();
                  Navigator.pop(
                    context,
                    value.isEmpty ? emptyValue : value,
                  );
                }
              },
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () {
                      if (formKey.currentState?.validate() ?? false) {
                        final value = controller.text.trim();
                        Navigator.pop(
                          context,
                          value.isEmpty ? emptyValue : value,
                        );
                      }
                    },
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  controller.dispose();
  return result;
}

Future<bool?> showVaultConfirmSheet({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
}) {
  return showVaultSheet<bool>(
    context: context,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(message),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Future<void> showVaultInfoSheet({
  required BuildContext context,
  required String title,
  required Map<String, String> rows,
}) {
  return showVaultSheet<void>(
    context: context,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final entry in rows.entries)
          ListTile(
            minTileHeight: 56,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            title: Text(entry.key),
            subtitle: Text(entry.value),
          ),
        const SizedBox(height: 12),
      ],
    ),
  );
}
