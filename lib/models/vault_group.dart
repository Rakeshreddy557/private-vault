class VaultGroup {
  const VaultGroup({
    required this.id,
    required this.userId,
    required this.name,
    required this.createdAt,
    this.itemCount = 0,
    this.coverThumbB64,
  });

  final String id;
  final String userId;
  final String name;
  final DateTime createdAt;
  final int itemCount;
  final String? coverThumbB64;
}
