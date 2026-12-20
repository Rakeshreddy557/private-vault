import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:video_player/video_player.dart';

import '../models/vault_file.dart';
import '../services/auth_service.dart';
import '../services/file_io.dart';
import '../services/group_service.dart';
import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../widgets/album_picker_sheet.dart';

class FileViewerScreen extends StatefulWidget {
  const FileViewerScreen({required this.file, super.key});

  final VaultFile file;

  @override
  State<FileViewerScreen> createState() => _FileViewerScreenState();
}

class _FileViewerScreenState extends State<FileViewerScreen> {
  Uint8List? _bytes;
  String? _error;
  String? _previewError;
  bool _loading = true;
  bool _sharing = false;
  VideoPlayerController? _videoController;
  TempShareFile? _videoTemp;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bytes = await StorageService.instance.readFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: widget.file.id,
        key: AuthService.instance.encryptionKey,
      );
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
      if (widget.file.type == VaultFileType.video) {
        await _prepareVideo(bytes);
      }
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'This file could not be decrypted or is no longer available.';
        _loading = false;
      });
    }
  }

  Future<void> _prepareVideo(Uint8List bytes) async {
    if (kIsWeb) {
      if (mounted) {
        setState(() {
          _previewError =
              'Video preview is not available on web. You can share/download the file.';
        });
      }
      return;
    }
    TempShareFile? temp;
    VideoPlayerController? controller;
    try {
      temp =
          await createTempShareFile(bytes: bytes, fileName: widget.file.name);
      final videoController = VideoPlayerController.networkUrl(
        Uri.file(temp.path),
      );
      controller = videoController;
      await videoController.initialize();
      if (!mounted) {
        await videoController.dispose();
        await eraseTempFile(temp);
        return;
      }
      setState(() {
        _videoTemp = temp;
        _videoController = videoController;
      });
    } on Object {
      try {
        await controller?.dispose();
      } finally {
        if (temp != null) await eraseTempFile(temp);
      }
      if (mounted) {
        setState(() {
          _previewError =
              'Video preview failed. You can still share this file.';
        });
      }
    }
  }

  @override
  void dispose() {
    final controller = _videoController;
    final temp = _videoTemp;
    if (controller != null) {
      unawaited(() async {
        try {
          await controller.dispose();
        } finally {
          if (temp != null) await eraseTempFile(temp);
        }
      }());
    }
    super.dispose();
  }

  Future<void> _share() async {
    final bytes = _bytes;
    if (bytes == null) return;
    setState(() => _sharing = true);
    try {
      await ShareService.instance.shareBytes(
        bytes: bytes,
        fileName: widget.file.name,
        mimeType: widget.file.mimeType,
      );
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Sharing failed. The temporary decrypted copy was removed.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _moveToAlbum() async {
    final result = await showAlbumPickerSheet(context,
        currentAlbumId: widget.file.groupId, title: 'Move to album');
    if (result == null || !mounted) return;
    if (widget.file.groupId == result.albumId) return;
    try {
      await GroupService.instance.moveFileToAlbum(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: widget.file.id,
        targetAlbumId: result.albumId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Moved to ${result.albumName ?? 'album'}')));
      Navigator.of(context).pop(true);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not move this file.')));
    }
  }

  Widget _preview() {
    final bytes = _bytes!;
    if (widget.file.type == VaultFileType.image) {
      return InteractiveViewer(
        child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
      );
    }
    if (widget.file.type == VaultFileType.text) {
      try {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SelectableText(utf8.decode(bytes)),
        );
      } on FormatException {
        return _unsupportedPreview();
      }
    }
    if (widget.file.type == VaultFileType.pdf) {
      return PdfViewer.data(bytes, sourceName: widget.file.id);
    }
    if (widget.file.type == VaultFileType.video) {
      final controller = _videoController;
      if (_previewError != null) {
        return Center(child: Text(_previewError!, textAlign: TextAlign.center));
      }
      if (controller == null || !controller.value.isInitialized) {
        return const Center(child: CircularProgressIndicator());
      }
      return Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: controller.value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            ),
          ),
          VideoProgressIndicator(controller, allowScrubbing: true),
          IconButton(
            tooltip: controller.value.isPlaying ? 'Pause' : 'Play',
            icon: Icon(
              controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
              size: 36,
            ),
            onPressed: () => setState(() {
              controller.value.isPlaying
                  ? controller.pause()
                  : controller.play();
            }),
          ),
        ],
      );
    }
    return _unsupportedPreview();
  }

  Widget _unsupportedPreview() => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insert_drive_file_outlined, size: 72),
              SizedBox(height: 12),
              Text('Preview is not available for this file type.'),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            widget.file.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: 'Move to album',
              onPressed: _loading ? null : _moveToAlbum,
              icon: const Icon(Icons.drive_file_move_outlined),
            ),
            IconButton(
              tooltip: 'Share',
              onPressed: _bytes == null || _sharing ? null : _share,
              icon: _sharing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
                    )
                  : _preview(),
        ),
      );
}
