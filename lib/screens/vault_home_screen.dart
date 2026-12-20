import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../models/vault_file.dart';
import '../models/vault_group.dart';
import '../models/view_options.dart';
import '../services/auth_service.dart';
import '../services/drop_files.dart';
import '../services/file_io.dart';
import '../services/file_preview_service.dart';
import '../services/group_service.dart';
import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../services/view_preferences_service.dart';
import '../utils/constants.dart';
import '../utils/haptics.dart';
import '../utils/responsive.dart';
import '../widgets/album_picker_sheet.dart';
import '../widgets/file_actions_sheet.dart';
import '../widgets/file_grid_tile.dart';
import '../widgets/file_list_tile.dart';
import '../widgets/vault_sheets.dart';
import '../widgets/vault_selection_bar.dart';
import '../widgets/view_options_sheet.dart';
import 'album_detail_screen.dart';
import 'file_viewer_screen.dart';
import 'groups_screen.dart';
import 'settings_screen.dart';

class VaultHomeScreen extends StatefulWidget {
  const VaultHomeScreen({
    required this.onLock,
    required this.onSignedOut,
    super.key,
  });

  final VoidCallback onLock;
  final VoidCallback onSignedOut;

  @override
  State<VaultHomeScreen> createState() => _VaultHomeScreenState();
}

class _VaultHomeScreenState extends State<VaultHomeScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _imagePicker = ImagePicker();
  List<VaultFile> _files = [];
  List<VaultGroup> _groups = [];
  String _selectedFolder = 'All files';
  String? _selectedGroupId;
  VaultFileTypeFilter _typeFilter = VaultFileTypeFilter.all;
  VaultViewPreferences _prefs = ViewPreferencesService.defaults;
  static const _prefsScope = 'home';
  bool _loading = true;
  bool _busy = false;
  bool _dragOver = false;
  String? _loadError;
  final Set<String> _selectedIds = {};

  bool get _selectionMode => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _search.addListener(_refresh);
    if (kIsWeb) {
      listenForWebFileDrops(
        onDrop: _handleDroppedFiles,
        onEnter: () => _setDragOver(true),
        onLeave: () => _setDragOver(false),
      );
    }
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final prefs = await ViewPreferencesService.instance.load(
      scope: _prefsScope,
    );
    if (!mounted) return;
    setState(() => _prefs = prefs);
    await _loadFiles();
  }

  @override
  void dispose() {
    if (kIsWeb) stopWebFileDropListener();
    _search
      ..removeListener(_refresh)
      ..dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      final key = AuthService.instance.encryptionKey;
      final files = await StorageService.instance.listFiles(
        userId: userId,
        key: key,
        sortBy: _prefs.sortBy,
        ascending: _prefs.sortAscending,
      );
      final groups = await GroupService.instance.listGroups(userId);
      if (!mounted) return;
      setState(() {
        _files = files;
        _groups = groups;
        _loadError = null;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Could not load vault files. Your data has not been changed.';
        _loading = false;
      });
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  List<VaultFile> get _visibleFiles {
    final query = _search.text.trim().toLowerCase();
    final files = _files.where((file) {
      final matchesName = file.name.toLowerCase().contains(query) ||
          file.type.name.contains(query) ||
          file.mimeType.toLowerCase().contains(query);
      final matchesFolder =
          _selectedFolder == 'All files' || file.folder == _selectedFolder;
      final matchesGroup =
          _selectedGroupId == null || file.groupId == _selectedGroupId;
      final matchesType = matchesVaultFileTypeFilter(file, _typeFilter);
      return matchesName && matchesFolder && matchesGroup && matchesType;
    }).toList();
    return sortVaultFiles(files, _prefs.sortBy, _prefs.sortAscending);
  }

  Future<void> _toggleViewMode() async {
    final next = _prefs.viewMode == VaultViewMode.grid
        ? VaultViewMode.list
        : VaultViewMode.grid;
    await ViewPreferencesService.instance.setViewMode(next);
    if (!mounted) return;
    setState(() => _prefs = _prefs.copyWith(viewMode: next));
  }

  Future<void> _openViewOptions() async {
    final updated = await showViewOptionsSheet(
      context,
      initial: _prefs,
      scope: _prefsScope,
    );
    if (!mounted) return;
    final next = updated ??
        await ViewPreferencesService.instance.load(scope: _prefsScope);
    if (next != _prefs) setState(() => _prefs = next);
  }

  int _gridColumns(double width) => VaultResponsive.gridColumns(
        _prefs.gridSize,
        width,
      );

  List<String> get _folders {
    final folders = _files.map((file) => file.folder).toSet().toList()..sort();
    return ['All files', ...folders];
  }

  void _toggleSelection(String id) {
    vaultSelectionClick();
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _startSelection(String id) {
    vaultMediumImpact();
    setState(() => _selectedIds.add(id));
  }

  void _clearSelection() {
    vaultSelectionClick();
    setState(_selectedIds.clear);
  }

  void _selectAllVisible() {
    vaultMediumImpact();
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(_visibleFiles.map((file) => file.id));
    });
  }

  void _focusSearch() {
    _searchFocus.requestFocus();
  }

  Future<void> _chooseImport() async {
    await showVaultActionsSheet(
      context: context,
      title: 'Add to vault',
      actions: [
        if (!kIsWeb)
          VaultSheetAction(
            icon: Icons.camera_alt_outlined,
            label: 'Take Photo',
            subtitle: 'Capture a new photo with your camera',
            onTap: () => unawaited(_importImage(ImageSource.camera)),
          ),
        VaultSheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Pick Photo',
          subtitle: 'Choose an image from your gallery',
          onTap: () => unawaited(_importImage(ImageSource.gallery)),
        ),
        VaultSheetAction(
          icon: Icons.video_library_outlined,
          label: 'Pick Video',
          subtitle: 'Choose a video from your device',
          onTap: () => unawaited(_importFile(type: FileType.video)),
        ),
        VaultSheetAction(
          icon: Icons.picture_as_pdf_outlined,
          label: 'Pick PDF',
          subtitle: 'Choose a PDF document',
          onTap: () => unawaited(_importPdf()),
        ),
        VaultSheetAction(
          icon: Icons.folder_open,
          label: 'Pick Any File',
          subtitle: 'Browse all files on your device',
          onTap: () => unawaited(_importFile()),
        ),
        VaultSheetAction(
          icon: Icons.note_add_outlined,
          label: 'New Text Note',
          subtitle: 'Write and encrypt a plain-text note',
          onTap: () => unawaited(_createNote()),
        ),
      ],
    );
  }

  Future<void> _createNote() async {
    final title = TextEditingController();
    final content = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showVaultSheet<({String title, String content})>(
      context: context,
      child: Form(
        key: formKey,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'New encrypted note',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: title,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Note title'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a title'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: content,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () {
                        if (formKey.currentState?.validate() ?? false) {
                          Navigator.pop(
                            context,
                            (
                              title: title.text.trim(),
                              content: content.text,
                            ),
                          );
                        }
                      },
                      child: const Text('Save note'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    title.dispose();
    content.dispose();
    if (result == null) return;
    await _savePickedFile(
      bytes: Uint8List.fromList(utf8.encode(result.content)),
      name: '${result.title}.txt',
      mimeType: 'text/plain',
    );
  }

  Future<void> _importFile({
    FileType type = FileType.any,
    List<String>? allowedExtensions,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: type,
      allowedExtensions: allowedExtensions,
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return;
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null && !kIsWeb) {
      bytes = await readPickedPath(file.path!);
    }
    if (bytes == null) {
      _showMessage('Could not read the selected file.');
      return;
    }
    await _savePickedFile(
      bytes: bytes,
      name: file.name,
      mimeType: _mimeType(file.extension),
    );
  }

  Future<void> _importPdf() async {
    await _importFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
  }

  Future<void> _importImage(ImageSource source) async {
    if (kIsWeb && source == ImageSource.camera) return;
    final image = await _imagePicker.pickImage(
      source: source,
      imageQuality: 100,
    );
    if (image == null) return;
    try {
      final bytes = await image.readAsBytes();
      final name = image.name.isNotEmpty ? image.name : p.basename(image.path);
      final extension = p.extension(name).replaceFirst('.', '');
      await _savePickedFile(
        bytes: bytes,
        name: name,
        mimeType: _mimeType(extension),
      );
    } finally {
      if (!kIsWeb && image.path.isNotEmpty) {
        await erasePickedPath(image.path);
      }
    }
  }

  Future<String?> _askForGroup() async {
    final result = await showAlbumPickerSheet(
      context,
      title: 'Add to album (optional)',
    );
    if (!mounted) return null;
    return result?.albumId;
  }

  Future<void> _savePickedFile({
    required Uint8List bytes,
    required String name,
    required String mimeType,
  }) async {
    if (bytes.length > VaultConstants.maxFileSizeBytes) {
      _showMessage('Files must be 128 MB or smaller.');
      return;
    }
    final folder = await _askForFolder(initialValue: 'General');
    if (folder == null) return;
    final groupChoice = await _askForGroup();
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await StorageService.instance.saveFile(
        userId: AuthService.instance.currentUser.vaultId,
        bytes: bytes,
        name: name,
        mimeType: mimeType,
        folder: folder,
        key: AuthService.instance.encryptionKey,
        groupId: (groupChoice != null && groupChoice.isNotEmpty)
            ? groupChoice
            : null,
      );
      await _loadFiles();
      _showMessage('File encrypted and added to your vault.');
    } on Object {
      _showMessage(
          'Could not encrypt or save this file. The vault was not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setDragOver(bool value) {
    if (!mounted || _dragOver == value) return;
    setState(() => _dragOver = value);
  }

  Future<void> _handleDroppedFiles(List<DroppedFile> dropped) async {
    if (_busy || dropped.isEmpty || !mounted) return;
    await _saveDroppedFiles(dropped);
  }

  Future<void> _saveDroppedFiles(List<DroppedFile> dropped) async {
    final accepted = <DroppedFile>[];
    var skipped = 0;
    for (final file in dropped) {
      if (file.bytes.isEmpty ||
          file.bytes.length > VaultConstants.maxFileSizeBytes) {
        skipped++;
        continue;
      }
      accepted.add(file);
    }
    if (accepted.isEmpty) {
      _showMessage('No files were added. Files must be 128 MB or smaller.');
      return;
    }
    final folder = await _askForFolder(initialValue: 'General');
    if (folder == null) return;
    final groupChoice = await _askForGroup();
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final groupId =
          (groupChoice != null && groupChoice.isNotEmpty) ? groupChoice : null;
      for (final file in accepted) {
        final extension =
            p.extension(file.name).replaceFirst('.', '').toLowerCase();
        await StorageService.instance.saveFile(
          userId: AuthService.instance.currentUser.vaultId,
          bytes: Uint8List.fromList(file.bytes),
          name: file.name,
          mimeType:
              file.mimeType.isEmpty ? _mimeType(extension) : file.mimeType,
          folder: folder,
          key: AuthService.instance.encryptionKey,
          groupId: groupId,
        );
      }
      await _loadFiles();
      final suffix = skipped == 0
          ? ''
          : ' Skipped $skipped file${skipped == 1 ? '' : 's'} over 128 MB.';
      _showMessage(
        'Added ${accepted.length} file${accepted.length == 1 ? '' : 's'} to your vault.$suffix',
      );
    } on Object {
      _showMessage(
        'Could not encrypt or save dropped files. The vault was not changed.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _mimeType(String? extension) {
    switch ((extension ?? '').toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'pdf':
        return 'application/pdf';
      case 'txt':
      case 'md':
      case 'csv':
        return 'text/plain';
      default:
        return 'application/octet-stream';
    }
  }

  Future<String?> _askForFolder({String initialValue = ''}) async {
    return showVaultInputSheet(
      context: context,
      title: 'Choose a folder',
      label: 'Folder name',
      hintText: 'General',
      initialValue: initialValue,
      emptyValue: 'General',
      confirmLabel: 'Save',
    );
  }

  Future<void> _rename(VaultFile file) async {
    final name = await showVaultInputSheet(
      context: context,
      title: 'Rename file',
      label: 'File name',
      initialValue: file.name,
      confirmLabel: 'Save',
    );
    if (name == null) return;
    try {
      await StorageService.instance.renameFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        name: name,
        key: AuthService.instance.encryptionKey,
      );
      await _loadFiles();
    } on Object {
      _showMessage('Could not rename this file.');
    }
  }

  Future<void> _move(VaultFile file) async {
    final folder = await _askForFolder(initialValue: file.folder);
    if (folder == null) return;
    try {
      await StorageService.instance.moveFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        folder: folder,
        key: AuthService.instance.encryptionKey,
      );
      await _loadFiles();
    } on Object {
      _showMessage('Could not move this file.');
    }
  }

  Future<void> _moveToAlbum(VaultFile file) async {
    final result = await showAlbumPickerSheet(
      context,
      currentAlbumId: file.groupId,
      title: 'Move ${file.name} to album',
    );
    if (result == null || !mounted) return;
    if (file.groupId == result.albumId) return;
    try {
      await GroupService.instance.moveFileToAlbum(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        targetAlbumId: result.albumId,
      );
      await _loadFiles();
      _showMessage('Moved to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not move this file.');
    }
  }

  Future<void> _shareFile(VaultFile file) async {
    setState(() => _busy = true);
    try {
      final bytes = await StorageService.instance.readFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        key: AuthService.instance.encryptionKey,
      );
      await ShareService.instance.shareBytes(
        bytes: bytes,
        fileName: file.name,
        mimeType: file.mimeType,
      );
    } on Object {
      _showMessage('Could not share this file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyFileToAlbum(VaultFile file) async {
    final result = await showAlbumPickerSheet(
      context,
      currentAlbumId: file.groupId,
      title: 'Copy ${file.name} to album',
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      final bytes = await StorageService.instance.readFile(
        userId: userId,
        fileId: file.id,
        key: AuthService.instance.encryptionKey,
      );
      final usedNames = _files.map((f) => f.name.toLowerCase()).toSet();
      await StorageService.instance.saveFile(
        userId: userId,
        bytes: bytes,
        name: _nextCopyName(file.name, usedNames),
        mimeType: file.mimeType,
        folder: file.folder,
        key: AuthService.instance.encryptionKey,
        groupId: result.albumId,
      );
      await _loadFiles();
      _showMessage('Copied to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not copy this file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _nextCopyName(String name, Set<String> usedNames) {
    final extension = p.extension(name);
    final base = p.basenameWithoutExtension(name);
    var candidate = name;
    var index = 1;
    while (usedNames.contains(candidate.toLowerCase())) {
      candidate = '$base copy $index$extension';
      index++;
    }
    usedNames.add(candidate.toLowerCase());
    return candidate;
  }

  Future<void> _showFileInfo(VaultFile file) async {
    final albumName = _groups
        .where((group) => group.id == file.groupId)
        .map((group) => group.name)
        .firstOrNull;
    await showVaultInfoSheet(
      context: context,
      title: file.name,
      rows: {
        'Type': file.type.label,
        'Size': formatFileSize(file.size),
        'Added': formatFileDate(file.createdAt),
        'Folder': file.folder,
        'Album': albumName ?? 'Unorganized',
        'Encryption': 'AES, encrypted on this device',
      },
    );
  }

  Future<void> _showFileActions(VaultFile file) async {
    vaultMediumImpact();
    await showVaultFileActionsSheet(
      context: context,
      file: file,
      actions: VaultFileActions(
        onOpen: () => _openFile(file),
        onShare: () => unawaited(_shareFile(file)),
        onMove: () => unawaited(_moveToAlbum(file)),
        onCopy: () => unawaited(_copyFileToAlbum(file)),
        onRename: () => unawaited(_rename(file)),
        onInfo: () => unawaited(_showFileInfo(file)),
        onDelete: () => unawaited(_delete(file)),
        extraActions: [
          VaultSheetAction(
            icon: Icons.folder_outlined,
            label: 'Move to folder',
            onTap: () => unawaited(_move(file)),
          ),
        ],
      ),
    );
  }

  void _openFile(VaultFile file) {
    if (_selectionMode) return;
    unawaited(
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute<void>(
                builder: (_) => FileViewerScreen(file: file)),
          )
          .then((_) => _loadFiles()),
    );
  }

  Future<void> _delete(VaultFile file) async {
    final confirmed = await showVaultConfirmSheet(
      context: context,
      title: 'Delete file?',
      message: '"${file.name}" will be removed from this device.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true) return;
    try {
      await StorageService.instance.deleteFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
      );
      await _loadFiles();
    } on Object {
      _showMessage('Could not delete this file.');
    }
  }

  Future<void> _shareSelected() async {
    final selected = _files.where((f) => _selectedIds.contains(f.id)).toList();
    if (selected.isEmpty) return;
    setState(() => _busy = true);
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      final key = AuthService.instance.encryptionKey;
      final items = <({Uint8List bytes, String fileName, String mimeType})>[];
      for (final f in selected) {
        final bytes = await StorageService.instance.readFile(
          userId: userId,
          fileId: f.id,
          key: key,
        );
        items.add((bytes: bytes, fileName: f.name, mimeType: f.mimeType));
      }
      await ShareService.instance.shareMultiple(items: items);
    } on Object {
      _showMessage('Could not share the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveSelectedToGroup() async {
    if (_selectedIds.isEmpty) return;
    final currentAlbumId = _commonSelectionAlbumId();
    final result = await showAlbumPickerSheet(
      context,
      currentAlbumId: currentAlbumId,
      title: 'Move ${_selectedIds.length} file(s) to album',
    );
    if (result == null || !mounted) return;
    final ids = _selectedIds.toList();
    final allSame = ids.every((id) {
      final file = _files.firstWhere(
        (f) => f.id == id,
        orElse: () => _files.first,
      );
      return file.groupId == result.albumId;
    });
    if (allSame) return;
    setState(() => _busy = true);
    try {
      await GroupService.instance.moveMultipleFilesToAlbum(
        userId: AuthService.instance.currentUser.vaultId,
        fileIds: ids,
        targetAlbumId: result.albumId,
      );
      _clearSelection();
      await _loadFiles();
      _showMessage('Moved to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not move the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copySelectedToGroup() async {
    if (_selectedIds.isEmpty) return;
    final result = await showAlbumPickerSheet(
      context,
      title: 'Copy ${_selectedIds.length} file(s) to album',
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      final key = AuthService.instance.encryptionKey;
      final selected =
          _files.where((f) => _selectedIds.contains(f.id)).toList();
      final usedNames = _files.map((f) => f.name.toLowerCase()).toSet();
      for (final file in selected) {
        final bytes = await StorageService.instance.readFile(
          userId: userId,
          fileId: file.id,
          key: key,
        );
        await StorageService.instance.saveFile(
          userId: userId,
          bytes: bytes,
          name: _nextCopyName(file.name, usedNames),
          mimeType: file.mimeType,
          folder: file.folder,
          key: key,
          groupId: result.albumId,
        );
      }
      _clearSelection();
      await _loadFiles();
      _showMessage('Copied to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not copy the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showStorageInfo() async {
    final totalBytes = _files.fold<int>(0, (sum, file) => sum + file.size);
    await showVaultInfoSheet(
      context: context,
      title: 'Storage',
      rows: {
        'Files': '${_files.length}',
        'Albums': '${_groups.length}',
        'Encrypted size': formatFileSize(totalBytes),
        'Folders': '${_folders.length - 1}',
        'Location': 'This device only',
      },
    );
  }

  String? _commonSelectionAlbumId() {
    final selected = _files.where((f) => _selectedIds.contains(f.id)).toList();
    if (selected.isEmpty) return null;
    final first = selected.first.groupId;
    return selected.every((f) => f.groupId == first) ? first : null;
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final confirmed = await showVaultConfirmSheet(
      context: context,
      title: 'Delete selected files?',
      message:
          '${_selectedIds.length} item(s) will be removed from this device.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      for (final id in _selectedIds.toList()) {
        await StorageService.instance.deleteFile(userId: userId, fileId: id);
      }
      _clearSelection();
      await _loadFiles();
    } on Object {
      _showMessage('Could not delete the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createGroup() async {
    final name = await showVaultInputSheet(
      context: context,
      title: 'New album',
      label: 'Album name',
      hintText: 'e.g. Family',
      confirmLabel: 'Create',
    );
    if (name == null) return;
    try {
      await GroupService.instance.createGroup(
        userId: AuthService.instance.currentUser.vaultId,
        name: name,
      );
      await _loadFiles();
    } on Object {
      _showMessage('Could not create the album.');
    }
  }

  Future<void> _showAlbumActions(VaultGroup group) async {
    vaultMediumImpact();
    await showVaultActionsSheet(
      context: context,
      title: group.name,
      actions: [
        VaultSheetAction(
          icon: Icons.photo_album_outlined,
          label: 'Open album',
          subtitle: '${group.itemCount} item(s)',
          onTap: () => _openAlbum(group),
        ),
        VaultSheetAction(
          icon: Icons.delete_outline,
          label: 'Delete album',
          subtitle: 'Files stay in your vault',
          destructive: true,
          onTap: () => unawaited(_deleteGroup(group)),
        ),
      ],
    );
  }

  void _openAlbum(VaultGroup group) {
    unawaited(
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute<void>(
              builder: (_) => AlbumDetailScreen(group: group),
            ),
          )
          .then((_) => _loadFiles()),
    );
  }

  Future<void> _deleteGroup(VaultGroup group) async {
    final confirmed = await showVaultConfirmSheet(
      context: context,
      title: 'Delete album?',
      message:
          '"${group.name}" will be removed. Files will remain in your vault.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true) return;
    try {
      await GroupService.instance.deleteGroup(
        userId: AuthService.instance.currentUser.vaultId,
        groupId: group.id,
      );
      if (_selectedGroupId == group.id) {
        _selectedGroupId = null;
      }
      await _loadFiles();
    } on Object {
      _showMessage('Could not delete this album.');
    }
  }

  Future<void> _openAlbumsScreen() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const GroupsScreen()))
        .then((_) => _loadFiles());
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .pushNamed(SettingsScreen.routeName)
        .then((_) => _loadFiles());
  }

  Future<void> _signOut() async {
    try {
      FilePreviewService.instance.clear();
      await AuthService.instance.signOut();
      widget.onSignedOut();
    } on Object {
      _showMessage('Could not securely complete sign out. Please try again.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) _clearSelection();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final screenClass =
              VaultResponsive.screenClassOf(constraints.maxWidth);
          final compact = screenClass != VaultScreenClass.desktop;
          return Scaffold(
            resizeToAvoidBottomInset: true,
            appBar: _buildAppBar(compact),
            floatingActionButton:
                _selectionMode ? null : _buildAddButton(screenClass),
            bottomNavigationBar: _selectionMode
                ? VaultSelectionBar(
                    actions: [
                      VaultSelectionAction(
                        icon: Icons.share_outlined,
                        label: 'Share',
                        onTap: _busy ? () {} : _shareSelected,
                      ),
                      VaultSelectionAction(
                        icon: Icons.drive_file_move_outlined,
                        label: 'Move',
                        onTap: _busy ? () {} : _moveSelectedToGroup,
                      ),
                      VaultSelectionAction(
                        icon: Icons.copy_all_outlined,
                        label: 'Copy',
                        onTap: _busy ? () {} : _copySelectedToGroup,
                      ),
                      VaultSelectionAction(
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        destructive: true,
                        onTap: _busy ? () {} : _deleteSelected,
                      ),
                    ],
                  )
                : null,
            body: SafeArea(
              child: VaultResponsive.centeredContent(
                screenClass: screenClass,
                child: Column(
                  children: [
                    _buildSearchField(screenClass),
                    _buildGroupCards(screenClass),
                    _buildGroupChips(),
                    _buildFilters(compact),
                    _buildTypeFilters(),
                    _buildDropZone(screenClass),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  AppBar _buildAppBar(bool compact) {
    if (_selectionMode) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cancel selection',
          onPressed: _clearSelection,
        ),
        title: Text('${_selectedIds.length} selected'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(72, 48),
            ),
            onPressed: _selectAllVisible,
            child: const Text('Select all'),
          ),
        ],
      );
    }
    if (compact) {
      return AppBar(
        title: const Text('My vault'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search files',
            onPressed: _focusSearch,
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'View options',
            onPressed: _openViewOptions,
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'albums',
                child: ListTile(
                  leading: Icon(Icons.photo_album_outlined),
                  title: Text('Albums'),
                ),
              ),
              PopupMenuItem(
                value: 'new_album',
                child: ListTile(
                  leading: Icon(Icons.create_new_folder_outlined),
                  title: Text('New album'),
                ),
              ),
              PopupMenuItem(
                value: 'storage',
                child: ListTile(
                  leading: Icon(Icons.storage_outlined),
                  title: Text('Storage'),
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Settings'),
                ),
              ),
              PopupMenuItem(
                value: 'lock',
                child: ListTile(
                  leading: Icon(Icons.lock_outline),
                  title: Text('Lock'),
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Logout'),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return AppBar(
      title: const Text('My vault'),
      actions: [
        IconButton(
          icon: Icon(
            _prefs.viewMode == VaultViewMode.grid
                ? Icons.view_list
                : Icons.grid_view,
          ),
          tooltip:
              _prefs.viewMode == VaultViewMode.grid ? 'List view' : 'Grid view',
          onPressed: _toggleViewMode,
        ),
        IconButton(
          icon: const Icon(Icons.tune),
          tooltip: 'View options',
          onPressed: _openViewOptions,
        ),
        IconButton(
          icon: const Icon(Icons.photo_album_outlined),
          tooltip: 'Albums',
          onPressed: _openAlbumsScreen,
        ),
        IconButton(
          icon: const Icon(Icons.create_new_folder_outlined),
          tooltip: 'New album',
          onPressed: _createGroup,
        ),
        IconButton(
          icon: const Icon(Icons.storage_outlined),
          tooltip: 'Storage',
          onPressed: _showStorageInfo,
        ),
        IconButton(
          icon: const Icon(Icons.lock_outline),
          tooltip: 'Lock vault',
          onPressed: widget.onLock,
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: 'Settings',
          onPressed: _openSettings,
        ),
        IconButton(
          icon: const Icon(Icons.logout),
          tooltip: 'Sign out',
          onPressed: _signOut,
        ),
      ],
    );
  }

  void _handleMenuAction(String value) {
    switch (value) {
      case 'albums':
        unawaited(_openAlbumsScreen());
        break;
      case 'new_album':
        unawaited(_createGroup());
        break;
      case 'storage':
        unawaited(_showStorageInfo());
        break;
      case 'settings':
        unawaited(_openSettings());
        break;
      case 'lock':
        widget.onLock();
        break;
      case 'logout':
        unawaited(_signOut());
        break;
    }
  }

  Widget _buildAddButton(VaultScreenClass screenClass) {
    final onPressed = _busy ? null : _chooseImport;
    if (screenClass == VaultScreenClass.phone) {
      return FloatingActionButton(
        tooltip: 'Add file',
        onPressed: onPressed,
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add),
      );
    }
    return FloatingActionButton.extended(
      tooltip: 'Add file',
      onPressed: onPressed,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.add),
      label: const Text('Add file'),
    );
  }

  Widget _buildSearchField(VaultScreenClass screenClass) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        VaultResponsive.horizontalPagePadding(screenClass),
        8,
        VaultResponsive.horizontalPagePadding(screenClass),
        4,
      ),
      child: TextField(
        controller: _search,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _searchFocus.unfocus(),
        decoration: InputDecoration(
          hintText: 'Search files',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Clear search',
                  onPressed: () {
                    _search.clear();
                    _searchFocus.unfocus();
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupCards(VaultScreenClass screenClass) {
    if (_groups.isEmpty) return const SizedBox.shrink();
    final height = VaultResponsive.albumCardHeight(screenClass);
    final cardWidth = screenClass == VaultScreenClass.phone ? 140.0 : 160.0;
    return SizedBox(
      height: height,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _groups.length,
        itemBuilder: (context, index) {
          final group = _groups[index];
          final selected = _selectedGroupId == group.id;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: SizedBox(
              width: cardWidth,
              height: height - 12,
              child: InkWell(
                onTap: () => setState(() {
                  _selectedGroupId = selected ? null : group.id;
                }),
                onLongPress: () => _showAlbumActions(group),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.folder,
                            size: 24,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          if (selected)
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${group.itemCount} item(s)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGroupChips() {
    if (_groups.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: const Text('All albums'),
              selected: _selectedGroupId == null,
              onSelected: (_) => setState(() => _selectedGroupId = null),
            ),
          ),
          for (final group in _groups)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(
                    '${group.name} (${group.itemCount})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                selected: _selectedGroupId == group.id,
                onSelected: (_) => setState(() => _selectedGroupId = group.id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilters(bool compact) {
    if (!compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 2),
        child: Row(
          children: [
            Icon(
              Icons.folder_outlined,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 140, maxWidth: 220),
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _folders.contains(_selectedFolder)
                    ? _selectedFolder
                    : 'All files',
                decoration: const InputDecoration(
                  labelText: 'Folder',
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(),
                ),
                items: _folders
                    .map(
                      (folder) => DropdownMenuItem(
                        value: folder,
                        child: Text(
                          folder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _selectedFolder = value ?? 'All files'),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final folder in _folders)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                avatar: const Icon(Icons.folder_outlined, size: 18),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    folder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                selected: _selectedFolder == folder,
                onSelected: (_) => setState(() => _selectedFolder = folder),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypeFilters() {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final filter in VaultFileTypeFilter.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(filter.label),
                selected: _typeFilter == filter,
                onSelected: (_) => setState(() => _typeFilter = filter),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDropZone(VaultScreenClass screenClass) {
    if (!kIsWeb) return Expanded(child: _buildFileList(screenClass));
    return Expanded(
      child: DragTarget<Offset>(
        onMove: (_) => _setDragOver(true),
        onLeave: (_) => _setDragOver(false),
        onAcceptWithDetails: (_) => _setDragOver(false),
        builder: (context, candidateData, rejectedData) => Stack(
          children: [
            Positioned.fill(child: _buildFileList(screenClass)),
            if (_dragOver)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    color: const Color(0x99000000),
                    child: Center(
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 20,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.file_upload_outlined,
                                color: Theme.of(context).colorScheme.primary,
                                size: 32,
                              ),
                              const SizedBox(width: 16),
                              Text(
                                'Drop files to add to vault',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileList(VaultScreenClass screenClass) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _loadError!,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final files = _visibleFiles;
    if (files.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _files.isEmpty
                ? 'No files yet. Tap + to add one.'
                : 'No files match these filters.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    void handleTap(VaultFile file) {
      if (_selectionMode) {
        _toggleSelection(file.id);
        return;
      }
      _openFile(file);
    }

    void handleLongPress(VaultFile file) {
      if (_selectionMode) {
        _toggleSelection(file.id);
        return;
      }
      _startSelection(file.id);
    }

    final bottomPadding = VaultResponsive.bottomListPadding(screenClass);
    if (_prefs.viewMode == VaultViewMode.grid) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = _gridColumns(constraints.maxWidth).clamp(1, 8);
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(4, 8, 4, bottomPadding),
            itemCount: files.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio:
                  VaultResponsive.gridChildAspectRatio(screenClass),
            ),
            itemBuilder: (context, index) {
              final file = files[index];
              return FileGridTile(
                file: file,
                showDetails: _prefs.showDetails,
                selected: _selectedIds.contains(file.id),
                onTap: () => handleTap(file),
                onLongPress: () => handleLongPress(file),
                onMore: () => _showFileActions(file),
              );
            },
          );
        },
      );
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(0, 4, 0, bottomPadding),
      itemCount: files.length,
      itemBuilder: (context, index) {
        final file = files[index];
        return FileListTile(
          file: file,
          showDetails: _prefs.showDetails,
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(file.id),
          onTap: () => handleTap(file),
          onLongPress: () => handleLongPress(file),
          onMore: () => _showFileActions(file),
        );
      },
    );
  }
}
