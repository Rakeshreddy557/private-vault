import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/vault_file.dart';
import '../models/vault_group.dart';
import '../models/view_options.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../services/view_preferences_service.dart';
import '../utils/haptics.dart';
import '../utils/responsive.dart';
import '../widgets/album_picker_sheet.dart';
import '../widgets/file_actions_sheet.dart';
import '../widgets/file_grid_tile.dart';
import '../widgets/file_list_tile.dart';
import '../widgets/vault_sheets.dart';
import '../widgets/vault_selection_bar.dart';
import '../widgets/view_options_sheet.dart';
import 'file_viewer_screen.dart';

class AlbumDetailScreen extends StatefulWidget {
  const AlbumDetailScreen({required this.group, super.key});

  final VaultGroup group;

  @override
  State<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends State<AlbumDetailScreen> {
  static const _prefsScope = 'album_detail';

  List<VaultFile> _files = [];
  VaultFileTypeFilter _typeFilter = VaultFileTypeFilter.all;
  VaultViewPreferences _prefs = ViewPreferencesService.defaults;
  final Set<String> _selectedIds = {};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _selectionMode => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final prefs = await ViewPreferencesService.instance.load(
      scope: _prefsScope,
    );
    if (!mounted) return;
    setState(() => _prefs = prefs);
    await _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final userId = AuthService.instance.currentUser.vaultId;
      final key = AuthService.instance.encryptionKey;
      final all = await StorageService.instance.listFiles(
        userId: userId,
        key: key,
        sortBy: _prefs.sortBy,
        ascending: _prefs.sortAscending,
      );
      if (!mounted) return;
      setState(() {
        _files = all.where((f) => f.groupId == widget.group.id).toList();
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load album.';
        _loading = false;
      });
    }
  }

  List<VaultFile> get _visibleFiles => _typeFilter == VaultFileTypeFilter.all
      ? _files
      : _files
          .where((f) => matchesVaultFileTypeFilter(f, _typeFilter))
          .toList();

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

  int _gridColumns(double width) =>
      VaultResponsive.gridColumns(_prefs.gridSize, width);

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
      await _load();
    } on Object {
      _showMessage('Could not rename this file.');
    }
  }

  Future<void> _moveFolder(VaultFile file) async {
    final folder = await showVaultInputSheet(
      context: context,
      title: 'Move to folder',
      label: 'Folder name',
      initialValue: file.folder,
      hintText: 'General',
      emptyValue: 'General',
      confirmLabel: 'Save',
    );
    if (folder == null) return;
    try {
      await StorageService.instance.moveFile(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        folder: folder,
        key: AuthService.instance.encryptionKey,
      );
      await _load();
    } on Object {
      _showMessage('Could not move this file.');
    }
  }

  Future<void> _moveToAlbum(VaultFile file) async {
    final result = await showAlbumPickerSheet(
      context,
      currentAlbumId: widget.group.id,
      title: 'Move ${file.name} to album',
    );
    if (result == null || !mounted) return;
    if (result.albumId == widget.group.id) return;
    try {
      await GroupService.instance.moveFileToAlbum(
        userId: AuthService.instance.currentUser.vaultId,
        fileId: file.id,
        targetAlbumId: result.albumId,
      );
      if (!mounted) return;
      _showMessage('Moved to ${result.albumName ?? 'album'}');
      await _load();
    } on Object {
      _showMessage('Could not move this file.');
    }
  }

  Future<void> _copyToAlbum(VaultFile file) async {
    final result = await showAlbumPickerSheet(
      context,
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
      _showMessage('Copied to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not copy this file.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _nextCopyName(String name, Set<String> usedNames) {
    final dot = name.lastIndexOf('.');
    final extension = dot == -1 ? '' : name.substring(dot);
    final base = dot == -1 ? name : name.substring(0, dot);
    var candidate = name;
    var index = 1;
    while (usedNames.contains(candidate.toLowerCase())) {
      candidate = '$base copy $index$extension';
      index++;
    }
    usedNames.add(candidate.toLowerCase());
    return candidate;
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

  Future<void> _showFileInfo(VaultFile file) async {
    await showVaultInfoSheet(
      context: context,
      title: file.name,
      rows: {
        'Type': file.type.label,
        'Size': formatFileSize(file.size),
        'Added': formatFileDate(file.createdAt),
        'Folder': file.folder,
        'Album': widget.group.name,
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
        onCopy: () => unawaited(_copyToAlbum(file)),
        onRename: () => unawaited(_rename(file)),
        onInfo: () => unawaited(_showFileInfo(file)),
        onDelete: () => unawaited(_delete(file)),
        extraActions: [
          VaultSheetAction(
            icon: Icons.folder_outlined,
            label: 'Move to folder',
            onTap: () => unawaited(_moveFolder(file)),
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
          .then((_) => _load()),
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
      await _load();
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
      for (final file in selected) {
        final bytes = await StorageService.instance.readFile(
          userId: userId,
          fileId: file.id,
          key: key,
        );
        items.add(
          (
            bytes: bytes,
            fileName: file.name,
            mimeType: file.mimeType,
          ),
        );
      }
      await ShareService.instance.shareMultiple(items: items);
    } on Object {
      _showMessage('Could not share the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveSelectedToAlbum() async {
    if (_selectedIds.isEmpty) return;
    final result = await showAlbumPickerSheet(
      context,
      currentAlbumId: widget.group.id,
      title: 'Move ${_selectedIds.length} file(s) to album',
    );
    if (result == null || !mounted) return;
    if (result.albumId == widget.group.id) return;
    setState(() => _busy = true);
    try {
      await GroupService.instance.moveMultipleFilesToAlbum(
        userId: AuthService.instance.currentUser.vaultId,
        fileIds: _selectedIds.toList(),
        targetAlbumId: result.albumId,
      );
      _clearSelection();
      await _load();
      _showMessage('Moved to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not move the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copySelectedToAlbum() async {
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
      await _load();
      _showMessage('Copied to ${result.albumName ?? 'album'}');
    } on Object {
      _showMessage('Could not copy the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
      await _load();
    } on Object {
      _showMessage('Could not delete the selected files.');
    } finally {
      if (mounted) setState(() => _busy = false);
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
                        onTap: _busy ? () {} : _moveSelectedToAlbum,
                      ),
                      VaultSelectionAction(
                        icon: Icons.copy_all_outlined,
                        label: 'Copy',
                        onTap: _busy ? () {} : _copySelectedToAlbum,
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
                    _buildTypeFilters(),
                    Expanded(child: _buildFiles(screenClass)),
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
    final title = Text(
      widget.group.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (compact) {
      return AppBar(
        title: title,
        actions: [
          IconButton(
            icon: Icon(
              _prefs.viewMode == VaultViewMode.grid
                  ? Icons.view_list
                  : Icons.grid_view,
            ),
            tooltip: _prefs.viewMode == VaultViewMode.grid
                ? 'List view'
                : 'Grid view',
            onPressed: _toggleViewMode,
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'View options',
            onPressed: _openViewOptions,
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'refresh') unawaited(_load());
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'refresh',
                child: ListTile(
                  leading: Icon(Icons.refresh),
                  title: Text('Refresh album'),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return AppBar(
      title: title,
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
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh album',
          onPressed: _load,
        ),
      ],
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

  Widget _buildFiles(VaultScreenClass screenClass) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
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
                ? 'No files in this album yet.'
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
