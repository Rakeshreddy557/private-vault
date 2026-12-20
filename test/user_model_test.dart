import 'package:flutter_test/flutter_test.dart';
import 'package:private_vault/models/user.dart';

void main() {
  test('serializes the numeric user ID and parses login timestamps', () {
    final user = User(
      id: 17,
      vaultId: 'vault-uuid',
      username: 'vault_user',
      passwordHash: 'bcrypt-hash',
      createdAt: DateTime.utc(2025, 1, 2),
      lastLogin: DateTime.utc(2025, 2, 3),
    );

    final map = user.toMap();
    final restored = User.fromMap(map);

    expect(map['id'], 17);
    expect(restored.id, user.id);
    expect(restored.vaultId, user.vaultId);
    expect(restored.username, user.username);
    expect(restored.passwordHash, user.passwordHash);
    expect(restored.createdAt, user.createdAt);
    expect(restored.lastLogin, user.lastLogin);
  });
}
