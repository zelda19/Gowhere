import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/workspace_models.dart';
import 'member_session_store.dart';

class LocalStore {
  LocalStore({
    MemberSessionStore? sessionStore,
    DateTime Function()? clock,
    this.cacheTtl = const Duration(hours: 24),
  }) : _sessionStore = sessionStore ?? MemberSessionStore(),
       _clock = clock ?? DateTime.now;

  static const String _recentBoardsKey = 'gowhere:recent-boards';
  static const int _cacheEnvelopeVersion = 1;

  final MemberSessionStore _sessionStore;
  final DateTime Function() _clock;
  final Duration cacheTtl;

  static String _cacheKey(String shareCode) => 'gowhere:cache:$shareCode';

  Future<WorkspacePayload?> readCachedWorkspace(String shareCode) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _cacheKey(shareCode);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await prefs.remove(key);
        return null;
      }
      // Support TTL envelope and treat legacy unwrapped entries as stale after read.
      if (decoded['version'] == _cacheEnvelopeVersion &&
          decoded['payload'] is Map<String, dynamic>) {
        final cachedAtRaw = decoded['cachedAt'] as String?;
        final cachedAt = cachedAtRaw != null
            ? DateTime.tryParse(cachedAtRaw)
            : null;
        if (cachedAt == null ||
            _clock().toUtc().difference(cachedAt.toUtc()) > cacheTtl) {
          await prefs.remove(key);
          return null;
        }
        return WorkspacePayload.fromJson(
          decoded['payload'] as Map<String, dynamic>,
        );
      }
      // Legacy unversioned cache entry: drop to avoid serving stale pre-auth data.
      await prefs.remove(key);
      return null;
    } catch (_) {
      await prefs.remove(key);
      return null;
    }
  }

  Future<void> writeCachedWorkspace(
    String shareCode,
    WorkspacePayload payload,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final envelope = {
      'version': _cacheEnvelopeVersion,
      'cachedAt': _clock().toUtc().toIso8601String(),
      'payload': payload.toJson(),
    };
    await prefs.setString(_cacheKey(shareCode), jsonEncode(envelope));
  }

  Future<void> clearCachedWorkspace(String shareCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey(shareCode));
  }

  Future<StoredMemberSession?> readSession(String shareCode) =>
      _sessionStore.readSession(shareCode);

  Future<void> writeSession(String shareCode, StoredMemberSession session) =>
      _sessionStore.writeSession(shareCode, session);

  Future<void> deleteSession(String shareCode) =>
      _sessionStore.deleteSession(shareCode);

  Future<List<RecentBoard>> readRecentBoards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_recentBoardsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RecentBoard.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> upsertRecentBoard(RecentBoard entry) async {
    final existing = await readRecentBoards();
    final filtered = existing
        .where((b) => b.shareCode != entry.shareCode)
        .toList();
    final next = [entry, ...filtered].take(12).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recentBoardsKey,
      jsonEncode(next.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> forgetBoard(String shareCode) async {
    await _sessionStore.deleteSession(shareCode);
    await clearCachedWorkspace(shareCode);
    final prefs = await SharedPreferences.getInstance();
    final existing = await readRecentBoards();
    final next = existing.where((b) => b.shareCode != shareCode).toList();
    await prefs.setString(
      _recentBoardsKey,
      jsonEncode(next.map((b) => b.toJson()).toList()),
    );
  }
}
