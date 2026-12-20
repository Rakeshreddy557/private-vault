import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/user.dart';
import '../models/vault_file.dart';
import '../models/vault_group.dart';
import '../models/view_options.dart';
import 'encryption_service.dart';
import 'file_io.dart';

class StorageService {
  StorageService._();
  static final instance = StorageService._();
  static const _uuid = Uuid();

  Database? _database;
  final VaultBlobStore _blobs = createVaultBlobStore();

  // Web fallback store (shared_preferences JSON)
  static const _webUsersKey = 'vault.web.users';
  static const _webFilesKey = 'vault.web.files';
  static const _webGroupsKey = 'vault.web.groups';
  static const _webNextIdKey = 'vault.web.next_user_id';

  Future<void> initialize() async {
    await _blobs.init();
    if (kIsWeb) return;
    if (_database != null) return;
    final databasePath = await getDatabasesPath();
    _database = await openDatabase(
      _joinPath(databasePath, 'private_vault.db'),
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            vault_id TEXT NOT NULL UNIQUE,
            username TEXT NOT NULL COLLATE NOCASE UNIQUE,
            password_hash TEXT NOT NULL,
            salt TEXT NOT NULL,
            created_at TEXT NOT NULL,
            last_login TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE files (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            blob_name TEXT NOT NULL,
            metadata_cipher BLOB NOT NULL,
            thumbnail_cipher BLOB,
            group_id TEXT,
            FOREIGN KEY (user_id) REFERENCES users(vault_id) ON DELETE CASCADE
          )
        ''');
        await db.execute('CREATE INDEX files_user_id_idx ON files(user_id)');
        await db.execute('''
          CREATE TABLE groups (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            name TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (user_id) REFERENCES users(vault_id) ON DELETE CASCADE
          )
        ''');
        await db.execute('CREATE INDEX groups_user_id_idx ON groups(user_id)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE files ADD COLUMN thumbnail_cipher BLOB');
        }
        if (oldVersion < 3) {
          await _migrateUsersToIntegerIds(db);
        }
        if (oldVersion < 4) {
          await _ensureColumn(db, 'files', 'group_id', 'TEXT');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS groups (
              id TEXT PRIMARY KEY,
              user_id TEXT NOT NULL,
              name TEXT NOT NULL,
              created_at TEXT NOT NULL,
              FOREIGN KEY (user_id) REFERENCES users(vault_id) ON DELETE CASCADE
            )
          ''');
          await db.execute('CREATE INDEX IF NOT EXISTS groups_user_id_idx ON groups(user_id)');
          await db.execute('CREATE INDEX IF NOT EXISTS files_group_id_idx ON files(group_id)');
        }
      },
    );
    await _database!.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _ensureColumn(Database db, String table, String column, String type) async {
    final cols = await db.rawQuery("PRAGMA table_info($table)");
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  String _joinPath(String dir, String name) {
    if (dir.isEmpty || dir.endsWith('/') || dir.endsWith(r'\')) return '$dir$name';
    return '$dir/$name';
  }

  Future<void> _migrateUsersToIntegerIds(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE users_new (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vault_id TEXT NOT NULL UNIQUE,
        username TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_login TEXT
      )
    ''');
    await db.execute('''
      INSERT INTO users_new
        (vault_id, username, password_hash, salt, created_at, last_login)
      SELECT id, username, password_hash, salt, created_at, NULL
      FROM users
    ''');
    await db.execute('''
      CREATE TABLE files_new (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        blob_name TEXT NOT NULL,
        metadata_cipher BLOB NOT NULL,
        thumbnail_cipher BLOB,
        group_id TEXT,
        FOREIGN KEY (user_id) REFERENCES users_new(vault_id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      INSERT INTO files_new
        (id, user_id, blob_name, metadata_cipher, thumbnail_cipher)
      SELECT id, user_id, blob_name, metadata_cipher, thumbnail_cipher
      FROM files
    ''');
    await db.execute('DROP TABLE files');
    await db.execute('DROP TABLE users');
    await db.execute('ALTER TABLE users_new RENAME TO users');
    await db.execute('ALTER TABLE files_new RENAME TO files');
    await db.execute('CREATE INDEX files_user_id_idx ON files(user_id)');
  }

  Database get _db {
    final database = _database;
    if (database == null) throw StateError('Storage has not been initialized.');
    return database;
  }

  // ---------- web JSON helpers ----------
  Future<List<Map<String, Object?>>> _webLoadUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webUsersKey);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List).cast<dynamic>();
    return list.map((e) => (e as Map).cast<String, Object?>()).toList();
  }

  Future<void> _webSaveUsers(List<Map<String, Object?>> users) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webUsersKey, jsonEncode(users));
  }

  Future<List<Map<String, Object?>>> _webLoadFiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webFilesKey);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List).cast<dynamic>();
    return list.map((e) => (e as Map).cast<String, Object?>()).toList();
  }

  Future<void> _webSaveFiles(List<Map<String, Object?>> files) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webFilesKey, jsonEncode(files));
  }

  Future<List<Map<String, Object?>>> _webLoadGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_webGroupsKey);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List).cast<dynamic>();
    return list.map((e) => (e as Map).cast<String, Object?>()).toList();
  }

  Future<void> _webSaveGroups(List<Map<String, Object?>> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_webGroupsKey, jsonEncode(groups));
  }

  Future<int> _webNextUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final next = (prefs.getInt(_webNextIdKey) ?? 0) + 1;
    await prefs.setInt(_webNextIdKey, next);
    return next;
  }

  String _b64(List<int> bytes) => base64Encode(bytes);
  Uint8List _unb64(Object? v) => Uint8List.fromList(base64Decode(v as String));

  // ---------- public API ----------
  Future<User> createUser({
    required String id,
    required String username,
    required String passwordHash,
    required String salt,
  }) async {
    if (kIsWeb) {
      final users = await _webLoadUsers();
      final userMap = <String, Object?>{
        'id': await _webNextUserId(),
        'vault_id': id,
        'username': username,
        'password_hash': passwordHash,
        'salt': salt,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'last_login': null,
      };
      users.add(userMap);
      await _webSaveUsers(users);
      return User.fromMap(userMap);
    }
    return _db.transaction((txn) async {
      final userMap = <String, Object?>{
        'vault_id': id,
        'username': username,
        'password_hash': passwordHash,
        'salt': salt,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'last_login': null,
      };
      final userId = await txn.insert('users', userMap);
      return User.fromMap({...userMap, 'id': userId});
    });
  }

  Future<Map<String, Object?>?> findUserByUsername(String username) async {
    if (kIsWeb) {
      final users = await _webLoadUsers();
      for (final u in users) {
        if ((u['username'] as String).toLowerCase() == username.toLowerCase()) {
          return u;
        }
      }
      return null;
    }
    final rows = await _db.query(
      'users',
      where: 'username = ? COLLATE NOCASE',
      whereArgs: [username],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>?> findUserById(String userId) async {
    if (kIsWeb) {
      final users = await _webLoadUsers();
      for (final u in users) {
        if (u['vault_id'] == userId) return u;
      }
      return null;
    }
    final rows = await _db.query('users',
        where: 'vault_id = ?', whereArgs: [userId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>?> findUserByLocalId(int userId) async {
    if (kIsWeb) {
      final users = await _webLoadUsers();
      for (final u in users) {
        if (u['id'] == userId) return u;
      }
      return null;
    }
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> updateLastLogin(String vaultId) async {
    if (kIsWeb) {
      final users = await _webLoadUsers();
      var found = false;
      for (final u in users) {
        if (u['vault_id'] == vaultId) {
          u['last_login'] = DateTime.now().toUtc().toIso8601String();
          found = true;
          break;
        }
      }
      if (!found) throw StateError('User account no longer exists.');
      await _webSaveUsers(users);
      return;
    }
    final updated = await _db.update(
      'users',
      {'last_login': DateTime.now().toUtc().toIso8601String()},
      where: 'vault_id = ?',
      whereArgs: [vaultId],
    );
    if (updated != 1) throw StateError('User account no longer exists.');
  }

  Future<void> deleteUser(String vaultId) async {
    if (kIsWeb) {
      final files = await _webLoadFiles();
      final remaining = <Map<String, Object?>>[];
      for (final row in files) {
        if (row['user_id'] == vaultId) {
          await _blobs.delete(row['blob_name']! as String);
        } else {
          remaining.add(row);
        }
      }
      await _webSaveFiles(remaining);
      final groups = await _webLoadGroups();
      groups.removeWhere((g) => g['user_id'] == vaultId);
      await _webSaveGroups(groups);
      final users = await _webLoadUsers();
      final before = users.length;
      users.removeWhere((u) => u['vault_id'] == vaultId);
      if (users.length == before) throw StateError('User account no longer exists.');
      await _webSaveUsers(users);
      return;
    }
    final rows = await _db.query('files', columns: ['blob_name'], where: 'user_id = ?', whereArgs: [vaultId]);
    for (final row in rows) {
      await _blobs.delete(row['blob_name']! as String);
    }
    await _db.delete('groups', where: 'user_id = ?', whereArgs: [vaultId]);
    final deleted = await _db.delete('users', where: 'vault_id = ?', whereArgs: [vaultId]);
    if (deleted != 1) throw StateError('User account no longer exists.');
  }

  // ---------- groups ----------
  Future<VaultGroup> createGroup({required String id, required String userId, required String name}) async {
    final createdAt = DateTime.now().toUtc().toIso8601String();
    if (kIsWeb) {
      final groups = await _webLoadGroups();
      final map = <String, Object?>{'id': id, 'user_id': userId, 'name': name, 'created_at': createdAt};
      groups.add(map);
      await _webSaveGroups(groups);
      return VaultGroup(id: id, userId: userId, name: name, createdAt: DateTime.parse(createdAt));
    }
    await _db.insert('groups', {'id': id, 'user_id': userId, 'name': name, 'created_at': createdAt});
    return VaultGroup(id: id, userId: userId, name: name, createdAt: DateTime.parse(createdAt));
  }

  Future<List<VaultGroup>> listGroups(String userId) async {
    final files = kIsWeb
        ? (await _webLoadFiles()).where((r) => r['user_id'] == userId).toList()
        : await _db.query('files', columns: ['group_id', 'thumbnail_cipher'], where: 'user_id = ?', whereArgs: [userId]);
    final groups = kIsWeb
        ? (await _webLoadGroups()).where((g) => g['user_id'] == userId).toList()
        : await _db.query('groups', where: 'user_id = ?', whereArgs: [userId], orderBy: 'created_at DESC');
    return groups.map((g) {
      final gid = g['id'] as String;
      final inGroup = files.where((f) => f['group_id'] == gid).toList();
      String? cover;
      for (final f in inGroup) {
        final t = f['thumbnail_cipher'];
        if (t != null) {
          cover = t is String ? t : base64Encode(t as List<int>);
          break;
        }
      }
      return VaultGroup(
        id: gid,
        userId: g['user_id'] as String,
        name: g['name'] as String,
        createdAt: DateTime.parse(g['created_at'] as String),
        itemCount: inGroup.length,
        coverThumbB64: cover,
      );
    }).toList();
  }

  Future<void> deleteGroup({required String userId, required String groupId}) async {
    if (kIsWeb) {
      final files = await _webLoadFiles();
      for (final f in files) {
        if (f['user_id'] == userId && f['group_id'] == groupId) f['group_id'] = null;
      }
      await _webSaveFiles(files);
      final groups = await _webLoadGroups();
      groups.removeWhere((g) => g['id'] == groupId && g['user_id'] == userId);
      await _webSaveGroups(groups);
      return;
    }
    await _db.update('files', {'group_id': null}, where: 'user_id = ? AND group_id = ?', whereArgs: [userId, groupId]);
    await _db.delete('groups', where: 'id = ? AND user_id = ?', whereArgs: [groupId, userId]);
  }

  Future<void> assignFilesToGroup({required String userId, required List<String> fileIds, required String? groupId}) async {
    if (groupId != null) {
      final group = await findGroupById(userId: userId, groupId: groupId);
      if (group == null) throw StateError('Album not found.');
    }
    if (kIsWeb) {
      final files = await _webLoadFiles();
      for (final f in files) {
        if (f['user_id'] == userId && fileIds.contains(f['id'])) f['group_id'] = groupId;
      }
      await _webSaveFiles(files);
      return;
    }
    final batch = _db.batch();
    for (final id in fileIds) {
      batch.update('files', {'group_id': groupId}, where: 'id = ? AND user_id = ?', whereArgs: [id, userId]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> moveFileToAlbum({required String userId, required String fileId, String? targetAlbumId}) async {
    final row = await _findOwnedRow(userId, fileId);
    final current = row['group_id'] as String?;
    if (current == targetAlbumId) return;
    await assignFilesToGroup(userId: userId, fileIds: [fileId], groupId: targetAlbumId);
  }

  Future<void> moveMultipleFilesToAlbum({required String userId, required List<String> fileIds, String? targetAlbumId}) async {
    if (fileIds.isEmpty) return;
    await assignFilesToGroup(userId: userId, fileIds: fileIds, groupId: targetAlbumId);
  }

  Future<Map<String, Object?>?> findGroupById({required String userId, required String groupId}) async {
    if (kIsWeb) {
      final groups = await _webLoadGroups();
      for (final g in groups) {
        if (g['id'] == groupId && g['user_id'] == userId) return g;
      }
      return null;
    }
    final rows = await _db.query('groups', where: 'id = ? AND user_id = ?', whereArgs: [groupId, userId], limit: 1);
    return rows.isEmpty ? null : rows.single;
  }

  // ---------- files ----------
  Future<void> saveFile({
    required String userId,
    required Uint8List bytes,
    required String name,
    required String mimeType,
    required String folder,
    required SecretKey key,
    String? groupId,
    Duration? duration,
    int? pageCount,
  }) async {
    final id = _uuid.v4();
    final blobName = '$id.vault';
    final metadata = <String, Object>{
      'name': name,
      'folder': folder,
      'mimeType': mimeType,
      'size': bytes.length,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      if (duration != null) 'durationSeconds': duration.inSeconds,
      if (pageCount != null) 'pageCount': pageCount,
    };
    final encryptedBytes = await EncryptionService.instance.encrypt(bytes, key);
    final encryptedMetadata = await EncryptionService.instance.encrypt(
      utf8.encode(jsonEncode(metadata)),
      key,
    );
    final Uint8List? encryptedThumbnail = null;
    await _blobs.write(blobName, encryptedBytes);
    try {
      if (kIsWeb) {
        final files = await _webLoadFiles();
        files.add({
          'id': id,
          'user_id': userId,
          'blob_name': blobName,
          'metadata_cipher': _b64(encryptedMetadata),
          'thumbnail_cipher': encryptedThumbnail == null ? null : _b64(encryptedThumbnail),
          'group_id': groupId,
        });
        await _webSaveFiles(files);
      } else {
        await _db.insert('files', {
          'id': id,
          'user_id': userId,
          'blob_name': blobName,
          'metadata_cipher': encryptedMetadata,
          'thumbnail_cipher': encryptedThumbnail,
          'group_id': groupId,
        });
      }
    } catch (_) {
      await _blobs.delete(blobName);
      rethrow;
    }
  }

  Future<List<VaultFile>> listFiles({
    required String userId,
    required SecretKey key,
    VaultSortBy sortBy = VaultSortBy.date,
    bool ascending = false,
    VaultFileTypeFilter typeFilter = VaultFileTypeFilter.all,
  }) async {
    final rows = kIsWeb
        ? (await _webLoadFiles()).where((r) => r['user_id'] == userId).toList()
        : await _db.query('files', columns: ['id', 'metadata_cipher', 'thumbnail_cipher', 'group_id'], where: 'user_id = ?', whereArgs: [userId]);
    final files = <VaultFile>[];
    for (final row in rows) {
      final decoded = await _decodeMetadata(row, key);
      final thumbRaw = row['thumbnail_cipher'];
      final Uint8List? thumbnailCipher = thumbRaw == null
          ? null
          : kIsWeb
              ? _unb64(thumbRaw)
              : Uint8List.fromList(thumbRaw as List<int>);
      files.add(_fileFromRow(row['id']! as String, decoded, thumbnailCipher, row['group_id'] as String?));
    }
    final filtered = typeFilter == VaultFileTypeFilter.all
        ? files
        : files.where((f) => matchesVaultFileTypeFilter(f, typeFilter)).toList();
    return sortVaultFiles(filtered, sortBy, ascending);
  }

  Future<Uint8List> readFile({
    required String userId,
    required String fileId,
    required SecretKey key,
  }) async {
    final row = await _findOwnedRow(userId, fileId);
    final encrypted = await _blobs.read(row['blob_name']! as String);
    return EncryptionService.instance.decrypt(encrypted, key);
  }

  Future<void> renameFile({
    required String userId,
    required String fileId,
    required String name,
    required SecretKey key,
  }) async {
    final row = await _findOwnedRow(userId, fileId);
    final metadata = await _decodeMetadata(row, key);
    metadata['name'] = name;
    await _writeMetadata(userId, fileId, metadata, key);
  }

  Future<void> moveFile({
    required String userId,
    required String fileId,
    required String folder,
    required SecretKey key,
  }) async {
    final row = await _findOwnedRow(userId, fileId);
    final metadata = await _decodeMetadata(row, key);
    metadata['folder'] = folder;
    await _writeMetadata(userId, fileId, metadata, key);
  }

  Future<void> deleteFile({
    required String userId,
    required String fileId,
  }) async {
    final row = await _findOwnedRow(userId, fileId);
    if (kIsWeb) {
      final files = await _webLoadFiles();
      files.removeWhere((r) => r['id'] == fileId && r['user_id'] == userId);
      await _webSaveFiles(files);
    } else {
      await _db.delete('files', where: 'id = ? AND user_id = ?', whereArgs: [fileId, userId]);
    }
    await _blobs.delete(row['blob_name']! as String);
  }

  Future<bool> changePassword({
    required String userId,
    required String newPasswordHash,
    required String newSalt,
    required SecretKey oldKey,
    required SecretKey newKey,
  }) async {
    final rows = kIsWeb
        ? (await _webLoadFiles()).where((r) => r['user_id'] == userId).toList()
        : await _db.query('files', where: 'user_id = ?', whereArgs: [userId]);
    final staged = <({String id, String blobName, String stageName, String backupName, Uint8List metadata, Uint8List? thumbnail})>[];
    var preserveBackups = false;
    var cleanupSucceeded = true;
    try {
      for (final row in rows) {
        final id = row['id']! as String;
        final blobName = row['blob_name']! as String;
        final stageName = '$blobName.new';
        final backupName = '$blobName.old';
        final metadata = await _decodeMetadata(row, oldKey);
        final clearBytes = await EncryptionService.instance.decrypt(await _blobs.read(blobName), oldKey);
        final replacementBytes = await EncryptionService.instance.encrypt(clearBytes, newKey);
        final encryptedMetadata = await EncryptionService.instance.encrypt(utf8.encode(jsonEncode(metadata)), newKey);
        final oldThumbnail = row['thumbnail_cipher'];
        final Uint8List? encryptedThumbnail = oldThumbnail == null
            ? null
            : await EncryptionService.instance.encrypt(
                await EncryptionService.instance.decrypt(kIsWeb ? _unb64(oldThumbnail) : (oldThumbnail as List<int>), oldKey),
                newKey,
              );
        await _blobs.write(stageName, replacementBytes);
        await _blobs.copy(blobName, backupName);
        staged.add((id: id, blobName: blobName, stageName: stageName, backupName: backupName, metadata: encryptedMetadata, thumbnail: encryptedThumbnail));
      }
      if (kIsWeb) {
        final files = await _webLoadFiles();
        for (final replacement in staged) {
          await _blobs.copy(replacement.stageName, replacement.blobName);
          final idx = files.indexWhere((r) => r['id'] == replacement.id && r['user_id'] == userId);
          if (idx < 0) throw StateError('Vault changed during password update.');
          files[idx]['metadata_cipher'] = _b64(replacement.metadata);
          files[idx]['thumbnail_cipher'] = replacement.thumbnail == null ? null : _b64(replacement.thumbnail!);
        }
        final users = await _webLoadUsers();
        final uidx = users.indexWhere((u) => u['vault_id'] == userId);
        if (uidx < 0) throw StateError('User account no longer exists.');
        users[uidx]['password_hash'] = newPasswordHash;
        users[uidx]['salt'] = newSalt;
        await _webSaveFiles(files);
        await _webSaveUsers(users);
      } else {
        await _db.transaction((txn) async {
          for (final replacement in staged) {
            await _blobs.copy(replacement.stageName, replacement.blobName);
            final count = await txn.update(
              'files',
              {'metadata_cipher': replacement.metadata, 'thumbnail_cipher': replacement.thumbnail},
              where: 'id = ? AND user_id = ?',
              whereArgs: [replacement.id, userId],
            );
            if (count != 1) throw StateError('Vault changed during password update.');
          }
          final userCount = await txn.update(
            'users',
            {'password_hash': newPasswordHash, 'salt': newSalt},
            where: 'vault_id = ?',
            whereArgs: [userId],
          );
          if (userCount != 1) throw StateError('User account no longer exists.');
        });
      }
    } catch (_) {
      try {
        for (final replacement in staged) {
          if (await _blobs.exists(replacement.backupName)) {
            await _blobs.copy(replacement.backupName, replacement.blobName);
          }
        }
      } catch (_) {
        preserveBackups = true;
        throw StateError('Password update failed and vault restoration was incomplete. Do not close the app; contact support before continuing.');
      }
      rethrow;
    } finally {
      for (final replacement in staged) {
        try { await _blobs.delete(replacement.stageName); } on Object { cleanupSucceeded = false; }
        if (preserveBackups) continue;
        try { await _blobs.delete(replacement.backupName); } on Object { cleanupSucceeded = false; }
      }
    }
    return cleanupSucceeded;
  }

  Future<Map<String, Object?>> _findOwnedRow(String userId, String fileId) async {
    if (kIsWeb) {
      final files = await _webLoadFiles();
      for (final r in files) {
        if (r['id'] == fileId && r['user_id'] == userId) return r;
      }
      throw StateError('File not found in this vault.');
    }
    final rows = await _db.query('files', where: 'id = ? AND user_id = ?', whereArgs: [fileId, userId], limit: 1);
    if (rows.isEmpty) throw StateError('File not found in this vault.');
    return rows.single;
  }

  Future<Map<String, Object?>> _decodeMetadata(Map<String, Object?> row, SecretKey key) async {
    final raw = row['metadata_cipher']!;
    final bytes = kIsWeb ? _unb64(raw) : (raw as List<int>);
    final clear = await EncryptionService.instance.decrypt(bytes, key);
    return (jsonDecode(utf8.decode(clear)) as Map).cast<String, Object?>();
  }

  Future<void> _writeMetadata(String userId, String fileId, Map<String, Object?> metadata, SecretKey key) async {
    final encrypted = await EncryptionService.instance.encrypt(utf8.encode(jsonEncode(metadata)), key);
    if (kIsWeb) {
      final files = await _webLoadFiles();
      final idx = files.indexWhere((r) => r['id'] == fileId && r['user_id'] == userId);
      if (idx < 0) throw StateError('File not found in this vault.');
      files[idx]['metadata_cipher'] = _b64(encrypted);
      await _webSaveFiles(files);
      return;
    }
    final count = await _db.update(
      'files',
      {'metadata_cipher': encrypted},
      where: 'id = ? AND user_id = ?',
      whereArgs: [fileId, userId],
    );
    if (count != 1) throw StateError('File not found in this vault.');
  }

  VaultFile _fileFromRow(String id, Map<String, Object?> metadata, Uint8List? thumbnailCipher, String? groupId) {
    final mime = metadata['mimeType']! as String;
    final type = mime.startsWith('image/')
        ? VaultFileType.image
        : mime.startsWith('video/')
            ? VaultFileType.video
            : mime == 'application/pdf'
                ? VaultFileType.pdf
                : mime.startsWith('text/')
                    ? VaultFileType.text
                    : VaultFileType.other;
    return VaultFile(
      id: id,
      name: metadata['name']! as String,
      folder: metadata['folder']! as String,
      mimeType: mime,
      size: metadata['size']! as int,
      createdAt: DateTime.parse(metadata['createdAt']! as String),
      type: type,
      thumbnailCipher: thumbnailCipher,
      duration: _parseDuration(metadata['durationSeconds']),
      pageCount: _parsePageCount(metadata['pageCount']),
      groupId: groupId,
    );
  }

  Duration? _parseDuration(Object? value) {
    if (value == null) return null;
    final seconds = num.tryParse(value.toString());
    if (seconds == null || seconds.isNegative) return null;
    return Duration(milliseconds: (seconds * 1000).round());
  }

  int? _parsePageCount(Object? value) {
    if (value == null) return null;
    final count = int.tryParse(value.toString());
    if (count == null || count < 1) return null;
    return count;
  }

  @visibleForTesting
  Future<void> closeForTesting() async {
    await _database?.close();
    _database = null;
  }
}
