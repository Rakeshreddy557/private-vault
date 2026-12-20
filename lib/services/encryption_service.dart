import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

class EncryptionService {
  EncryptionService._();
  static final instance = EncryptionService._();

  final _cipher = AesGcm.with256bits();
  final _derivation = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  );

  Future<Uint8List> createSalt() async {
    final random = Random.secure();
    return Uint8List.fromList(
        List<int>.generate(16, (_) => random.nextInt(256)));
  }

  Future<SecretKey> deriveKey(String password, List<int> salt) =>
      _derivation.deriveKey(
        secretKey: SecretKey(utf8.encode(password)),
        nonce: salt,
      );

  Future<Uint8List> encrypt(List<int> clearBytes, SecretKey key) async {
    final box = await _cipher.encrypt(clearBytes, secretKey: key);
    return Uint8List.fromList(
      <int>[...box.nonce, ...box.mac.bytes, ...box.cipherText],
    );
  }

  Future<Uint8List> decrypt(List<int> encryptedBytes, SecretKey key) async {
    final nonceLength = _cipher.nonceLength;
    final macLength = _cipher.macAlgorithm.macLength;
    if (encryptedBytes.length < nonceLength + macLength) {
      throw const FormatException('Encrypted data is invalid.');
    }
    final nonce = encryptedBytes.sublist(0, nonceLength);
    final mac =
        Mac(encryptedBytes.sublist(nonceLength, nonceLength + macLength));
    final cipherText = encryptedBytes.sublist(nonceLength + macLength);
    final clearBytes = await _cipher.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: mac),
      secretKey: key,
    );
    return Uint8List.fromList(clearBytes);
  }
}
