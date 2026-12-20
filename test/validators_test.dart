import 'package:flutter_test/flutter_test.dart';
import 'package:private_vault/utils/validators.dart';

void main() {
  group('Validators', () {
    test('accepts usernames with supported characters', () {
      expect(Validators.username('vault_user3'), isNull);
    });

    test('rejects usernames outside the length and character rules', () {
      expect(validateUsername('ab'), isNotNull);
      expect(validateUsername('username-with-dash'), isNotNull);
      expect(validateUsername('this_username_is_too_long'), isNotNull);
    });

    test('rejects short passwords', () {
      expect(validatePassword('short1a'), isNotNull);
    });

    test('requires a letter and a number in passwords', () {
      expect(validatePassword('passwordonly'), isNotNull);
      expect(validatePassword('12345678'), isNotNull);
      expect(validatePassword('vaultpass8'), isNull);
    });

    test('checks password confirmation', () {
      expect(validatePasswordMatch('vaultpass8', 'vaultpass8'), isNull);
      expect(validatePasswordMatch('vaultpass8', 'vaultpass9'), isNotNull);
    });
  });
}
