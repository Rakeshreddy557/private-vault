import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/vault_file.dart';
import 'auth_service.dart';
import 'encryption_service.dart';
import 'storage_service.dart';

class FilePreviewService {
  FilePreviewService._();
  static final instance = FilePreviewService._();

  static const _maxThumbnailCache = 24;
  static const _maxTextCache = 40;

  final LinkedHashMap<String, Uint8List> _thumbnails =
      LinkedHashMap<String, Uint8List>();
  final LinkedHashMap<String, String> _textPreviews =
      LinkedHashMap<String, String>();
  final Map<String, Future<Uint8List?>> _thumbnailRequests =
      <String, Future<Uint8List?>>{};
  final Map<String, Future<String?>> _textRequests =
      <String, Future<String?>>{};

  Future<Uint8List?> thumbnail(VaultFile file) {
    final cached = _thumbnails[file.id];
    if (cached != null) {
      _thumbnails.remove(file.id);
      _thumbnails[file.id] = cached;
      return Future<Uint8List?>.value(cached);
    }
    final pending = _thumbnailRequests[file.id];
    if (pending != null) return pending;
    final request = _buildThumbnail(file).whenComplete(
      () => _thumbnailRequests.remove(file.id),
    );
    _thumbnailRequests[file.id] = request;
    return request;
  }

  Future<String?> textPreview(VaultFile file) {
    final cached = _textPreviews[file.id];
    if (cached != null) {
      _textPreviews.remove(file.id);
      _textPreviews[file.id] = cached;
      return Future<String?>.value(cached);
    }
    final pending = _textRequests[file.id];
    if (pending != null) return pending;
    final request = _buildTextPreview(file).whenComplete(
      () => _textRequests.remove(file.id),
    );
    _textRequests[file.id] = request;
    return request;
  }

  void clear() {
    _thumbnails.clear();
    _textPreviews.clear();
    _thumbnailRequests.clear();
    _textRequests.clear();
  }

  Future<Uint8List?> _buildThumbnail(VaultFile file) async {
    if (file.type != VaultFileType.image && file.type != VaultFileType.video) {
      return null;
    }
    try {
      Uint8List? source = file.thumbnail;
      if (source == null && file.thumbnailCipher != null) {
        source = await EncryptionService.instance.decrypt(
          file.thumbnailCipher!,
          AuthService.instance.encryptionKey,
        );
      }
      if (source == null && file.type == VaultFileType.image) {
        source = await _readDecrypted(file);
      }
      if (source == null || source.isEmpty) return null;
      final thumbnail = await _resize(source);
      _cacheThumbnail(file.id, thumbnail);
      return thumbnail;
    } on Object {
      return null;
    }
  }

  Future<String?> _buildTextPreview(VaultFile file) async {
    if (file.type != VaultFileType.text) return null;
    try {
      final bytes = await _readDecrypted(file);
      final text = utf8.decode(bytes, allowMalformed: true);
      final lines = text.replaceAll('\r\n', '\n').split('\n');
      final preview = lines.take(2).join('\n').trim();
      _cacheTextPreview(file.id, preview);
      return preview;
    } on Object {
      return null;
    }
  }

  Future<Uint8List> _readDecrypted(VaultFile file) {
    return StorageService.instance.readFile(
      userId: AuthService.instance.currentUser.vaultId,
      fileId: file.id,
      key: AuthService.instance.encryptionKey,
    );
  }

  Future<Uint8List> _resize(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 320);
    final frame = await codec.getNextFrame();
    try {
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) return bytes;
      return Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  }

  void _cacheThumbnail(String id, Uint8List bytes) {
    _thumbnails.remove(id);
    _thumbnails[id] = bytes;
    while (_thumbnails.length > _maxThumbnailCache) {
      _thumbnails.remove(_thumbnails.keys.first);
    }
  }

  void _cacheTextPreview(String id, String preview) {
    _textPreviews.remove(id);
    _textPreviews[id] = preview;
    while (_textPreviews.length > _maxTextCache) {
      _textPreviews.remove(_textPreviews.keys.first);
    }
  }
}
