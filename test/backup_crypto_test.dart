// The encrypted .llb backup: key derivation, round trip and failure modes.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/backup_crypto.dart';

String _hex(List<int> bytes) {
  return bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
}

void main() {
  group('deriveKey', () {
    // The standard PBKDF2-HMAC-SHA256 test vectors (password "password",
    // salt "salt"); deriveKey is the first 32-byte block of PBKDF2.
    test('matches PBKDF2-HMAC-SHA256 with one iteration', () {
      final Uint8List key = BackupCrypto.deriveKey(
        'password',
        Uint8List.fromList(utf8.encode('salt')),
        1,
      );
      expect(_hex(key), '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
    });

    test('matches PBKDF2-HMAC-SHA256 with two iterations', () {
      final Uint8List key = BackupCrypto.deriveKey(
        'password',
        Uint8List.fromList(utf8.encode('salt')),
        2,
      );
      expect(_hex(key), 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
    });

    test('is deterministic and changes with the salt and password', () {
      final Uint8List saltA = Uint8List.fromList(List<int>.generate(16, (int i) => i));
      final Uint8List saltB = Uint8List.fromList(List<int>.generate(16, (int i) => i + 1));
      final Uint8List a1 = BackupCrypto.deriveKey('secret', saltA, 10);
      final Uint8List a2 = BackupCrypto.deriveKey('secret', saltA, 10);
      final Uint8List b = BackupCrypto.deriveKey('secret', saltB, 10);
      final Uint8List c = BackupCrypto.deriveKey('other', saltA, 10);
      expect(a1, a2);
      expect(a1, isNot(b));
      expect(a1, isNot(c));
      expect(a1.length, 32);
    });
  });

  group('encryptJson and decryptJson', () {
    const String plain = '{"format":"lobbyledger-backup","version":1,"note":"ناهار با سارا"}';

    test('round trips the JSON snapshot', () {
      final String envelope = BackupCrypto.encryptJson(plain, 'correct horse battery');
      expect(envelope.contains('lobbyledger-backup'), isTrue);
      expect(envelope.contains('aes-256-cbc'), isTrue);
      expect(envelope.contains('ناهار'), isFalse);
      final String back = BackupCrypto.decryptJson(envelope, 'correct horse battery');
      expect(back, plain);
    });

    test('uses a fresh salt and IV on every call', () {
      final String one = BackupCrypto.encryptJson(plain, 'pw-12345678');
      final String two = BackupCrypto.encryptJson(plain, 'pw-12345678');
      expect(one, isNot(two));
      final Map<String, dynamic> a = jsonDecode(one) as Map<String, dynamic>;
      final Map<String, dynamic> b = jsonDecode(two) as Map<String, dynamic>;
      expect(a['salt'], isNot(b['salt']));
      expect(a['iv'], isNot(b['iv']));
      expect(a['data'], isNot(b['data']));
    });

    test('the envelope carries the documented fields', () {
      final String envelope = BackupCrypto.encryptJson(plain, 'pw-12345678');
      final Map<String, dynamic> map = jsonDecode(envelope) as Map<String, dynamic>;
      expect(map['format'], 'lobbyledger-backup');
      expect(map['version'], 1);
      expect(map['cipher'], 'aes-256-cbc');
      expect(map['kdf'], 'pbkdf2-hmac-sha256');
      expect(map['iterations'], BackupCrypto.kIterations);
      expect((map['salt'] as String).isNotEmpty, isTrue);
      expect((map['iv'] as String).isNotEmpty, isTrue);
      expect((map['mac'] as String).length, 64);
      expect((map['data'] as String).isNotEmpty, isTrue);
    });

    test('a wrong password is rejected', () {
      final String envelope = BackupCrypto.encryptJson(plain, 'right-password');
      expect(
        () => BackupCrypto.decryptJson(envelope, 'wrong-password'),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test('tampered ciphertext is caught by the MAC', () {
      final String envelope = BackupCrypto.encryptJson(plain, 'right-password');
      final Map<String, dynamic> map = jsonDecode(envelope) as Map<String, dynamic>;
      final String data = map['data'] as String;
      final String flipped = (data[0] == 'A' ? 'B' : 'A') + data.substring(1);
      map['data'] = flipped;
      expect(
        () => BackupCrypto.decryptJson(jsonEncode(map), 'right-password'),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test('a damaged MAC is rejected', () {
      final String envelope = BackupCrypto.encryptJson(plain, 'right-password');
      final Map<String, dynamic> map = jsonDecode(envelope) as Map<String, dynamic>;
      map['mac'] = List<String>.filled(64, '0').join();
      expect(
        () => BackupCrypto.decryptJson(jsonEncode(map), 'right-password'),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test('files that are not backups are rejected before any work', () {
      expect(
        () => BackupCrypto.decryptJson('hello', 'pw'),
        throwsA(isA<BackupCryptoException>()),
      );
      expect(
        () => BackupCrypto.decryptJson('[]', 'pw'),
        throwsA(isA<BackupCryptoException>()),
      );
      expect(
        () => BackupCrypto.decryptJson('{"format":"lobbyledger-backup","cipher":"rot13"}', 'pw'),
        throwsA(isA<BackupCryptoException>()),
      );
    });

    test('an empty JSON object still round trips', () {
      final String envelope = BackupCrypto.encryptJson('{}', 'pw-12345678');
      expect(BackupCrypto.decryptJson(envelope, 'pw-12345678'), '{}');
    });
  });
}
