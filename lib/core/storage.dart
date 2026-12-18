import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'config.dart';

/// Thin wrapper over secure storage. Also used from the background isolate.
class Storage {
  static const _s = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<String?> get token => _s.read(key: 'token');
  static Future<void> setToken(String? v) async =>
      v == null ? _s.delete(key: 'token') : _s.write(key: 'token', value: v);

  static Future<Map<String, dynamic>?> get user async {
    final raw = await _s.read(key: 'user');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setUser(Map<String, dynamic>? v) async => v == null
      ? _s.delete(key: 'user')
      : _s.write(key: 'user', value: jsonEncode(v));

  static Future<int?> get sessionId async {
    final v = await _s.read(key: 'session_id');
    return v == null ? null : int.tryParse(v);
  }

  static Future<DateTime?> get clockInAt async {
    final v = await _s.read(key: 'clock_in_at');
    return v == null ? null : DateTime.tryParse(v);
  }

  static Future<void> setSession(int id, DateTime clockInAt) async {
    await _s.write(key: 'session_id', value: '$id');
    await _s.write(key: 'clock_in_at', value: clockInAt.toUtc().toIso8601String());
  }

  static Future<void> clearSession() async {
    await _s.delete(key: 'session_id');
    await _s.delete(key: 'clock_in_at');
  }

  static Future<bool> get consentGiven async =>
      (await _s.read(key: 'consent')) == '1';
  static Future<void> setConsent() => _s.write(key: 'consent', value: '1');

  static Future<String> get apiUrl async {
    final savedUrl = await _s.read(key: 'api_url');
    if (savedUrl == null) return AppConfig.defaultBaseUrl;

    final savedUri = Uri.tryParse(savedUrl);
    final defaultUri = Uri.tryParse(AppConfig.defaultBaseUrl);
    final host = savedUri?.host.toLowerCase();
    final isDevelopmentUrl = savedUri != null &&
      (const {'localhost', '127.0.0.1', '::1', '10.0.2.2'}.contains(host) ||
        host?.endsWith('.local') == true ||
        _isPrivateIpv4(host));
    final isDevelopmentHost = host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '10.0.2.2';
    if (isDevelopmentHost && defaultUri != null) {
      await _s.write(key: 'api_url', value: AppConfig.defaultBaseUrl);
      return AppConfig.defaultBaseUrl;
    }

    if (kReleaseMode && isDevelopmentUrl && defaultUri?.scheme == 'https') {
      await _s.write(key: 'api_url', value: AppConfig.defaultBaseUrl);
      return AppConfig.defaultBaseUrl;
    }

    return savedUrl;
  }

  static bool _isPrivateIpv4(String? host) {
    if (host == null) return false;
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((part) => part == null || part < 0 || part > 255)) {
      return false;
    }
    return octets[0] == 10 ||
        (octets[0] == 172 && octets[1]! >= 16 && octets[1]! <= 31) ||
        (octets[0] == 192 && octets[1] == 168) ||
        (octets[0] == 169 && octets[1] == 254);
  }

  static Future<void> setApiUrl(String v) async {
    var url = v.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    await _s.write(key: 'api_url', value: url);
  }
}
