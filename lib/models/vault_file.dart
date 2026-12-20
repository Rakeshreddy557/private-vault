import 'dart:typed_data';

enum VaultFileType { image, video, pdf, text, other }

class VaultFile {
  const VaultFile({
    required this.id,
    required this.name,
    required this.folder,
    required this.mimeType,
    required this.size,
    required this.createdAt,
    required this.type,
    this.thumbnail,
    this.thumbnailCipher,
    this.duration,
    this.pageCount,
    this.groupId,
  });

  final String id;
  final String name;
  final String folder;
  final String mimeType;
  final int size;
  final DateTime createdAt;
  final VaultFileType type;
  final Uint8List? thumbnail;
  final Uint8List? thumbnailCipher;
  final Duration? duration;
  final int? pageCount;
  final String? groupId;
}
