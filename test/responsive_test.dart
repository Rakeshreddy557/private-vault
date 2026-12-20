import 'package:flutter_test/flutter_test.dart';
import 'package:private_vault/models/view_options.dart';
import 'package:private_vault/utils/responsive.dart';

void main() {
  test('responsive breakpoints use phone, tablet, desktop ranges', () {
    expect(VaultResponsive.screenClass(360), VaultScreenClass.phone);
    expect(VaultResponsive.screenClass(599.9), VaultScreenClass.phone);
    expect(VaultResponsive.screenClass(600), VaultScreenClass.tablet);
    expect(VaultResponsive.screenClass(1024), VaultScreenClass.tablet);
    expect(VaultResponsive.screenClass(1024.1), VaultScreenClass.desktop);
  });

  test('phone grid stays at one or two columns', () {
    expect(VaultResponsive.gridColumns(VaultGridSize.small, 360), 2);
    expect(VaultResponsive.gridColumns(VaultGridSize.medium, 360), 2);
    expect(VaultResponsive.gridColumns(VaultGridSize.large, 360), 1);
    expect(VaultResponsive.gridColumns(VaultGridSize.large, 420), 2);
  });

  test('tablet and desktop grids use compact wide layouts', () {
    expect(VaultResponsive.gridColumns(VaultGridSize.small, 800), 4);
    expect(VaultResponsive.gridColumns(VaultGridSize.large, 800), 2);
    expect(VaultResponsive.gridColumns(VaultGridSize.small, 1440), 6);
    expect(VaultResponsive.gridColumns(VaultGridSize.large, 1440), 3);
  });
}
