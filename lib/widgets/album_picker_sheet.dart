import 'package:material_ui/material_ui.dart';

import '../models/vault_group.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import 'vault_sheets.dart';

class AlbumPickerResult {
  const AlbumPickerResult({this.albumId, this.albumName});
  final String? albumId;
  final String? albumName;
}

Future<AlbumPickerResult?> showAlbumPickerSheet(
  BuildContext context, {
  String? currentAlbumId,
  String title = 'Move to album',
}) async {
  final userId = AuthService.instance.currentUser.vaultId;
  final groups = await GroupService.instance.listGroups(userId);
  if (!context.mounted) return null;
  return showVaultSheet<AlbumPickerResult>(
    context: context,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ListTile(
          minTileHeight: 64,
          minLeadingWidth: 48,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: const Icon(Icons.folder_off_outlined, size: 28),
          title: const Text('Unorganized / No album'),
          trailing: currentAlbumId == null
              ? Icon(
                  Icons.check,
                  color: Theme.of(context).colorScheme.primary,
                )
              : null,
          onTap: () => Navigator.pop(
            context,
            const AlbumPickerResult(albumId: null, albumName: 'Unorganized'),
          ),
        ),
        const Divider(height: 1),
        for (final VaultGroup group in groups)
          ListTile(
            minTileHeight: 64,
            minLeadingWidth: 48,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            leading: const Icon(Icons.folder_outlined, size: 28),
            title: Text(
              group.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('${group.itemCount} item(s)'),
            trailing: currentAlbumId == group.id
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () => Navigator.pop(
              context,
              AlbumPickerResult(albumId: group.id, albumName: group.name),
            ),
          ),
        const Divider(height: 1),
        ListTile(
          minTileHeight: 64,
          minLeadingWidth: 48,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: const Icon(Icons.create_new_folder_outlined, size: 28),
          title: const Text('Create new album'),
          onTap: () async {
            final name = await showVaultInputSheet(
              context: context,
              title: 'New album',
              label: 'Album name',
              hintText: 'e.g. Family',
              confirmLabel: 'Create',
            );
            if (name == null || !context.mounted) return;
            final created = await GroupService.instance.createGroup(
              userId: userId,
              name: name,
            );
            if (!context.mounted) return;
            Navigator.pop(
              context,
              AlbumPickerResult(albumId: created.id, albumName: created.name),
            );
          },
        ),
        const SizedBox(height: 12),
      ],
    ),
  );
}
