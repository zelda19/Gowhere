import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workspace_models.dart';

abstract class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: true),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemberSessionStore {
  MemberSessionStore({SecureKeyValueStore? secureStorage})
    : _secure = secureStorage ?? FlutterSecureKeyValueStore();

  final SecureKeyValueStore _secure;

  static String sessionKey(String shareCode) => 'gowhere:session:$shareCode';

  Future<StoredMemberSession?> readSession(String shareCode) async {
    final key = sessionKey(shareCode);
    try {
      final secureRaw = await _secure.read(key);
      if (secureRaw != null && secureRaw.isNotEmpty) {
        final decoded = jsonDecode(secureRaw);
        if (decoded is Map<String, dynamic>) {
          return StoredMemberSession.fromJson(decoded);
        }
        await _secure.delete(key);
      }
    } catch (_) {
      await _safeDelete(key);
    }

    // One-time migration from legacy plaintext SharedPreferences storage.
    final prefs = await SharedPreferences.getInstance();
    final legacyRaw = prefs.getString(key);
    if (legacyRaw == null || legacyRaw.isEmpty) return null;

    try {
      final decoded = jsonDecode(legacyRaw);
      if (decoded is Map<String, dynamic>) {
        final session = StoredMemberSession.fromJson(decoded);
        await writeSession(shareCode, session);
        await prefs.remove(key);
        return session;
      }
    } catch (_) {
      // Corrupt legacy entry; remove below.
    }
    await prefs.remove(key);
    return null;
  }

  Future<void> writeSession(
    String shareCode,
    StoredMemberSession session,
  ) async {
    final key = sessionKey(shareCode);
    await _secure.write(key, jsonEncode(session.toJson()));
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(key)) {
      await prefs.remove(key);
    }
  }

  Future<void> deleteSession(String shareCode) async {
    final key = sessionKey(shareCode);
    await _safeDelete(key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _secure.delete(key);
    } catch (_) {
      // Ignore secure keystore deletion error on corrupted state.
    }
  }
}
