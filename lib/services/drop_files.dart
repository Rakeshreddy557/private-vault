import 'drop_files_stub.dart'
    if (dart.library.html) 'drop_files_web.dart' as impl;

class DroppedFile {
  const DroppedFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final List<int> bytes;
  final String mimeType;
}

void listenForWebFileDrops({
  required void Function(List<DroppedFile> files) onDrop,
  required void Function() onEnter,
  required void Function() onLeave,
}) {
  impl.listenForWebFileDrops(
    onDrop: onDrop,
    onEnter: onEnter,
    onLeave: onLeave,
  );
}

void stopWebFileDropListener() => impl.stopWebFileDropListener();
