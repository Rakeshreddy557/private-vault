import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:private_vault/services/encryption_service.dart';

void main() {
  group('EncryptionService', () {
    test('encrypts and decrypts data with the same key', () async {
      final service = EncryptionService.instance;
      final key = SecretKey(List<int>.generate(32, (index) => index));
      final clear = Uint8List.fromList([0, 1, 2, 127, 255]);

      final encrypted = await service.encrypt(clear, key);

      expect(encrypted, isNot(equals(clear)));
      expect(await service.decrypt(encrypted, key), clear);
    });

    test('rejects modified ciphertext', () async {
      final service = EncryptionService.instance;
      final key = SecretKey(List<int>.generate(32, (index) => index));
      final encrypted = await service.encrypt([1, 2, 3], key);
      encrypted[encrypted.length - 1] ^= 1;

      await expectLater(
          service.decrypt(encrypted, key), throwsA(isA<Object>()));
    });
  });
}
