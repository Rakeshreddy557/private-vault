import 'package:uuid/uuid.dart';

import '../models/vault_group.dart';
import 'storage_service.dart';

class GroupService {
  GroupService._();
  static final instance = GroupService._();
  static const _uuid = Uuid();

  Future<List<VaultGroup>> listGroups(String userId) async {
    return StorageService.instance.listGroups(userId);
  }

  Future<List<VaultGroup>> listAlbums(String userId) => listGroups(userId);

  Future<VaultGroup> createGroup({required String userId, required String name}) async {
    return StorageService.instance.createGroup(
      id: _uuid.v4(),
      userId: userId,
      name: name.trim(),
    );
  }

  Future<void> deleteGroup({required String userId, required String groupId}) async {
    await StorageService.instance.deleteGroup(userId: userId, groupId: groupId);
  }

  Future<void> moveFileToAlbum({
    required String userId,
    required String fileId,
    String? targetAlbumId,
  }) async {
    await StorageService.instance.moveFileToAlbum(
      userId: userId,
      fileId: fileId,
      targetAlbumId: targetAlbumId,
    );
  }

  Future<void> moveMultipleFilesToAlbum({
    required String userId,
    required List<String> fileIds,
    String? targetAlbumId,
  }) async {
    await StorageService.instance.moveMultipleFilesToAlbum(
      userId: userId,
      fileIds: fileIds,
      targetAlbumId: targetAlbumId,
    );
  }
}
