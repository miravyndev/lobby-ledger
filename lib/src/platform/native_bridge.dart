// Thin wrapper over the Android MethodChannel (LedgerBridge.kt): share a
// file, pick a file, show the biometric prompt and open a web link. On any
// platform or state where the channel is missing, every call fails softly and
// returns null/false so the UI can show its own message.

import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('dev.miravyndev.lobbyledger/native');

  static Future<bool> shareFile(String path, {String mime = 'application/octet-stream', String title = ''}) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('shareFile', <String, Object?>{
        'path': path,
        'mime': mime,
        'title': title,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> pickFile() async {
    try {
      return await _channel.invokeMethod<String>('pickFile');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> authenticate({String title = '', String subtitle = ''}) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('authenticate', <String, Object?>{
        'title': title,
        'subtitle': subtitle,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> biometricAvailable() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('biometricAvailable');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openUrl(String url) async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('openUrl', <String, Object?>{'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
