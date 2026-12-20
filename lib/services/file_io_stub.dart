import 'dart:typed_data';

import 'file_io.dart';

VaultBlobStore createVaultBlobStore() =>
    throw UnsupportedError('No file IO implementation available.');

Future<TempShareFile> createTempShareFile({
  required Uint8List bytes,
  required String fileName,
}) =>
    throw UnsupportedError('No file IO implementation available.');

Future<void> eraseTempFile(TempShareFile file) async {}

Future<Uint8List?> readPickedPath(String path) async => null;

Future<void> erasePickedPath(String path) async {}
