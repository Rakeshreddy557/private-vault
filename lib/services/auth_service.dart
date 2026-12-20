import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:password_guard/password_guard.dart';
import 'package:uuid/uuid.dart';

import '../models/user.dart';
import '../utils/exceptions.dart';
import '../utils/validators.dart';
import 'encryption_service.dart';
import 'session_service.dart';
import 'storage_service.dart';

class AuthService {
  AuthService._();

  static final instance = AuthService._();
  static const _uuid = Uuid();

  User? _user;
  SecretKey? _encryptionKey;

  bool get isSignedIn => _user != null && _encryptionKey != null;

  User get currentUser {
    final user = _user;
    if (user == null) throw StateError('No user is signed in.');
    return user;
  }

  SecretKey get encryptionKey {
    final key = _encryptionKey;
    if (key == null) throw StateError('Vault is locked.');
    return key;
  }

  Future<void> init() async {
    try {
      await StorageService.instance.initialize();
      await SessionService.instance.initialize();
    } on AuthException {
      rethrow;
    } on Object catch (e) {
      throw AuthException('Could not initialize authentication. $e');
    }
  }

  Future<void> initialize() => init();

  Future<User> signup(String username, String password) async {
    try {
      final normalizedUsername = username.trim();
      final usernameError = validateUsername(normalizedUsername);
      if (usernameError != null) throw ValidationException(usernameError);
      final passwordError = validatePassword(password);
      if (passwordError != null) throw ValidationException(passwordError);

      final existing =
          await StorageService.instance.findUserByUsername(normalizedUsername);
      if (existing != null) {
        throw const AuthException('That username is already in use.');
      }

      final salt = await EncryptionService.instance.createSalt();
      final key = await EncryptionService.instance.deriveKey(password, salt);
      // Only a bcrypt hash is persisted; the submitted password is never stored.
      final passwordHash = await _hashPassword(password);
      final user = await StorageService.instance.createUser(
        id: _uuid.v4(),
        username: normalizedUsername,
        passwordHash: passwordHash,
        salt: base64Encode(salt),
      );
      await StorageService.instance.updateLastLogin(user.vaultId);
      final loggedInUser = User(
        id: user.id,
        vaultId: user.vaultId,
        username: user.username,
        passwordHash: user.passwordHash,
        createdAt: user.createdAt,
        lastLogin: DateTime.now().toUtc(),
      );
      await _establishSession(loggedInUser, key);
      return loggedInUser;
    } on ValidationException {
      rethrow;
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not create the account.');
    }
  }

  Future<User> signUp(String username, String password) =>
      signup(username, password);

  Future<User> login(String username, String password) async {
    try {
      final record =
          await StorageService.instance.findUserByUsername(username.trim());
      if (record == null ||
          !await _verifyPassword(
              password, record['password_hash']! as String)) {
        throw const AuthException('Invalid username or password');
      }

      final salt = base64Decode(record['salt']! as String);
      final key = await EncryptionService.instance.deriveKey(password, salt);
      final user = User.fromMap(record);
      await StorageService.instance.updateLastLogin(user.vaultId);
      final loggedInUser = User(
        id: user.id,
        vaultId: user.vaultId,
        username: user.username,
        passwordHash: user.passwordHash,
        createdAt: user.createdAt,
        lastLogin: DateTime.now().toUtc(),
      );
      await _establishSession(loggedInUser, key);
      return loggedInUser;
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not complete sign in.');
    }
  }

  Future<User> signIn(String username, String password) =>
      login(username, password);

  Future<User?> getCurrentUser() async {
    try {
      final session = SessionService.instance;
      final token = await session.getToken();
      if (token == null) {
        _user = null;
        _encryptionKey = null;
        return null;
      }
      try {
        final tokenUserId = await session.verifyToken(token);
        final savedUserId = await session.getUserId();
        if (savedUserId != tokenUserId) {
          throw const AuthException('Session is invalid or expired.');
        }
        final record =
            await StorageService.instance.findUserByLocalId(tokenUserId);
        if (record == null) {
          throw const AuthException('Session is invalid or expired.');
        }
        final user = User.fromMap(record);
        _user = user;
        return user;
      } on AuthException {
        await session.clearToken();
        _user = null;
        _encryptionKey = null;
        return null;
      }
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not restore the secure session.');
    }
  }

  Future<bool> isLoggedIn() async => await getCurrentUser() != null;

  Future<void> changePassword(String oldPw, String newPw) async {
    try {
      if (!isSignedIn) {
        throw const AuthException('Unlock the vault before changing password.');
      }
      final validationError = validatePassword(newPw);
      if (validationError != null) throw ValidationException(validationError);

      final user = currentUser;
      final record = await StorageService.instance.findUserById(user.vaultId);
      if (record == null ||
          !await _verifyPassword(oldPw, record['password_hash']! as String)) {
        throw const AuthException('Current password is incorrect.');
      }

      final salt = await EncryptionService.instance.createSalt();
      final newKey = await EncryptionService.instance.deriveKey(newPw, salt);
      final newHash = await _hashPassword(newPw);
      final cleanupSucceeded = await StorageService.instance.changePassword(
        userId: user.vaultId,
        newPasswordHash: newHash,
        newSalt: base64Encode(salt),
        oldKey: encryptionKey,
        newKey: newKey,
      );
      _user = User(
        id: user.id,
        vaultId: user.vaultId,
        username: user.username,
        passwordHash: newHash,
        createdAt: user.createdAt,
        lastLogin: user.lastLogin,
      );
      _encryptionKey = newKey;
      if (!cleanupSucceeded) {
        throw const AuthException(
          'Password changed, but a temporary encrypted backup could not be removed.',
        );
      }
    } on ValidationException {
      rethrow;
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Password could not be changed.');
    }
  }

  Future<void> deleteAccount(String password) async {
    try {
      if (_user == null) throw const AuthException('No user is signed in.');
      final user = currentUser;
      final record = await StorageService.instance.findUserById(user.vaultId);
      if (record == null ||
          !await _verifyPassword(
              password, record['password_hash']! as String)) {
        throw const AuthException('Invalid username or password');
      }
      await StorageService.instance.deleteUser(user.vaultId);
      await logout();
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not delete the account.');
    }
  }

  Future<void> logout() async {
    try {
      await SessionService.instance.clearToken();
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not securely complete sign out.');
    } finally {
      _user = null;
      _encryptionKey = null;
    }
  }

  Future<void> signOut() => logout();

  void lock() {
    _encryptionKey = null;
  }

  Future<void> _establishSession(User user, SecretKey key) async {
    // The local JWT contains only the numeric user ID and a seven-day expiry.
    final token = await SessionService.instance.createToken(user.id);
    await SessionService.instance.saveUserId(user.id);
    await SessionService.instance.saveToken(token);
    _user = user;
    _encryptionKey = key;
  }

  Future<String> _hashPassword(String password) async {
    final result = await PasswordGuard.hash(
      password: password,
      algorithm: PasswordAlgorithm.bcrypt,
      config: BcryptConfig(cost: 12),
    );
    return result.hash;
  }

  Future<bool> _verifyPassword(String password, String hash) =>
      PasswordGuard.verify(password: password, hash: hash);
}

