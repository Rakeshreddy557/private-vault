import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'file_io.dart';

class _WebVaultBlobStore implements VaultBlobStore {
  static const _prefix = 'vault.blob.';

  @override
  Future<void> init() async {}

  String _key(String name) => '$_prefix$name';

  @override
  Future<void> write(String blobName, Uint8List bytes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(blobName), base64Encode(bytes));
  }

  @override
  Future<Uint8List> read(String blobName) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_key(blobName));
    if (value == null) throw StateError('Encrypted blob not found.');
    return Uint8List.fromList(base64Decode(value));
  }

  @override
  Future<void> copy(String fromBlobName, String toBlobName) async {
    final bytes = await read(fromBlobName);
    await write(toBlobName, bytes);
  }

  @override
  Future<void> delete(String blobName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(blobName));
  }

  @override
  Future<bool> exists(String blobName) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_key(blobName));
  }
}

VaultBlobStore createVaultBlobStore() => _WebVaultBlobStore();

Future<TempShareFile> createTempShareFile({
  required Uint8List bytes,
  required String fileName,
}) async {
  final safeName =
      p.basename(fileName).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  return TempShareFile(path: safeName, bytes: Uint8List.fromList(bytes));
}

Future<void> eraseTempFile(TempShareFile file) async {}

Future<Uint8List?> readPickedPath(String path) async => null;

Future<void> erasePickedPath(String path) async {}
