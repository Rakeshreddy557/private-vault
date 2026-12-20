import 'package:material_ui/material_ui.dart';

import '../models/vault_file.dart';
import '../models/view_options.dart';
import 'file_thumbnail.dart';

class FileGridTile extends StatelessWidget {
  const FileGridTile({
    required this.file,
    required this.showDetails,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    super.key,
  });

  final VaultFile file;
  final bool showDetails;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final isMedia =
        file.type == VaultFileType.image || file.type == VaultFileType.video;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.all(6),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              border:
                  selected ? Border.all(color: color.primary, width: 3) : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FileThumbnail(
                  file: file,
                  expand: true,
                  showBadge: false,
                  darkFallback: true,
                  showFallbackName: !isMedia,
                ),
                if (isMedia)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 20, 58, 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.78),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (showDetails)
                            Text(
                              '${formatFileSize(file.size)} · ${formatFileDate(file.createdAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (file.type == VaultFileType.text)
                  Positioned(
                    left: 8,
                    right: 58,
                    bottom: 34,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: FileTextPreview(
                        file: file,
                        maxLines: 2,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                FileTypeBadge(file: file, inset: 8),
                if (!selected)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Tooltip(
                      message: 'More actions',
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: onMore,
                          borderRadius: BorderRadius.circular(20),
                          child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(
                              Icons.more_vert,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (selected)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: CircleAvatar(
                      backgroundColor: color.primary,
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
