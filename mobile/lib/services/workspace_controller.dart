import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/workspace_models.dart';
import 'gowhere_api.dart';
import 'local_store.dart';
import 'realtime_sync.dart';

class WorkspaceController extends ChangeNotifier {
  WorkspaceController({
    required this.shareCode,
    required this.api,
    required this.localStore,
    this.enableRealtime = true,
  }) {
    if (enableRealtime) {
      _realtimeSync = WorkspaceRealtimeSync(
        shareCode: shareCode,
        onWorkspaceUpdated: () {
          if (!_disposed) {
            refresh(promptIfMissing: false, silent: true);
          }
        },
      );
    }
  }

  final String shareCode;
  final GoWhereApi api;
  final LocalStore localStore;
  final bool enableRealtime;

  WorkspacePayload? _confirmedPayload;
  final Map<String, Vote?> _optimisticVotes = {};
  final Set<String> _pendingVotePlaceIds = {};

  Member? _activeMember;
  String? _sessionToken;
  String? _pendingRecoveryCode;
  bool _loading = true;
  String? _error;
  bool _disposed = false;
  int _fetchGeneration = 0;

  WorkspaceRealtimeSync? _realtimeSync;

  WorkspacePayload? get confirmedPayload => _confirmedPayload;
  Member? get activeMember => _activeMember;
  String? get sessionToken => _sessionToken;
  String? get pendingRecoveryCode => _pendingRecoveryCode;
  bool get loading => _loading;
  String? get error => _error;
  ValueListenable<bool>? get isLiveListenable => _realtimeSync?.isLive;
  Set<String> get pendingVotePlaceIds => Set.unmodifiable(_pendingVotePlaceIds);

  /// Effective payload merging confirmed server state with in-flight optimistic votes.
  /// Unconfirmed optimistic votes are never written into LocalStore cache.
  WorkspacePayload? get payload {
    final base = _confirmedPayload;
    if (base == null || _optimisticVotes.isEmpty) return base;

    final mergedVotes = List<Vote>.from(base.votes);
    for (final entry in _optimisticVotes.entries) {
      final parts = entry.key.split('|');
      if (parts.length != 3) continue;
      final outingId = parts[0];
      final placeId = parts[1];
      final memberId = parts[2];
      mergedVotes.removeWhere(
        (v) =>
            v.outingId == outingId &&
            v.placeId == placeId &&
            v.memberId == memberId,
      );
      if (entry.value != null) {
        mergedVotes.add(entry.value!);
      }
    }

    return WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places,
      placeVisits: base.placeVisits,
      outings: base.outings,
      rsvps: base.rsvps,
      votes: mergedVotes,
    );
  }

  static String _voteKey(String outingId, String placeId, String memberId) =>
      '$outingId|$placeId|$memberId';

  void clearPendingRecoveryCode() {
    if (_pendingRecoveryCode == null) return;
    _pendingRecoveryCode = null;
    _notify();
  }

  void setPendingRecoveryCode(String? code) {
    _pendingRecoveryCode = code;
    _notify();
  }

  /// Returns whether the caller should prompt the member picker.
  Future<({bool shouldPromptMember, String? errorMessage})> refresh({
    bool promptIfMissing = false,
    bool silent = false,
  }) async {
    final generation = ++_fetchGeneration;

    if (!silent && _confirmedPayload == null) {
      final cached = await localStore.readCachedWorkspace(shareCode);
      final session = await localStore.readSession(shareCode);
      if (_disposed || generation != _fetchGeneration) {
        return (shouldPromptMember: false, errorMessage: null);
      }
      if (cached != null) {
        _confirmedPayload = cached;
        if (session != null && session.sessionToken != null) {
          final restored = _findMember(cached.members, session.memberId);
          if (restored != null) {
            _activeMember = restored;
            _sessionToken = session.sessionToken;
          }
        }
        _loading = false;
        _error = null;
        _notify();
      } else {
        _loading = true;
        _error = null;
        _notify();
      }
    } else if (!silent) {
      _error = null;
      _notify();
    }

    try {
      final fresh = await api.fetchWorkspace(shareCode);
      final session = await localStore.readSession(shareCode);
      if (_disposed || generation != _fetchGeneration) {
        return (shouldPromptMember: false, errorMessage: null);
      }

      Member? restored;
      String? restoredToken;
      if (session != null && session.sessionToken != null) {
        restored = _findMember(fresh.members, session.memberId);
        if (restored != null) {
          restoredToken = session.sessionToken;
        } else {
          // Member was removed on server; drop revoked local credential.
          await localStore.deleteSession(shareCode);
        }
      }

      _confirmedPayload = fresh;
      if (restored != null) {
        _activeMember = restored;
        _sessionToken = restoredToken;
      } else if (_activeMember != null &&
          _findMember(fresh.members, _activeMember!.id) == null) {
        _activeMember = null;
        _sessionToken = null;
      }
      _loading = false;
      _error = null;
      _notify();

      await localStore.writeCachedWorkspace(shareCode, fresh);
      _realtimeSync?.start();

      if (_activeMember != null && _sessionToken != null) {
        await _persistMember(fresh.workspace, _activeMember!, _sessionToken!);
        return (shouldPromptMember: false, errorMessage: null);
      }
      return (shouldPromptMember: promptIfMissing, errorMessage: null);
    } on ApiException catch (e) {
      if (_disposed || generation != _fetchGeneration) {
        return (shouldPromptMember: false, errorMessage: null);
      }
      if (!silent) {
        _error = e.message;
        _loading = false;
        _notify();
        return (
          shouldPromptMember: false,
          errorMessage: _confirmedPayload != null ? e.message : null,
        );
      }
      return (shouldPromptMember: false, errorMessage: null);
    }
  }

  Future<void> setAuthenticatedMember({
    required Member member,
    required String? sessionToken,
    String? recoveryCode,
  }) async {
    final base = _confirmedPayload;
    _activeMember = member;
    _sessionToken = sessionToken;
    if (recoveryCode != null && recoveryCode.isNotEmpty) {
      _pendingRecoveryCode = recoveryCode;
    }
    if (base != null && !base.members.any((m) => m.id == member.id)) {
      _confirmedPayload = WorkspacePayload(
        workspace: base.workspace,
        members: [...base.members, member],
        places: base.places,
        placeVisits: base.placeVisits,
        outings: base.outings,
        rsvps: base.rsvps,
        votes: base.votes,
      );
    }
    _notify();

    if (base != null && sessionToken != null && sessionToken.isNotEmpty) {
      await _persistMember(base.workspace, member, sessionToken);
    }
  }

  Future<void> handleUnauthorized() async {
    _activeMember = null;
    _sessionToken = null;
    _optimisticVotes.clear();
    _pendingVotePlaceIds.clear();
    await localStore.deleteSession(shareCode);
    _notify();
  }

  Future<String> rotateRecoveryCode() async {
    final nextCode = await api.rotateRecoveryCode(
      shareCode: shareCode,
      sessionToken: _sessionToken,
    );
    _pendingRecoveryCode = nextCode;
    _notify();
    return nextCode;
  }

  Future<void> forgetBoard() async {
    final token = _sessionToken;
    if (token != null && token.isNotEmpty) {
      try {
        await api.revokeCurrentSession(
          shareCode: shareCode,
          sessionToken: token,
        );
      } catch (_) {
        // Always wipe local state even if offline.
      }
    }
    _activeMember = null;
    _sessionToken = null;
    _optimisticVotes.clear();
    _pendingVotePlaceIds.clear();
    await localStore.forgetBoard(shareCode);
    _notify();
  }

  void applyPlaceDeleted(String deletedId) {
    final base = _confirmedPayload;
    if (base == null) return;
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places.where((p) => p.id != deletedId).toList(),
      placeVisits: base.placeVisits
          .where((v) => v.placeId != deletedId)
          .toList(),
      outings: base.outings,
      rsvps: base.rsvps,
      votes: base.votes.where((v) => v.placeId != deletedId).toList(),
    );
    _persistConfirmedCache();
    _notify();
  }

  void applyPlaceSaved(Place savedPlace, {PlaceVisit? visit}) {
    final base = _confirmedPayload;
    if (base == null) return;
    var nextVisits = base.placeVisits;
    if (visit != null) {
      nextVisits = [
        visit,
        ...base.placeVisits.where(
          (v) => !(v.placeId == visit.placeId && v.memberId == visit.memberId),
        ),
      ];
    }
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: [savedPlace, ...base.places.where((p) => p.id != savedPlace.id)],
      placeVisits: nextVisits,
      outings: base.outings,
      rsvps: base.rsvps,
      votes: base.votes,
    );
    _persistConfirmedCache();
    _notify();
  }

  void applyVisitUpdate(String placeId, String memberId, PlaceVisit? visit) {
    final base = _confirmedPayload;
    if (base == null) return;
    final remaining = base.placeVisits
        .where((v) => !(v.placeId == placeId && v.memberId == memberId))
        .toList();
    if (visit != null) remaining.add(visit);
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places,
      placeVisits: remaining,
      outings: base.outings,
      rsvps: base.rsvps,
      votes: base.votes,
    );
    _persistConfirmedCache();
    _notify();
  }

  void applyOutingUpdate(Outing outing) {
    final base = _confirmedPayload;
    if (base == null) return;
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places,
      placeVisits: base.placeVisits,
      outings: [outing, ...base.outings.where((o) => o.id != outing.id)],
      rsvps: base.rsvps,
      votes: base.votes,
    );
    _persistConfirmedCache();
    _notify();
  }

  void applyRsvpUpdate(Rsvp rsvp) {
    final base = _confirmedPayload;
    if (base == null) return;
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places,
      placeVisits: base.placeVisits,
      outings: base.outings,
      rsvps: [
        rsvp,
        ...base.rsvps.where(
          (r) => !(r.outingId == rsvp.outingId && r.memberId == rsvp.memberId),
        ),
      ],
      votes: base.votes,
    );
    _persistConfirmedCache();
    _notify();
  }

  void applyConfirmedVote(
    String outingId,
    String placeId,
    String memberId,
    Vote? vote,
  ) {
    final base = _confirmedPayload;
    if (base == null) return;
    _optimisticVotes.remove(_voteKey(outingId, placeId, memberId));
    final remaining = base.votes
        .where(
          (v) =>
              !(v.outingId == outingId &&
                  v.placeId == placeId &&
                  v.memberId == memberId),
        )
        .toList();
    if (vote != null) remaining.add(vote);
    _confirmedPayload = WorkspacePayload(
      workspace: base.workspace,
      members: base.members,
      places: base.places,
      placeVisits: base.placeVisits,
      outings: base.outings,
      rsvps: base.rsvps,
      votes: remaining,
    );
    _persistConfirmedCache();
    _notify();
  }

  /// Centralized optimistic vote handler: keeps optimistic votes out of cache
  /// until confirmed by the server, rolls back cleanly on failure, and clears
  /// revoked sessions on 401.
  Future<({Vote? vote, String? error, bool unauthorized})> setVote({
    required Outing outing,
    required String placeId,
    required String? voteType,
  }) async {
    final member = _activeMember;
    if (member == null ||
        outing.status != 'open' ||
        _pendingVotePlaceIds.contains(placeId)) {
      return (vote: null, error: null, unauthorized: false);
    }

    final key = _voteKey(outing.id, placeId, member.id);
    final optimisticVote = voteType == null
        ? null
        : Vote(
            outingId: outing.id,
            placeId: placeId,
            memberId: member.id,
            voteType: voteType,
            createdAt: DateTime.now().toUtc().toIso8601String(),
          );

    HapticFeedback.selectionClick();
    _pendingVotePlaceIds.add(placeId);
    _optimisticVotes[key] = optimisticVote;
    _notify();

    try {
      final confirmed = await api.setVote(
        shareCode: shareCode,
        outingId: outing.id,
        sessionToken: _sessionToken,
        placeId: placeId,
        voteType: voteType,
      );
      _optimisticVotes.remove(key);
      applyConfirmedVote(outing.id, placeId, member.id, confirmed);
      return (vote: confirmed, error: null, unauthorized: false);
    } on UnauthorizedException catch (e) {
      _optimisticVotes.remove(key);
      await handleUnauthorized();
      return (vote: null, error: e.message, unauthorized: true);
    } on ApiException catch (e) {
      _optimisticVotes.remove(key);
      _notify();
      return (vote: null, error: e.message, unauthorized: false);
    } finally {
      _pendingVotePlaceIds.remove(placeId);
    }
  }

  void _persistConfirmedCache() {
    final base = _confirmedPayload;
    if (base != null) {
      localStore.writeCachedWorkspace(shareCode, base);
    }
  }

  Future<void> _persistMember(
    Workspace workspace,
    Member member,
    String token,
  ) async {
    await localStore.writeSession(
      workspace.shareCode,
      StoredMemberSession(
        workspaceId: workspace.id,
        memberId: member.id,
        sessionToken: token,
      ),
    );
    await localStore.upsertRecentBoard(
      RecentBoard(
        shareCode: workspace.shareCode,
        name: workspace.name,
        memberName: member.displayName,
        visitedAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Member? _findMember(List<Member> members, String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _realtimeSync?.dispose();
    super.dispose();
  }
}
