import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/vault_group.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../utils/haptics.dart';
import '../utils/responsive.dart';
import '../widgets/vault_sheets.dart';
import 'album_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late Future<List<VaultGroup>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<VaultGroup>> _load() {
    return GroupService.instance.listGroups(
      AuthService.instance.currentUser.vaultId,
    );
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
    await _future;
  }

  Future<void> _create() async {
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
      await _reload();
    } on Object {
      _showMessage('Could not create this album.');
    }
  }

  Future<void> _delete(VaultGroup group) async {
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
      await _reload();
    } on Object {
      _showMessage('Could not delete this album.');
    }
  }

  Future<void> _showActions(VaultGroup group) async {
    vaultMediumImpact();
    await showVaultActionsSheet(
      context: context,
      title: group.name,
      actions: [
        VaultSheetAction(
          icon: Icons.photo_album_outlined,
          label: 'Open album',
          subtitle: '${group.itemCount} item(s)',
          onTap: () => _open(group),
        ),
        VaultSheetAction(
          icon: Icons.delete_outline,
          label: 'Delete album',
          subtitle: 'Files stay in your vault',
          destructive: true,
          onTap: () => unawaited(_delete(group)),
        ),
      ],
    );
  }

  void _open(VaultGroup group) {
    unawaited(
      Navigator.of(context)
          .push<void>(
            MaterialPageRoute<void>(
              builder: (_) => AlbumDetailScreen(group: group),
            ),
          )
          .then((_) => _reload()),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenClass = VaultResponsive.screenClassOf(constraints.maxWidth);
        final columns = switch (screenClass) {
          VaultScreenClass.phone => 1,
          VaultScreenClass.tablet => 2,
          VaultScreenClass.desktop => 4,
        };
        return Scaffold(
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            title: const Text('Albums'),
            actions: [
              IconButton(
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'New album',
                onPressed: _create,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: 'New album',
            onPressed: _create,
            child: const Icon(Icons.add),
          ),
          body: SafeArea(
            child: VaultResponsive.centeredContent(
              screenClass: screenClass,
              child: FutureBuilder<List<VaultGroup>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load albums. Pull down to retry.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  final groups = snapshot.data ?? const <VaultGroup>[];
                  if (groups.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No albums yet. Create one to group photos and files.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return GridView.builder(
                    padding: EdgeInsets.fromLTRB(
                      VaultResponsive.horizontalPagePadding(screenClass),
                      8,
                      VaultResponsive.horizontalPagePadding(screenClass),
                      VaultResponsive.bottomListPadding(screenClass),
                    ),
                    itemCount: groups.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: columns == 1 ? 3.4 : 2.6,
                    ),
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          minTileHeight: 64,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            child: Icon(
                              Icons.folder_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          title: Text(
                            group.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('${group.itemCount} item(s)'),
                          trailing: IconButton(
                            icon: const Icon(Icons.more_vert),
                            tooltip: 'Album actions',
                            onPressed: () => _showActions(group),
                          ),
                          onTap: () => _open(group),
                          onLongPress: () => _showActions(group),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
