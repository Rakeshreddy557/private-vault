import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/vault_file.dart';
import '../models/view_options.dart';
import '../services/file_preview_service.dart';

class FileThumbnail extends StatefulWidget {
  const FileThumbnail({
    required this.file,
    this.size = 48,
    this.showBadge = true,
    this.expand = false,
    this.darkFallback = false,
    this.showFallbackName = false,
    super.key,
  });

  final VaultFile file;
  final double size;
  final bool showBadge;
  final bool expand;
  final bool darkFallback;
  final bool showFallbackName;

  @override
  State<FileThumbnail> createState() => _FileThumbnailState();
}

class _FileThumbnailState extends State<FileThumbnail> {
  Future<Uint8List?>? _thumbnail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FileThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.id != widget.file.id) _load();
  }

  void _load() {
    final file = widget.file;
    _thumbnail = (file.type == VaultFileType.image ||
            file.type == VaultFileType.video)
        ? FilePreviewService.instance.thumbnail(file)
        : null;
  }

  IconData get _icon => switch (widget.file.type) {
        VaultFileType.image => Icons.image_outlined,
        VaultFileType.video => Icons.video_file_outlined,
        VaultFileType.pdf => Icons.picture_as_pdf_outlined,
        VaultFileType.text => Icons.description_outlined,
        VaultFileType.other => Icons.insert_drive_file_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final content = Stack(
      fit: StackFit.expand,
      children: [
        _content(),
        if (widget.file.type == VaultFileType.video)
          Center(
            child: CircleAvatar(
              backgroundColor: Colors.black54,
              child: Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: widget.expand ? 36 : widget.size * 0.32,
              ),
            ),
          ),
        if (widget.showBadge)
          FileTypeBadge(file: widget.file, inset: widget.expand ? 8 : 2),
      ],
    );
    return widget.expand
        ? SizedBox.expand(child: content)
        : SizedBox(width: widget.size, height: widget.size, child: content);
  }

  Widget _content() {
    final future = _thumbnail;
    if (future == null) return _iconWidget();
    return FutureBuilder<Uint8List?>(
      future: future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return _iconWidget();
        return ClipRRect(
          borderRadius: widget.expand
              ? BorderRadius.zero
              : BorderRadius.circular(8),
          child: Image.memory(
            bytes,
            width: widget.expand ? double.infinity : widget.size,
            height: widget.expand ? double.infinity : widget.size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _iconWidget(),
          ),
        );
      },
    );
  }

  Widget _iconWidget() {
    final background = widget.darkFallback
        ? const Color(0xFF242424)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    final foreground = widget.darkFallback
        ? Colors.white70
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final icon = Icon(
      _icon,
      size: widget.expand ? 44 : widget.size * 0.5,
      color: foreground,
    );
    if (widget.expand && widget.showFallbackName) {
      return Container(
        width: double.infinity,
        height: double.infinity,
        color: background,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                widget.file.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: foreground, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      width: widget.expand ? double.infinity : widget.size,
      height: widget.expand ? double.infinity : widget.size,
      decoration: BoxDecoration(
        color: background,
        borderRadius:
            widget.expand ? null : BorderRadius.circular(8),
      ),
      child: Center(child: icon),
    );
  }
}

class FileTypeBadge extends StatelessWidget {
  const FileTypeBadge({
    required this.file,
    this.inset = 2,
    super.key,
  });

  final VaultFile file;
  final double inset;

  @override
  Widget build(BuildContext context) => Positioned(
        right: inset,
        bottom: inset,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            formatFileBadge(file),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
}

class FileTextPreview extends StatefulWidget {
  const FileTextPreview({
    required this.file,
    this.maxLines = 2,
    this.color,
    super.key,
  });

  final VaultFile file;
  final int maxLines;
  final Color? color;

  @override
  State<FileTextPreview> createState() => _FileTextPreviewState();
}

class _FileTextPreviewState extends State<FileTextPreview> {
  Future<String?>? _preview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FileTextPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.id != widget.file.id) _load();
  }

  void _load() {
    _preview = widget.file.type == VaultFileType.text
        ? FilePreviewService.instance.textPreview(widget.file)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final future = _preview;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: future,
      builder: (context, snapshot) {
        final text = snapshot.data?.trim() ?? '';
        if (text.isEmpty) return const SizedBox.shrink();
        return Text(
          text.replaceAll('\n', ' '),
          maxLines: widget.maxLines,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: widget.color,
              ),
        );
      },
    );
  }
}
