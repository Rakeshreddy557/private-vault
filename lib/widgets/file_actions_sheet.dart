import 'package:material_ui/material_ui.dart';

import '../models/vault_file.dart';
import 'vault_sheets.dart';

class VaultFileActions {
  const VaultFileActions({
    required this.onOpen,
    required this.onShare,
    required this.onMove,
    required this.onCopy,
    required this.onRename,
    required this.onInfo,
    required this.onDelete,
    this.extraActions,
  });

  final VoidCallback onOpen;
  final VoidCallback onShare;
  final VoidCallback onMove;
  final VoidCallback onCopy;
  final VoidCallback onRename;
  final VoidCallback onInfo;
  final VoidCallback onDelete;
  final List<VaultSheetAction>? extraActions;
}

Future<void> showVaultFileActionsSheet({
  required BuildContext context,
  required VaultFile file,
  required VaultFileActions actions,
}) {
  return showVaultActionsSheet(
    context: context,
    title: file.name,
    actions: [
      VaultSheetAction(
        icon: Icons.open_in_new,
        label: 'Open',
        onTap: actions.onOpen,
      ),
      VaultSheetAction(
        icon: Icons.share_outlined,
        label: 'Share',
        onTap: actions.onShare,
      ),
      VaultSheetAction(
        icon: Icons.drive_file_move_outlined,
        label: 'Move',
        subtitle: 'Move this file to an album',
        onTap: actions.onMove,
      ),
      VaultSheetAction(
        icon: Icons.copy_all_outlined,
        label: 'Copy',
        subtitle: 'Copy this file to an album',
        onTap: actions.onCopy,
      ),
      VaultSheetAction(
        icon: Icons.drive_file_rename_outline,
        label: 'Rename',
        onTap: actions.onRename,
      ),
      VaultSheetAction(
        icon: Icons.info_outline,
        label: 'Info',
        onTap: actions.onInfo,
      ),
      ...?actions.extraActions,
      VaultSheetAction(
        icon: Icons.delete_outline,
        label: 'Delete',
        destructive: true,
        onTap: actions.onDelete,
      ),
    ],
  );
}
