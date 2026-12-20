import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/view_options.dart';
import '../services/view_preferences_service.dart';
import 'vault_sheets.dart';

Future<VaultViewPreferences?> showViewOptionsSheet(
  BuildContext context, {
  required VaultViewPreferences initial,
  required String scope,
}) {
  return showVaultSheet<VaultViewPreferences>(
    context: context,
    child: ViewOptionsSheet(initial: initial, scope: scope),
  );
}

class ViewOptionsSheet extends StatefulWidget {
  const ViewOptionsSheet({
    required this.initial,
    required this.scope,
    super.key,
  });

  final VaultViewPreferences initial;
  final String scope;

  @override
  State<ViewOptionsSheet> createState() => _ViewOptionsSheetState();
}

class _ViewOptionsSheetState extends State<ViewOptionsSheet> {
  late VaultViewPreferences _prefs;

  @override
  void initState() {
    super.initState();
    _prefs = widget.initial;
  }

  Future<void> _set(VaultViewPreferences next) async {
    setState(() => _prefs = next);
  }

  Future<void> _setViewMode(VaultViewMode value) async {
    await ViewPreferencesService.instance.setViewMode(value);
    await _set(_prefs.copyWith(viewMode: value));
  }

  Future<void> _setGridSize(VaultGridSize value) async {
    await ViewPreferencesService.instance.setGridSize(value);
    await _set(_prefs.copyWith(gridSize: value));
  }

  Future<void> _setSortBy(VaultSortBy value) async {
    await ViewPreferencesService.instance.setSortBy(value, scope: widget.scope);
    await _set(_prefs.copyWith(sortBy: value));
  }

  Future<void> _setSortAscending(bool value) async {
    await ViewPreferencesService.instance.setSortAscending(
      value,
      scope: widget.scope,
    );
    await _set(_prefs.copyWith(sortAscending: value));
  }

  Future<void> _setShowDetails(bool value) async {
    await ViewPreferencesService.instance.setShowDetails(value);
    await _set(_prefs.copyWith(showDetails: value));
  }

  Future<void> _reset() async {
    final defaults = await ViewPreferencesService.instance.reset(
      scope: widget.scope,
    );
    await _set(defaults);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'View options',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Text('Layout', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.grid_view, size: 20),
                  label: const Text('Grid'),
                  selected: _prefs.viewMode == VaultViewMode.grid,
                  onSelected: (_) =>
                      unawaited(_setViewMode(VaultViewMode.grid)),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.view_list, size: 20),
                  label: const Text('List'),
                  selected: _prefs.viewMode == VaultViewMode.list,
                  onSelected: (_) =>
                      unawaited(_setViewMode(VaultViewMode.list)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Grid size', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            AbsorbPointer(
              absorbing: _prefs.viewMode == VaultViewMode.list,
              child: Opacity(
                opacity: _prefs.viewMode == VaultViewMode.grid ? 1 : 0.45,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final size in VaultGridSize.values)
                      ChoiceChip(
                        label: Text(size.label),
                        selected: _prefs.gridSize == size,
                        onSelected: (_) => unawaited(_setGridSize(size)),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Sort by', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final sort in VaultSortBy.values)
              ListTile(
                minTileHeight: 52,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(sort.label),
                trailing: _prefs.sortBy == sort
                    ? Icon(
                        Icons.check,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => unawaited(_setSortBy(sort)),
              ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Ascending'),
              subtitle: Text(
                _prefs.sortBy.ascendingLabel(_prefs.sortAscending),
              ),
              value: _prefs.sortAscending,
              onChanged: (value) => unawaited(_setSortAscending(value)),
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Show details'),
              subtitle: const Text('Show size and date under thumbnails'),
              value: _prefs.showDetails,
              onChanged: (value) => unawaited(_setShowDetails(value)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => unawaited(_reset()),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.of(context).pop(_prefs),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
