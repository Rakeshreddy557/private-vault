import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'file_io.dart';

class ShareService {
  ShareService._();
  static final instance = ShareService._();

  Future<void> shareBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    if (kIsWeb) {
      await Share.shareXFiles(
        [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
        subject: fileName,
      );
      return;
    }
    final file = await createTempShareFile(bytes: bytes, fileName: fileName);
    try {
      await Share.shareXFiles(
        [XFile(file.path, mimeType: mimeType)],
        subject: fileName,
      );
    } finally {
      await eraseTempFile(file);
    }
  }

  Future<void> shareMultiple({
    required List<({Uint8List bytes, String fileName, String mimeType})> items,
  }) async {
    if (items.isEmpty) return;
    if (kIsWeb) {
      await Share.shareXFiles(
        items
            .map((e) => XFile.fromData(e.bytes, name: e.fileName, mimeType: e.mimeType))
            .toList(),
      );
      return;
    }
    final temps = <TempShareFile>[];
    try {
      for (final item in items) {
        temps.add(await createTempShareFile(bytes: item.bytes, fileName: item.fileName));
      }
      await Share.shareXFiles(
        [
          for (var i = 0; i < items.length; i++)
            XFile(temps[i].path, mimeType: items[i].mimeType, name: items[i].fileName),
        ],
      );
    } finally {
      for (final t in temps) {
        await eraseTempFile(t);
      }
    }
  }
}
