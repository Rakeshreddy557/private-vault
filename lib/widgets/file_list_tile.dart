import 'package:material_ui/material_ui.dart';

import '../models/vault_file.dart';
import '../models/view_options.dart';
import 'file_thumbnail.dart';

class FileListTile extends StatelessWidget {
  const FileListTile({
    required this.file,
    required this.showDetails,
    required this.selectionMode,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    super.key,
  });

  final VaultFile file;
  final bool showDetails;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final thumbnail = FileThumbnail(file: file, size: 48);
    Widget leading = thumbnail;
    if (selectionMode) {
      leading = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 40,
            height: 48,
            child: Checkbox(value: selected, onChanged: (_) => onTap()),
          ),
          thumbnail,
        ],
      );
    }
    final subtitle = showDetails
        ? '${file.type.label} · ${formatFileSize(file.size)} · ${formatFileDate(file.createdAt)}'
        : file.type.label;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minTileHeight: 72,
        leading: leading,
        title: Text(
          file.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (file.type == VaultFileType.text)
              FileTextPreview(file: file, maxLines: 2),
          ],
        ),
        selected: selected,
        selectedTileColor: Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: 0.35),
        onTap: onTap,
        onLongPress: onLongPress,
        trailing: selectionMode
            ? selected
                ? const Icon(Icons.check_circle)
                : null
            : IconButton(
                icon: const Icon(Icons.more_vert),
                tooltip: 'File actions',
                onPressed: onMore,
              ),
      ),
    );
  }
}
