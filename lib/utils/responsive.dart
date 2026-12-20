import 'package:material_ui/material_ui.dart';

import '../models/view_options.dart';

enum VaultScreenClass { phone, tablet, desktop }

extension VaultResponsiveContext on BuildContext {
  double get vaultWidth => MediaQuery.sizeOf(this).width;

  VaultScreenClass get vaultScreenClass =>
      VaultResponsive.screenClass(vaultWidth);

  bool get vaultIsPhone => vaultScreenClass == VaultScreenClass.phone;

  bool get vaultIsTablet => vaultScreenClass == VaultScreenClass.tablet;

  bool get vaultIsDesktop => vaultScreenClass == VaultScreenClass.desktop;

  bool get vaultIsCompact => vaultScreenClass != VaultScreenClass.desktop;
}

class VaultResponsive {
  static const double phoneMaxWidth = 600;
  static const double tabletMaxWidth = 1024;
  static const double desktopContentMaxWidth = 1200;

  static VaultScreenClass screenClass(double width) {
    if (width < phoneMaxWidth) return VaultScreenClass.phone;
    if (width <= tabletMaxWidth) return VaultScreenClass.tablet;
    return VaultScreenClass.desktop;
  }

  static double contentMaxWidth(VaultScreenClass screenClass) {
    return screenClass == VaultScreenClass.desktop
        ? desktopContentMaxWidth
        : double.infinity;
  }

  static int gridColumns(VaultGridSize gridSize, double width) {
    final screenClass = screenClassOf(width);
    return switch (screenClass) {
      VaultScreenClass.phone => switch (gridSize) {
          VaultGridSize.small => 2,
          VaultGridSize.medium => 2,
          VaultGridSize.large => width < 420 ? 1 : 2,
        },
      VaultScreenClass.tablet => switch (gridSize) {
          VaultGridSize.small => 4,
          VaultGridSize.medium => 3,
          VaultGridSize.large => 2,
        },
      VaultScreenClass.desktop => switch (gridSize) {
          VaultGridSize.small => 6,
          VaultGridSize.medium => 4,
          VaultGridSize.large => 3,
        },
    };
  }

  static VaultScreenClass screenClassOf(double width) => screenClass(width);

  static double albumCardHeight(VaultScreenClass screenClass) {
    return screenClass == VaultScreenClass.phone ? 110 : 104;
  }

  static double bottomListPadding(VaultScreenClass screenClass) {
    return screenClass == VaultScreenClass.phone ? 120 : 88;
  }

  static double horizontalPagePadding(VaultScreenClass screenClass) {
    return switch (screenClass) {
      VaultScreenClass.phone => 12,
      VaultScreenClass.tablet => 16,
      VaultScreenClass.desktop => 24,
    };
  }

  static double gridChildAspectRatio(VaultScreenClass screenClass) {
    return screenClass == VaultScreenClass.phone ? 0.9 : 1.0;
  }

  static Widget centeredContent({
    required VaultScreenClass screenClass,
    required Widget child,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: contentMaxWidth(screenClass),
        ),
        child: child,
      ),
    );
  }
}
