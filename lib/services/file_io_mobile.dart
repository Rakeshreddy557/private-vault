import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_io.dart';

class _MobileVaultBlobStore implements VaultBlobStore {
  Directory? _dir;

  @override
  Future<void> init() async {
    if (_dir != null) return;
    _dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'vault'),
    );
    await _dir!.create(recursive: true);
  }

  File _file(String name) => File(p.join(_dir!.path, name));

  @override
  Future<void> write(String blobName, Uint8List bytes) async {
    await _file(blobName).writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List> read(String blobName) async =>
      Uint8List.fromList(await _file(blobName).readAsBytes());

  @override
  Future<void> copy(String fromBlobName, String toBlobName) async {
    await _file(fromBlobName).copy(_file(toBlobName).path);
  }

  @override
  Future<void> delete(String blobName) async {
    final file = _file(blobName);
    if (!await file.exists()) return;
    final length = await file.length();
    if (length > 0) {
      await file.writeAsBytes(Uint8List(length), flush: true);
    }
    await file.delete();
  }

  @override
  Future<bool> exists(String blobName) => _file(blobName).exists();
}

VaultBlobStore createVaultBlobStore() => _MobileVaultBlobStore();

Future<TempShareFile> createTempShareFile({
  required Uint8List bytes,
  required String fileName,
}) async {
  final temporaryDirectory = await getTemporaryDirectory();
  final safeName =
      p.basename(fileName).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  final file = File(p.join(
    temporaryDirectory.path,
    'vault_share_${DateTime.now().microsecondsSinceEpoch}_$safeName',
  ));
  await file.writeAsBytes(bytes, flush: true);
  return TempShareFile(path: file.path);
}

Future<void> eraseTempFile(TempShareFile file) async {
  final f = File(file.path);
  if (!await f.exists()) return;
  final length = await f.length();
  if (length > 0) {
    final random = Random.secure();
    await f.writeAsBytes(
      Uint8List.fromList(
          List<int>.generate(length, (_) => random.nextInt(256))),
      flush: true,
    );
  }
  await f.delete();
}

Future<Uint8List?> readPickedPath(String path) async =>
    Uint8List.fromList(await File(path).readAsBytes());

Future<void> erasePickedPath(String path) async {
  final file = File(path);
  if (!await file.exists()) return;
  final length = await file.length();
  if (length > 0) {
    await file.writeAsBytes(Uint8List(length), flush: true);
  }
  await file.delete();
}
