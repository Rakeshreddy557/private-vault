import 'dart:typed_data';

import 'file_io_stub.dart'
    if (dart.library.io) 'file_io_mobile.dart'
    if (dart.library.html) 'file_io_web.dart' as impl;

abstract class VaultBlobStore {
  Future<void> init();
  Future<void> write(String blobName, Uint8List bytes);
  Future<Uint8List> read(String blobName);
  Future<void> copy(String fromBlobName, String toBlobName);
  Future<void> delete(String blobName);
  Future<bool> exists(String blobName);
}

VaultBlobStore createVaultBlobStore() => impl.createVaultBlobStore();

class TempShareFile {
  const TempShareFile({required this.path, this.bytes});
  final String path;
  final Uint8List? bytes;
}

Future<TempShareFile> createTempShareFile({
  required Uint8List bytes,
  required String fileName,
}) =>
    impl.createTempShareFile(bytes: bytes, fileName: fileName);

Future<void> eraseTempFile(TempShareFile file) => impl.eraseTempFile(file);

Future<Uint8List?> readPickedPath(String path) => impl.readPickedPath(path);

Future<void> erasePickedPath(String path) => impl.erasePickedPath(path);
