import 'package:material_ui/material_ui.dart';

class VaultSelectionAction {
  const VaultSelectionAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
}

class VaultSelectionBar extends StatelessWidget {
  const VaultSelectionBar({
    required this.actions,
    super.key,
  });

  final List<VaultSelectionAction> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: BottomAppBar(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              for (final action in actions)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: action.label,
                    child: InkWell(
                      onTap: action.onTap,
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 56,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              action.icon,
                              size: 22,
                              color: action.destructive
                                  ? colors.error
                                  : colors.primary,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              action.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: action.destructive
                                        ? colors.error
                                        : null,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
