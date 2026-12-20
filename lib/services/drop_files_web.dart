import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'drop_files.dart';

void Function(List<DroppedFile>)? _onDrop;
void Function()? _onEnter;
void Function()? _onLeave;
StreamSubscription<web.MouseEvent>? _dragEnterSub;
StreamSubscription<web.MouseEvent>? _dragOverSub;
StreamSubscription<web.MouseEvent>? _dragLeaveSub;
StreamSubscription<web.MouseEvent>? _dropSub;

void listenForWebFileDrops({
  required void Function(List<DroppedFile> files) onDrop,
  required void Function() onEnter,
  required void Function() onLeave,
}) {
  stopWebFileDropListener();
  final body = web.document.body;
  if (body == null) return;
  _onDrop = onDrop;
  _onEnter = onEnter;
  _onLeave = onLeave;
  _dragEnterSub = body.onDragEnter.listen(_handleDragEnter);
  _dragOverSub = body.onDragOver.listen(_handleDragOver);
  _dragLeaveSub = body.onDragLeave.listen(_handleDragLeave);
  _dropSub = body.onDrop.listen(_handleDrop);
}

void stopWebFileDropListener() {
  _dragEnterSub?.cancel();
  _dragOverSub?.cancel();
  _dragLeaveSub?.cancel();
  _dropSub?.cancel();
  _dragEnterSub = null;
  _dragOverSub = null;
  _dragLeaveSub = null;
  _dropSub = null;
  _onDrop = null;
  _onEnter = null;
  _onLeave = null;
}

void _handleDragEnter(web.MouseEvent event) {
  if (!_hasFiles(event)) return;
  _prevent(event);
  _onEnter?.call();
}

void _handleDragOver(web.MouseEvent event) {
  if (!_hasFiles(event)) return;
  _prevent(event);
  final transfer = _transferOf(event);
  if (transfer != null) transfer.dropEffect = 'copy';
}

void _handleDragLeave(web.MouseEvent event) {
  if (!_hasFiles(event)) return;
  _onLeave?.call();
}

void _handleDrop(web.MouseEvent event) async {
  if (!_hasFiles(event)) return;
  _prevent(event);
  _onLeave?.call();
  final callback = _onDrop;
  final transfer = _transferOf(event);
  if (callback == null || transfer == null) return;
  final dropped = <DroppedFile>[];
  final files = transfer.files;
  for (var i = 0; i < files.length; i++) {
    final file = files.item(i);
    if (file == null) continue;
    final bytes = await _readBytes(file);
    if (bytes.isEmpty) continue;
    dropped.add(
      DroppedFile(
        name: file.name,
        bytes: bytes,
        mimeType: file.type,
      ),
    );
  }
  if (dropped.isNotEmpty) callback(dropped);
}

bool _hasFiles(web.MouseEvent event) {
  final transfer = _transferOf(event);
  if (transfer == null) return false;
  return transfer.types.toDart.any((type) => type.toDart == 'Files');
}

web.DataTransfer? _transferOf(web.MouseEvent event) {
  return (event as web.DragEvent).dataTransfer;
}

void _prevent(web.Event event) {
  event.preventDefault();
  event.stopPropagation();
}

Future<List<int>> _readBytes(web.File file) async {
  final buffer = await file.arrayBuffer().toDart;
  return Uint8List.view(buffer.toDart);
}
