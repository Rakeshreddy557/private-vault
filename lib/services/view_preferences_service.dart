import 'package:shared_preferences/shared_preferences.dart';

import '../models/view_options.dart';

class VaultViewPreferences {
  const VaultViewPreferences({
    this.viewMode = VaultViewMode.grid,
    this.gridSize = VaultGridSize.medium,
    this.sortBy = VaultSortBy.date,
    this.sortAscending = false,
    this.showDetails = true,
  });

  final VaultViewMode viewMode;
  final VaultGridSize gridSize;
  final VaultSortBy sortBy;
  final bool sortAscending;
  final bool showDetails;

  VaultViewPreferences copyWith({
    VaultViewMode? viewMode,
    VaultGridSize? gridSize,
    VaultSortBy? sortBy,
    bool? sortAscending,
    bool? showDetails,
  }) {
    return VaultViewPreferences(
      viewMode: viewMode ?? this.viewMode,
      gridSize: gridSize ?? this.gridSize,
      sortBy: sortBy ?? this.sortBy,
      sortAscending: sortAscending ?? this.sortAscending,
      showDetails: showDetails ?? this.showDetails,
    );
  }
}

class ViewPreferencesService {
  ViewPreferencesService._();
  static final instance = ViewPreferencesService._();

  static const vaultViewModeKey = 'vault_view_mode';
  static const vaultGridSizeKey = 'vault_grid_size';
  static const vaultSortByKey = 'vault_sort_by';
  static const vaultSortAscendingKey = 'vault_sort_ascending';
  static const vaultShowDetailsKey = 'vault_show_details';

  static const defaults = VaultViewPreferences();

  String _sortKey(String? scope, String baseKey) {
    if (scope == null || scope.isEmpty || scope == 'home') return baseKey;
    return '$baseKey.$scope';
  }

  Future<VaultViewPreferences> load({String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    return VaultViewPreferences(
      viewMode: _parseViewMode(prefs.getString(vaultViewModeKey)),
      gridSize: _parseGridSize(prefs.getString(vaultGridSizeKey)),
      sortBy: _parseSortBy(
        prefs.getString(_sortKey(scope, vaultSortByKey)) ??
            prefs.getString(vaultSortByKey),
      ),
      sortAscending: prefs.getBool(_sortKey(scope, vaultSortAscendingKey)) ??
          prefs.getBool(vaultSortAscendingKey) ??
          defaults.sortAscending,
      showDetails: prefs.getBool(vaultShowDetailsKey) ?? defaults.showDetails,
    );
  }

  Future<void> setViewMode(VaultViewMode value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(vaultViewModeKey, value.name);
  }

  Future<void> setGridSize(VaultGridSize value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(vaultGridSizeKey, value.name);
  }

  Future<void> setSortBy(VaultSortBy value, {String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sortKey(scope, vaultSortByKey), value.name);
    if (scope == null || scope.isEmpty || scope == 'home') {
      await prefs.setString(vaultSortByKey, value.name);
    }
  }

  Future<void> setSortAscending(bool value, {String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sortKey(scope, vaultSortAscendingKey), value);
    if (scope == null || scope.isEmpty || scope == 'home') {
      await prefs.setBool(vaultSortAscendingKey, value);
    }
  }

  Future<void> setShowDetails(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(vaultShowDetailsKey, value);
  }

  Future<VaultViewPreferences> reset({String? scope}) async {
    final next = VaultViewPreferences(
      viewMode: defaults.viewMode,
      gridSize: defaults.gridSize,
      sortBy: defaults.sortBy,
      sortAscending: defaults.sortAscending,
      showDetails: defaults.showDetails,
    );
    await setViewMode(next.viewMode);
    await setGridSize(next.gridSize);
    await setSortBy(next.sortBy, scope: scope);
    await setSortAscending(next.sortAscending, scope: scope);
    await setShowDetails(next.showDetails);
    return next;
  }

  VaultViewMode _parseViewMode(String? value) {
    return VaultViewMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => defaults.viewMode,
    );
  }

  VaultGridSize _parseGridSize(String? value) {
    return VaultGridSize.values.firstWhere(
      (size) => size.name == value,
      orElse: () => defaults.gridSize,
    );
  }

  VaultSortBy _parseSortBy(String? value) {
    return VaultSortBy.values.firstWhere(
      (sort) => sort.name == value,
      orElse: () => defaults.sortBy,
    );
  }
}
