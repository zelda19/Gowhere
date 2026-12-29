import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_env.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/local_store.dart';
import '../services/realtime_sync.dart';
import '../theme/gowhere_theme.dart';
import '../utils/outing_logic.dart';
import '../utils/place_filters.dart';
import '../utils/share_intent.dart';
import '../widgets/crow_mascot.dart';
import '../widgets/diary_tab.dart';
import '../widgets/editorial_ui.dart';
import '../widgets/filter_bar.dart';
import '../widgets/floating_nav_dock.dart';
import '../widgets/map_tab.dart';
import '../widgets/member_picker_sheet.dart';
import '../widgets/outing_banner.dart';
import '../widgets/outing_poll_sheet.dart';
import '../widgets/place_card.dart';
import '../widgets/place_form_sheet.dart';
import '../widgets/spinner_sheet.dart';
import '../widgets/spot_detail_sheet.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.shareCode,
    required this.api,
    required this.localStore,
    this.initialSharedSpot,
  });

  final String shareCode;
  final GoWhereApi api;
  final LocalStore localStore;
  final SharedSpotDraft? initialSharedSpot;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final TextEditingController _searchController = TextEditingController();

  WorkspacePayload? _payload;
  Member? _activeMember;
  BoardMode _mode = BoardMode.eat;
  int _tabIndex = 0;
  bool _mapMounted = false;
  PlaceFilterState _filters = const PlaceFilterState();
  bool _loading = true;
  String? _error;
  WorkspaceRealtimeSync? _realtimeSync;
  final Set<String> _pendingVotePlaceIds = {};
  bool _handledSharedSpot = false;

  @override
  void initState() {
    super.initState();
    _realtimeSync = WorkspaceRealtimeSync(
      shareCode: widget.shareCode,
      onWorkspaceUpdated: () {
        if (!mounted) return;
        _loadWorkspace(promptIfMissing: false, silent: true);
      },
    );
    _loadWorkspace(promptIfMissing: true);
  }

  @override
  void dispose() {
    _realtimeSync?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkspace({
    bool promptIfMissing = false,
    bool silent = false,
  }) async {
    if (!silent && _payload == null) {
      final cached = await widget.localStore.readCachedWorkspace(
        widget.shareCode,
      );
      final session = await widget.localStore.readSession(widget.shareCode);
      if (cached != null && mounted) {
        Member? restored;
        if (session != null) {
          for (final m in cached.members) {
            if (m.id == session.memberId) {
              restored = m;
              break;
            }
          }
        }
        setState(() {
          _payload = cached;
          _activeMember = restored ?? _activeMember;
          _loading = false;
          _error = null;
        });
      } else if (mounted) {
        setState(() {
          _loading = true;
          _error = null;
        });
      }
    } else if (!silent) {
      setState(() {
        _error = null;
      });
    }

    try {
      final payload = await widget.api.fetchWorkspace(widget.shareCode);
      final session = await widget.localStore.readSession(widget.shareCode);
      Member? restored;
      if (session != null) {
        for (final m in payload.members) {
          if (m.id == session.memberId) {
            restored = m;
            break;
          }
        }
      }

      if (!mounted) return;
      if (silent && _payload != null) _welcomeNewMembers(_payload!, payload);
      setState(() {
        _payload = payload;
        _activeMember = restored ?? _activeMember;
        _loading = false;
      });

      widget.localStore.writeCachedWorkspace(widget.shareCode, payload);
      _realtimeSync?.start();

      if (_activeMember != null) {
        await _persistMember(payload.workspace, _activeMember!);
        _maybeOpenSharedSpotForm();
      } else if (promptIfMissing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openMemberPicker(canClose: false);
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (!silent) {
        if (_payload != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  void _welcomeNewMembers(WorkspacePayload previous, WorkspacePayload current) {
    if (current.members.length <= previous.members.length ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    final known = previous.members.map((member) => member.id).toSet();
    final joined = current.members.where(
      (member) => !known.contains(member.id),
    );
    if (joined.isEmpty) return;
    final message = joined.length == 1
        ? '${joined.first.displayName} joined the board'
        : '${joined.length} people joined the board';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: GoWhereColors.card,
        content: Row(
          children: [
            const CrowMascot(
              size: 50,
              mood: CrowMood.waving,
              interactive: false,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _updateCacheSilently(WorkspacePayload payload) {
    widget.localStore.writeCachedWorkspace(widget.shareCode, payload);
  }

  Future<void> _persistMember(Workspace workspace, Member member) async {
    await widget.localStore.writeSession(
      workspace.shareCode,
      StoredMemberSession(workspaceId: workspace.id, memberId: member.id),
    );
    await widget.localStore.upsertRecentBoard(
      RecentBoard(
        shareCode: workspace.shareCode,
        name: workspace.name,
        memberName: member.displayName,
        visitedAt: DateTime.now().toIso8601String(),
      ),
    );
  }

  Future<Member?> _openMemberPicker({required bool canClose}) async {
    final payload = _payload;
    if (payload == null) return null;

    final picked = await showMemberPickerSheet(
      context: context,
      shareCode: widget.shareCode,
      members: payload.members,
      api: widget.api,
      activeMember: _activeMember,
      canClose: canClose,
    );

    if (!mounted) return null;
    if (picked == null) {
      if (!canClose) {
        Navigator.of(context).pop();
      }
      return null;
    }

    final exists = payload.members.any((m) => m.id == picked.id);
    setState(() {
      _activeMember = picked;
      if (!exists) {
        _payload = WorkspacePayload(
          workspace: payload.workspace,
          members: [...payload.members, picked],
          places: payload.places,
          placeVisits: payload.placeVisits,
          outings: payload.outings,
          rsvps: payload.rsvps,
          votes: payload.votes,
        );
      }
    });

    await _persistMember(payload.workspace, picked);
    return picked;
  }

  Future<Member?> _ensureActiveMember() async {
    if (_activeMember != null) return _activeMember;
    return _openMemberPicker(canClose: true);
  }

  Future<void> _copyShareLink() async {
    final url = '${AppEnv.apiBaseUrl}/w/${widget.shareCode}';
    try {
      await SharePlus.instance.share(ShareParams(text: url));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Board link copied to clipboard.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _applyPlaceFormResult(PlaceFormResult result) {
    final payload = _payload;
    if (payload == null) return;

    if (result.deletedPlaceId != null) {
      final deletedId = result.deletedPlaceId!;
      final nextPayload = WorkspacePayload(
        workspace: payload.workspace,
        members: payload.members,
        places: payload.places.where((p) => p.id != deletedId).toList(),
        placeVisits: payload.placeVisits
            .where((v) => v.placeId != deletedId)
            .toList(),
        outings: payload.outings,
        rsvps: payload.rsvps,
        votes: payload.votes.where((v) => v.placeId != deletedId).toList(),
      );
      setState(() => _payload = nextPayload);
      _updateCacheSilently(nextPayload);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Spot deleted.')));
      return;
    }

    final savedPlace = result.place;
    if (savedPlace == null) return;

    final nextPlaces = [
      savedPlace,
      ...payload.places.where((p) => p.id != savedPlace.id),
    ];
    var nextVisits = payload.placeVisits;
    if (result.visit != null) {
      final visit = result.visit!;
      nextVisits = [
        visit,
        ...payload.placeVisits.where(
          (v) => !(v.placeId == visit.placeId && v.memberId == visit.memberId),
        ),
      ];
    }

    final nextPayload = WorkspacePayload(
      workspace: payload.workspace,
      members: payload.members,
      places: nextPlaces,
      placeVisits: nextVisits,
      outings: payload.outings,
      rsvps: payload.rsvps,
      votes: payload.votes,
    );
    setState(() {
      _mode = savedPlace.boardMode;
      _payload = nextPayload;
    });
    _updateCacheSilently(nextPayload);

    if (result.warning != null && result.warning!.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.warning!)));
    }
  }

  void _applyVisitUpdate(String placeId, String memberId, PlaceVisit? visit) {
    final payload = _payload;
    if (payload == null) return;

    final remaining = payload.placeVisits
        .where((v) => !(v.placeId == placeId && v.memberId == memberId))
        .toList();
    if (visit != null) {
      remaining.add(visit);
    }

    final nextPayload = WorkspacePayload(
      workspace: payload.workspace,
      members: payload.members,
      places: payload.places,
      placeVisits: remaining,
      outings: payload.outings,
      rsvps: payload.rsvps,
      votes: payload.votes,
    );
    setState(() => _payload = nextPayload);
    _updateCacheSilently(nextPayload);
  }

  void _applyOutingUpdate(Outing outing) {
    final payload = _payload;
    if (payload == null) return;

    final nextPayload = WorkspacePayload(
      workspace: payload.workspace,
      members: payload.members,
      places: payload.places,
      placeVisits: payload.placeVisits,
      outings: [outing, ...payload.outings.where((o) => o.id != outing.id)],
      rsvps: payload.rsvps,
      votes: payload.votes,
    );
    setState(() => _payload = nextPayload);
    _updateCacheSilently(nextPayload);
  }

  void _applyRsvpUpdate(Rsvp rsvp) {
    final payload = _payload;
    if (payload == null) return;

    final nextPayload = WorkspacePayload(
      workspace: payload.workspace,
      members: payload.members,
      places: payload.places,
      placeVisits: payload.placeVisits,
      outings: payload.outings,
      rsvps: [
        rsvp,
        ...payload.rsvps.where(
          (r) => !(r.outingId == rsvp.outingId && r.memberId == rsvp.memberId),
        ),
      ],
      votes: payload.votes,
    );
    setState(() => _payload = nextPayload);
    _updateCacheSilently(nextPayload);
  }

  void _applyVoteUpdate(
    String outingId,
    String placeId,
    String memberId,
    Vote? vote,
  ) {
    final payload = _payload;
    if (payload == null) return;

    final remaining = payload.votes
        .where(
          (v) =>
              !(v.outingId == outingId &&
                  v.placeId == placeId &&
                  v.memberId == memberId),
        )
        .toList();
    if (vote != null) {
      remaining.add(vote);
    }

    final nextPayload = WorkspacePayload(
      workspace: payload.workspace,
      members: payload.members,
      places: payload.places,
      placeVisits: payload.placeVisits,
      outings: payload.outings,
      rsvps: payload.rsvps,
      votes: remaining,
    );
    setState(() => _payload = nextPayload);
    _updateCacheSilently(nextPayload);
  }

  Future<void> _openOutingPoll(Outing? outing) async {
    final member = await _ensureActiveMember();
    final payload = _payload;
    if (member == null || payload == null || !mounted) return;

    final action = await showOutingPollSheet(
      context: context,
      shareCode: widget.shareCode,
      mode: _mode,
      activeMember: member,
      members: payload.members,
      places: payload.places,
      outing: outing,
      rsvps: payload.rsvps,
      votes: payload.votes,
      api: widget.api,
      onOutingChanged: _applyOutingUpdate,
      onRsvpChanged: _applyRsvpUpdate,
      onVoteChanged: _applyVoteUpdate,
    );

    if (action?.logVisitPlace != null && mounted) {
      await _openSpotDetail(action!.logVisitPlace!);
    }
  }

  Future<void> _toggleCardUpvote(
    Outing outing,
    Place place,
    bool isUpvotedByMe,
  ) async {
    if (_pendingVotePlaceIds.contains(place.id) || outing.status != 'open') {
      return;
    }
    final member = await _ensureActiveMember();
    final payload = _payload;
    if (member == null || payload == null || !mounted) return;

    Vote? previousVote;
    for (final v in payload.votes) {
      if (v.outingId == outing.id &&
          v.placeId == place.id &&
          v.memberId == member.id) {
        previousVote = v;
        break;
      }
    }

    final nextType = isUpvotedByMe ? null : 'up';
    final optimisticVote = nextType == null
        ? null
        : Vote(
            outingId: outing.id,
            placeId: place.id,
            memberId: member.id,
            voteType: nextType,
            createdAt: DateTime.now().toIso8601String(),
          );

    HapticFeedback.selectionClick();
    _pendingVotePlaceIds.add(place.id);
    _applyVoteUpdate(outing.id, place.id, member.id, optimisticVote);

    try {
      final vote = await widget.api.setVote(
        shareCode: widget.shareCode,
        outingId: outing.id,
        memberId: member.id,
        placeId: place.id,
        voteType: nextType,
      );
      if (!mounted) return;
      _applyVoteUpdate(outing.id, place.id, member.id, vote);
    } on ApiException catch (e) {
      if (!mounted) return;
      _applyVoteUpdate(outing.id, place.id, member.id, previousVote);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      _pendingVotePlaceIds.remove(place.id);
    }
  }

  void _maybeOpenSharedSpotForm() {
    final draft = widget.initialSharedSpot;
    if (_handledSharedSpot || draft == null || !draft.hasSpotData) return;
    _handledSharedSpot = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openPlaceForm(
        initialName: draft.suggestedName,
        initialMapsUrl: draft.mapsUrl,
        initialSourceUrl: draft.sourceUrl,
      );
    });
  }

  Future<void> _openPlaceForm({
    Place? existingPlace,
    double? initialLat,
    double? initialLng,
    String? initialName,
    String? initialMapsUrl,
    String? initialSourceUrl,
  }) async {
    final member = await _ensureActiveMember();
    if (member == null || !mounted) return;

    final result = await showPlaceFormSheet(
      context: context,
      shareCode: widget.shareCode,
      memberId: member.id,
      initialMode: existingPlace?.boardMode ?? _mode,
      api: widget.api,
      existingPlace: existingPlace,
      initialLat: initialLat,
      initialLng: initialLng,
      initialName: initialName,
      initialMapsUrl: initialMapsUrl,
      initialSourceUrl: initialSourceUrl,
    );

    if (result == null || !mounted) return;
    _applyPlaceFormResult(result);
  }

  Future<void> _openSpotDetail(Place place) async {
    final member = await _ensureActiveMember();
    final payload = _payload;
    if (member == null || payload == null || !mounted) return;

    final visitsForPlace = payload.placeVisits
        .where((v) => v.placeId == place.id)
        .toList();

    final outing = activeOutingForMode(payload.outings, place.boardMode);
    SpotVoteState? voteState() {
      final current = _payload;
      if (current == null || outing == null) return null;
      final active = activeOutingForMode(current.outings, place.boardMode);
      if (active?.id != outing.id || active?.status != 'open') return null;
      final votes = current.votes.where(
        (vote) =>
            vote.outingId == outing.id &&
            vote.placeId == place.id &&
            vote.voteType == 'up',
      );
      return (
        upvoted: votes.any((vote) => vote.memberId == member.id),
        count: votes.length,
      );
    }

    final action = await showSpotDetailSheet(
      context: context,
      shareCode: widget.shareCode,
      place: place,
      activeMember: member,
      members: payload.members,
      visits: visitsForPlace,
      vote: voteState(),
      onVote: outing == null
          ? null
          : () async {
              final current = voteState();
              if (current == null) return null;
              await _toggleCardUpvote(outing, place, current.upvoted);
              return voteState();
            },
      api: widget.api,
    );

    if (action == null || !mounted) return;
    if (action.openEdit) {
      await _openPlaceForm(existingPlace: place);
      return;
    }
    if (action.visitUpdated) {
      _applyVisitUpdate(place.id, member.id, action.updatedVisit);
    }
  }

  Future<void> _openSpinner(List<Place> candidates) async {
    if (candidates.isEmpty) return;
    final winner = await showSpinnerSheet(
      context: context,
      candidates: candidates,
    );
    if (winner == null || !mounted) return;
    await _openSpotDetail(winner);
  }

  List<String> _availableTags(List<Place> modePlaces) {
    final tags = <String>{};
    for (final place in modePlaces) {
      for (final tag in place.tags) {
        tags.add(tag.toLowerCase());
      }
    }
    return tags.toList();
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: GoWhereColors.canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          payload?.workspace.name ?? 'CroWhere',
          style: textTheme.titleLarge,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_activeMember != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: InkWell(
                onTap: () => _openMemberPicker(canClose: true),
                borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: GoWhereColors.mist,
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                    border: Border.all(color: GoWhereColors.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: parseAvatarColor(
                          _activeMember!.avatarColor,
                          _activeMember!.displayName,
                        ),
                        child: Text(
                          _activeMember!.displayName.isNotEmpty
                              ? _activeMember!.displayName.characters.first
                                    .toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 64),
                        child: Text(
                          _activeMember!.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: GoWhereColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: _copyShareLink,
            tooltip: 'Copy board link',
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _boardControls(List<Place> filtered, {required bool showGroupPoll}) {
    final toggle = SlidingPillToggle<BoardMode>(
      compact: true,
      options: const [
        SlidingPillOption(value: BoardMode.eat, label: 'Eat'),
        SlidingPillOption(value: BoardMode.trip, label: 'Trip'),
      ],
      selected: _mode,
      onChanged: (next) => setState(() => _mode = next),
    );
    final actions = Wrap(
      spacing: 6,
      children: [
        if (showGroupPoll)
          _CompactActionPill(
            icon: const Icon(
              Icons.groups_outlined,
              size: 15,
              color: GoWhereColors.primary,
            ),
            label: 'Group poll',
            onTap: () => _openOutingPoll(null),
          ),
        _CompactActionPill(
          icon: filtered.isEmpty
              ? null
              : Transform.translate(
                  offset: const Offset(0, -3),
                  child: const CrowMascot(
                    size: 36,
                    mood: CrowMood.perched,
                    interactive: false,
                  ),
                ),
          label: 'Spin',
          onTap: filtered.isEmpty ? null : () => _openSpinner(filtered),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Reserve a row for the actions when both labels need more room.
        final minToggle = (MediaQuery.textScalerOf(context).scale(13.5) * 6)
            .clamp(81.0, 144.0);
        const actionWidth = 208.0;
        final toggleWidth = showGroupPoll
            ? (constraints.maxWidth - actionWidth).clamp(minToggle, 144.0)
            : 144.0;
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 6,
          children: [
            SizedBox(width: toggleWidth, child: toggle),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _payload == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: GoWhereColors.error,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: 160,
                child: ElevatedButton(
                  onPressed: () => _loadWorkspace(promptIfMissing: true),
                  child: const Text('Retry'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final payload = _payload!;
    final modePlaces = payload.places
        .where((p) => p.boardMode == _mode)
        .toList();
    final membersById = {for (final m in payload.members) m.id: m};
    final myMemberId = _activeMember?.id;
    final myVisitsByPlaceId = <String, PlaceVisit>{};
    final visitedMembersByPlaceId = <String, List<Member>>{};
    final seenMemberByPlaceId = <String, Set<String>>{};
    final ratingTotals = <String, ({int sum, int count})>{};
    final dishNamesByPlaceId = <String, Set<String>>{};
    for (final v in payload.placeVisits) {
      if (v.rating case final rating? when rating > 0) {
        final total = ratingTotals[v.placeId];
        ratingTotals[v.placeId] = (
          sum: (total?.sum ?? 0) + rating,
          count: (total?.count ?? 0) + 1,
        );
      }
      if (v.dishes.isNotEmpty) {
        dishNamesByPlaceId
            .putIfAbsent(v.placeId, () => {})
            .addAll(v.dishes.map((dish) => dish.name));
      }
      if (myMemberId != null && v.memberId == myMemberId) {
        myVisitsByPlaceId[v.placeId] = v;
      }
      final member = membersById[v.memberId];
      if (member != null) {
        final seen = seenMemberByPlaceId.putIfAbsent(v.placeId, () => {});
        if (seen.add(v.memberId)) {
          visitedMembersByPlaceId.putIfAbsent(v.placeId, () => []).add(member);
        }
      }
    }
    final myVisited = myVisitsByPlaceId.keys.toSet();

    final activeOuting = activeOutingForMode(payload.outings, _mode);
    final isOpenOuting = activeOuting != null && activeOuting.status == 'open';
    final showOutingPill =
        activeOuting != null &&
        (activeOuting.status == 'open' || activeOuting.status == 'locked');
    final upvotesByPlaceId = <String, int>{};
    final myUpvotedPlaceIds = <String>{};
    if (isOpenOuting) {
      for (final v in payload.votes) {
        if (v.outingId == activeOuting.id && v.voteType == 'up') {
          upvotesByPlaceId[v.placeId] = (upvotesByPlaceId[v.placeId] ?? 0) + 1;
          if (myMemberId != null && v.memberId == myMemberId) {
            myUpvotedPlaceIds.add(v.placeId);
          }
        }
      }
    }

    final goingCount = activeOuting == null
        ? 0
        : payload.rsvps
              .where(
                (r) => r.outingId == activeOuting.id && r.status == 'going',
              )
              .length;
    final remainingVotes = activeOuting != null && myMemberId != null
        ? remainingVotesForMember(
            outing: activeOuting,
            votes: payload.votes,
            memberId: myMemberId,
          )
        : 0;
    String? winnerPlaceName;
    if (activeOuting?.winnerPlaceId != null) {
      for (final p in payload.places) {
        if (p.id == activeOuting!.winnerPlaceId) {
          winnerPlaceName = p.name;
          break;
        }
      }
    }

    var attendingRsvps = const <Rsvp>[];
    if (isOpenOuting) {
      final outingRsvps = payload.rsvps
          .where((r) => r.outingId == activeOuting.id)
          .toList();
      attendingRsvps = outingRsvps.where((r) => r.status == 'going').toList();
      if (attendingRsvps.isEmpty) {
        attendingRsvps = outingRsvps.where((r) => r.status == 'maybe').toList();
      }
    }
    final attendingMemberIds = {for (final r in attendingRsvps) r.memberId};
    final groupVisitedPlaceIds = <String>{
      for (final v in payload.placeVisits)
        if (attendingMemberIds.contains(v.memberId)) v.placeId,
    };
    final groupBudgetCap = effectiveGroupBudgetCap(attendingRsvps);

    final filtered = filterPlaces(
      places: payload.places,
      mode: _mode,
      filters: _filters,
      visitedPlaceIds: myVisited,
      groupVisitedPlaceIds: groupVisitedPlaceIds,
      groupBudgetCap: groupBudgetCap,
      dishNamesByPlaceId: dishNamesByPlaceId,
    );
    final boardBottomPadding =
        (showOutingPill ? 152.0 : 112.0) + MediaQuery.paddingOf(context).bottom;

    final boardTab = RefreshIndicator(
      color: GoWhereColors.primary,
      onRefresh: () => _loadWorkspace(promptIfMissing: false),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _boardControls(filtered, showGroupPoll: activeOuting == null),
                  const SizedBox(height: 8),
                  FilterBar(
                    mode: _mode,
                    filters: _filters,
                    availableTags: _availableTags(modePlaces),
                    searchController: _searchController,
                    showGroupFit: attendingMemberIds.isNotEmpty,
                    onChanged: (next) => setState(() => _filters = next),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, boardBottomPadding),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const CrowMascot(size: 160, mood: CrowMood.looking),
                        const SizedBox(height: 8),
                        Text(
                          modePlaces.isEmpty
                              ? 'No ${_mode.label.toLowerCase()} spots yet'
                              : 'No matching spots',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          modePlaces.isEmpty
                              ? 'Tap "+" below to save your first spot.'
                              : 'Try clearing a filter or searching something else.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, boardBottomPadding),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final place = filtered[index];
                  final rating = ratingTotals[place.id];
                  final upvotes = upvotesByPlaceId[place.id] ?? 0;
                  final isUpvotedByMe = myUpvotedPlaceIds.contains(place.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PlaceCard(
                      place: place,
                      myVisit: myVisitsByPlaceId[place.id],
                      visitedByMembers:
                          visitedMembersByPlaceId[place.id] ?? const [],
                      onTap: () => _openSpotDetail(place),
                      averageRating: rating == null
                          ? null
                          : rating.sum / rating.count,
                      showVotePill: isOpenOuting,
                      upvoteCount: upvotes,
                      isUpvotedByMe: isUpvotedByMe,
                      onToggleUpvote: isOpenOuting
                          ? () => _toggleCardUpvote(
                              activeOuting,
                              place,
                              isUpvotedByMe,
                            )
                          : null,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );

    final mapTab = MapTab(
      places: modePlaces,
      visitedPlaceIds: myVisited,
      visitCounts: visitedMembersByPlaceId.map(
        (id, members) => MapEntry(id, members.length),
      ),
      onOpenSpot: _openSpotDetail,
      onAddAtPin: (lat, lng) =>
          _openPlaceForm(initialLat: lat, initialLng: lng),
    );

    final diaryTab = DiaryTab(
      mode: _mode,
      places: payload.places,
      visits: payload.placeVisits,
      activeMemberId: myMemberId,
      members: payload.members,
      onOpenSpot: _openSpotDetail,
    );

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Stack(
      children: [
        IndexedStack(
          index: _tabIndex,
          children: [
            TickerMode(
              enabled:
                  _tabIndex == 0 && ModalRoute.isCurrentOf(context) == true,
              child: boardTab,
            ),
            _mapMounted ? mapTab : const SizedBox.shrink(),
            TickerMode(enabled: _tabIndex == 2, child: diaryTab),
          ],
        ),
        if (!keyboardOpen && _tabIndex == 0 && showOutingPill)
          Positioned(
            left: 16,
            right: 16,
            bottom: 76,
            child: SafeArea(
              top: false,
              child: OutingFloatingPill(
                outing: activeOuting,
                goingCount: goingCount,
                remainingVotes: remainingVotes,
                winnerPlaceName: winnerPlaceName,
                isLiveListenable: _realtimeSync?.isLive,
                onTap: () => _openOutingPoll(activeOuting),
              ),
            ),
          ),
        if (!keyboardOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingNavDock(
              selectedIndex: _tabIndex,
              showCrowPeek: filtered.isNotEmpty && !showOutingPill,
              onSelect: (index) => setState(() {
                _tabIndex = index;
                if (index == 1) _mapMounted = true;
              }),
              onAddPressed: () => _openPlaceForm(),
            ),
          ),
      ],
    );
  }
}

class _CompactActionPill extends StatelessWidget {
  const _CompactActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Widget? icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Container(
          height: 38,
          constraints: const BoxConstraints(minWidth: 86),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: GoWhereColors.card,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
            border: Border.all(color: GoWhereColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: 5)],
              Text(
                label,
                style: TextStyle(
                  color: enabled ? GoWhereColors.ink : GoWhereColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
