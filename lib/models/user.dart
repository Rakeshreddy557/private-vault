class User {
  const User({
    required this.id,
    required this.vaultId,
    required this.username,
    required this.passwordHash,
    required this.createdAt,
    this.lastLogin,
  });

  final int id;
  final String vaultId;
  final String username;
  final String passwordHash;
  final DateTime createdAt;
  final DateTime? lastLogin;

  Map<String, Object?> toMap() => {
        'id': id,
        'vault_id': vaultId,
        'username': username,
        'password_hash': passwordHash,
        'created_at': createdAt.toUtc().toIso8601String(),
        'last_login': lastLogin?.toUtc().toIso8601String(),
      };

  factory User.fromMap(Map<String, Object?> map) {
    return User(
      id: map['id']! as int,
      vaultId: map['vault_id']! as String,
      username: map['username']! as String,
      passwordHash: map['password_hash']! as String,
      createdAt: DateTime.parse(map['created_at']! as String).toUtc(),
      lastLogin: map['last_login'] == null
          ? null
          : DateTime.parse(map['last_login']! as String).toUtc(),
    );
  }
}
