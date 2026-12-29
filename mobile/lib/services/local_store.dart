import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workspace_models.dart';

class LocalStore {
  static const String _recentBoardsKey = 'gowhere:recent-boards';

  static String _sessionKey(String shareCode) => 'gowhere:session:$shareCode';
  static String _cacheKey(String shareCode) => 'gowhere:cache:$shareCode';

  Future<WorkspacePayload?> readCachedWorkspace(String shareCode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey(shareCode));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WorkspacePayload.fromJson(decoded);
      }
      return null;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('LocalStore.readCachedWorkspace failed: $error');
      }
      return null;
    }
  }

  Future<void> writeCachedWorkspace(
    String shareCode,
    WorkspacePayload payload,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(shareCode), jsonEncode(payload.toJson()));
  }

  Future<StoredMemberSession?> readSession(String shareCode) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey(shareCode));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StoredMemberSession.fromJson(decoded);
      }
      return null;
    } catch (error) {
      if (kDebugMode) debugPrint('LocalStore.readSession failed: $error');
      return null;
    }
  }

  Future<void> writeSession(
    String shareCode,
    StoredMemberSession session,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey(shareCode), jsonEncode(session.toJson()));
  }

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
    } catch (error) {
      if (kDebugMode) debugPrint('LocalStore.readRecentBoards failed: $error');
      return const [];
    }
  }

  Future<void> upsertRecentBoard(RecentBoard entry) async {
    final existing = await readRecentBoards();
    final filtered =
        existing.where((b) => b.shareCode != entry.shareCode).toList();
    final next = [entry, ...filtered].take(12).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recentBoardsKey,
      jsonEncode(next.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> forgetBoard(String shareCode) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await readRecentBoards();
    final filtered =
        existing.where((b) => b.shareCode != shareCode).toList();
    await prefs.setString(
      _recentBoardsKey,
      jsonEncode(filtered.map((b) => b.toJson()).toList()),
    );
    await prefs.remove(_sessionKey(shareCode));
    await prefs.remove(_cacheKey(shareCode));
  }
}
