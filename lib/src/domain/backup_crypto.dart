// Password-locked backup files.
//
// The JSON snapshot is encrypted with AES-256-CBC (PKCS7 padding) under a key
// derived from the password with PBKDF2-HMAC-SHA256 (15,000 rounds, 16-byte
// salt). A separate HMAC-SHA256 over the IV and ciphertext is stored next to
// it, so a wrong password or a damaged file is detected before anything is
// restored.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

class BackupCryptoException implements Exception {
  const BackupCryptoException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupCrypto {
  static const int kIterations = 15000;
  static const String kFormat = 'lobbyledger-backup';

  static Uint8List _randomBytes(int length) {
    final Random rng = Random.secure();
    final Uint8List out = Uint8List(length);
    for (int i = 0; i < length; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }

  /// PBKDF2-HMAC-SHA256, first 32-byte block.
  static Uint8List deriveKey(String password, Uint8List salt, int iterations) {
    final Hmac hmac = Hmac(sha256, utf8.encode(password));
    Uint8List block = Uint8List.fromList(<int>[...salt, 0, 0, 0, 1]);
    Uint8List u = Uint8List.fromList(hmac.convert(block).bytes);
    final Uint8List result = Uint8List.fromList(u);
    for (int i = 1; i < iterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (int j = 0; j < result.length; j++) {
        result[j] = result[j] ^ u[j];
      }
    }
    return result;
  }

  static String _mac(String ivBase64, String dataBase64, Uint8List key) {
    final Hmac hmac = Hmac(sha256, sha256.convert(<int>[...key, 0x6d, 0x61, 0x63]).bytes);
    return hmac.convert(utf8.encode('$ivBase64.$dataBase64')).toString();
  }

  /// Encrypts [plainJson] and returns the envelope to write to a .llb file.
  static String encryptJson(String plainJson, String password) {
    final Uint8List salt = _randomBytes(16);
    final Uint8List ivBytes = _randomBytes(16);
    final Uint8List key = deriveKey(password, salt, kIterations);
    final enc.Encrypter encrypter = enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.cbc));
    final enc.Encrypted encrypted = encrypter.encrypt(plainJson, iv: enc.IV(ivBytes));
    final String dataBase64 = base64Encode(encrypted.bytes);
    final String ivBase64 = base64Encode(ivBytes);
    return jsonEncode(<String, Object?>{
      'format': kFormat,
      'version': 1,
      'cipher': 'aes-256-cbc',
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': kIterations,
      'salt': base64Encode(salt),
      'iv': ivBase64,
      'mac': _mac(ivBase64, dataBase64, key),
      'data': dataBase64,
    });
  }

  /// Decrypts a .llb envelope back to the JSON snapshot. Throws
  /// [BackupCryptoException] when the file is not an envelope or the password
  /// is wrong.
  static String decryptJson(String envelopeText, String password) {
    Map<String, dynamic> map;
    try {
      final dynamic decoded = jsonDecode(envelopeText);
      if (decoded is! Map) {
        throw const FormatException('envelope');
      }
      map = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw const BackupCryptoException('Not an encrypted Lobby Ledger backup');
    }
    if (map['format'] != kFormat || map['cipher'] != 'aes-256-cbc') {
      throw const BackupCryptoException('Not an encrypted Lobby Ledger backup');
    }
    try {
      final Uint8List salt = base64Decode(map['salt'] as String);
      final Uint8List ivBytes = base64Decode(map['iv'] as String);
      final String dataBase64 = map['data'] as String;
      final String mac = map['mac'] as String;
      final int iterations = (map['iterations'] as num?)?.toInt() ?? kIterations;
      final Uint8List key = deriveKey(password, salt, iterations);
      if (_mac(map['iv'] as String, dataBase64, key) != mac) {
        throw const BackupCryptoException('Wrong password or damaged file');
      }
      final enc.Encrypter encrypter = enc.Encrypter(enc.AES(enc.Key(key), mode: enc.AESMode.cbc));
      final String plain = encrypter.decrypt(enc.Encrypted.fromBase64(dataBase64), iv: enc.IV(ivBytes));
      return plain;
    } on BackupCryptoException {
      rethrow;
    } catch (_) {
      throw const BackupCryptoException('Wrong password or damaged file');
    }
  }
}
