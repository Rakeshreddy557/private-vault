import 'drop_files.dart';

void listenForWebFileDrops({
  required void Function(List<DroppedFile> files) onDrop,
  required void Function() onEnter,
  required void Function() onLeave,
}) {}

void stopWebFileDropListener() {}
