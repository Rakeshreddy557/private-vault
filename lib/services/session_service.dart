import 'dart:convert';
import 'dart:math';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart' as jwt;

import '../utils/exceptions.dart';
import 'secure_storage_wrapper.dart';

class SessionService {
  SessionService._();

  static final instance = SessionService._();

  static const _tokenKey = 'vault.session.jwt';
  static const _userIdKey = 'vault.session.user-id';
  static const _signingKeyKey = 'vault.session.signing-key';
  static final _storage = SecureStorageWrapper.instance;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _storage.read(_tokenKey);
      _initialized = true;
    } on Object {
      throw const AuthException('Could not access secure session storage.');
    }
  }

  Future<void> saveToken(String token) async {
    try {
      await _storage.write(_tokenKey, token);
    } on Object {
      throw const AuthException('Could not save the secure session.');
    }
  }

  Future<String?> getToken() async {
    try {
      return await _storage.read(_tokenKey);
    } on Object {
      throw const AuthException('Could not read the secure session.');
    }
  }

  Future<void> clearToken() async {
    try {
      await _storage.delete(_tokenKey);
      await _storage.delete(_userIdKey);
    } on Object {
      throw const AuthException('Could not clear the secure session.');
    }
  }

  Future<void> saveUserId(int userId) async {
    try {
      await _storage.write(_userIdKey, userId.toString());
    } on Object {
      throw const AuthException('Could not save the secure session.');
    }
  }

  Future<int?> getUserId() async {
    try {
      final value = await _storage.read(_userIdKey);
      if (value == null) return null;
      final userId = int.tryParse(value);
      if (userId == null || userId < 1) {
        throw const AuthException('Stored session is invalid.');
      }
      return userId;
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not read the secure session.');
    }
  }

  Future<String> createToken(int userId) async {
    try {
      final secret = await _getOrCreateSigningKey();
      return jwt.JWT(
        {'userId': userId},
        issuer: 'private-vault-local',
      ).sign(
        jwt.SecretKey(secret),
        expiresIn: const Duration(days: 7),
      );
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Could not create a secure session.');
    }
  }

  Future<int> verifyToken(String token) async {
    final String? secret;
    try {
      secret = await _storage.read(_signingKeyKey);
    } on Object {
      throw const AuthException('Could not read the secure session.');
    }
    if (secret == null) {
      throw const AuthException('Session is invalid or expired.');
    }
    try {
      final payload = jwt.JWT.verify(token, jwt.SecretKey(secret)).payload;
      if (payload is! Map || payload['userId'] is! int) {
        throw const AuthException('Session is invalid or expired.');
      }
      final userId = payload['userId']! as int;
      if (userId < 1) {
        throw const AuthException('Session is invalid or expired.');
      }
      return userId;
    } on AuthException {
      rethrow;
    } on Object {
      throw const AuthException('Session is invalid or expired.');
    }
  }

  Future<String> _getOrCreateSigningKey() async {
    final existing = await _storage.read(_signingKeyKey);
    if (existing != null) return existing;

    final random = Random.secure();
    final secret = base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    // Signing secret is kept in platform storage (web falls back to shared_preferences).
    await _storage.write(_signingKeyKey, secret);
    return secret;
  }
}
