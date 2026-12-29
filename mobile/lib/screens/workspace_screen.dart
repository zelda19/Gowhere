import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_env.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/local_store.dart';
import '../services/workspace_controller.dart';
import '../theme/gowhere_theme.dart';
import '../utils/outing_logic.dart';
import '../utils/place_filters.dart';
import '../utils/share_intent.dart';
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
    this.initialRecoveryCode,
  });

  final String shareCode;
  final GoWhereApi api;
  final LocalStore localStore;
  final SharedSpotDraft? initialSharedSpot;
  final String? initialRecoveryCode;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final WorkspaceController _controller;

  BoardMode _mode = BoardMode.eat;
  int _tabIndex = 0;
  bool _mapMounted = false;
  PlaceFilterState _filters = const PlaceFilterState();
  bool _handledSharedSpot = false;

  @override
  void initState() {
    super.initState();
    _controller = WorkspaceController(
      shareCode: widget.shareCode,
      api: widget.api,
      localStore: widget.localStore,
    );
    if (widget.initialRecoveryCode != null &&
        widget.initialRecoveryCode!.isNotEmpty) {
      _controller.setPendingRecoveryCode(widget.initialRecoveryCode);
    }
    _controller.addListener(_onControllerChanged);
    _loadWorkspace(promptIfMissing: true);
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkspace({bool promptIfMissing = false}) async {
    final result = await _controller.refresh(promptIfMissing: promptIfMissing);
    if (!mounted) return;
    if (result.errorMessage != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.errorMessage!)));
    }
    if (_controller.activeMember != null) {
      _maybeOpenSharedSpotForm();
    } else if (result.shouldPromptMember) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openMemberPicker(canClose: false);
      });
    }
  }

  Future<Member?> _openMemberPicker({required bool canClose}) async {
    final payload = _controller.payload;
    if (payload == null) return null;

    final authResult = await showMemberPickerSheet(
      context: context,
      shareCode: widget.shareCode,
      members: payload.members,
      api: widget.api,
      activeMember: _controller.activeMember,
      canClose: canClose,
    );

    if (!mounted) return null;
    if (authResult == null) {
      if (!canClose) Navigator.of(context).pop();
      return null;
    }

    await _controller.setAuthenticatedMember(
      member: authResult.member,
      sessionToken: authResult.sessionToken,
      recoveryCode: authResult.recoveryCode,
    );
    _maybeOpenSharedSpotForm();
    return authResult.member;
  }

  Future<Member?> _ensureActiveMember() async {
    if (_controller.activeMember != null && _controller.sessionToken != null) {
      return _controller.activeMember;
    }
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

  Future<void> _handleRotateRecoveryCode() async {
    final member = await _ensureActiveMember();
    if (member == null || !mounted) return;
    try {
      await _controller.rotateRecoveryCode();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New recovery code issued. Save it below.'),
        ),
      );
    } on UnauthorizedException catch (e) {
      await _controller.handleUnauthorized();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      await _openMemberPicker(canClose: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _handleForgetBoard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forget this board?'),
        content: const Text(
          'Removes your saved session, cached spots, and recent entry from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: GoWhereColors.error),
            child: const Text('Forget'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _controller.forgetBoard();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _applyPlaceFormResult(PlaceFormResult result) {
    if (result.deletedPlaceId != null) {
      _controller.applyPlaceDeleted(result.deletedPlaceId!);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Spot deleted.')));
      return;
    }
    final savedPlace = result.place;
    if (savedPlace == null) return;
    setState(() => _mode = savedPlace.boardMode);
    _controller.applyPlaceSaved(savedPlace, visit: result.visit);
    if (result.warning != null && result.warning!.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.warning!)));
    }
  }

  Future<void> _openOutingPoll(Outing? outing) async {
    final member = await _ensureActiveMember();
    final payload = _controller.payload;
    if (member == null || payload == null || !mounted) return;

    final action = await showOutingPollSheet(
      context: context,
      shareCode: widget.shareCode,
      sessionToken: _controller.sessionToken,
      mode: _mode,
      activeMember: member,
      members: payload.members,
      places: payload.places,
      outing: outing,
      rsvps: payload.rsvps,
      votes: payload.votes,
      api: widget.api,
      onOutingChanged: _controller.applyOutingUpdate,
      onRsvpChanged: _controller.applyRsvpUpdate,
      onVoteChanged: _controller.applyConfirmedVote,
      onSetVote: (activeOuting, placeId, voteType) => _controller.setVote(
        outing: activeOuting,
        placeId: placeId,
        voteType: voteType,
      ),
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
    final member = await _ensureActiveMember();
    if (member == null || !mounted) return;

    final result = await _controller.setVote(
      outing: outing,
      placeId: place.id,
      voteType: isUpvotedByMe ? null : 'up',
    );
    if (!mounted) return;
    if (result.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.error!)));
    }
    if (result.unauthorized) {
      await _openMemberPicker(canClose: true);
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
      sessionToken: _controller.sessionToken,
      initialMode: existingPlace?.boardMode ?? _mode,
      api: widget.api,
      existingPlace: existingPlace,
      initialLat: initialLat,
      initialLng: initialLng,
      initialName: initialName,
      initialMapsUrl: initialMapsUrl,
      initialSourceUrl: initialSourceUrl,
      onUnauthorized: () => _controller.handleUnauthorized(),
    );

    if (result == null || !mounted) return;
    _applyPlaceFormResult(result);
  }

  Future<void> _openSpotDetail(Place place) async {
    final member = await _ensureActiveMember();
    final payload = _controller.payload;
    if (member == null || payload == null || !mounted) return;

    final visitsForPlace = payload.placeVisits
        .where((v) => v.placeId == place.id)
        .toList();
    final outing = activeOutingForMode(payload.outings, place.boardMode);

    SpotVoteState? voteState() {
      final current = _controller.payload;
      if (current == null || outing == null) return null;
      final active = activeOutingForMode(current.outings, place.boardMode);
      if (active?.id != outing.id || active?.status != 'open') return null;
      final votes = current.votes.where(
        (v) =>
            v.outingId == outing.id &&
            v.placeId == place.id &&
            v.voteType == 'up',
      );
      return (
        upvoted: votes.any((v) => v.memberId == member.id),
        count: votes.length,
      );
    }

    final action = await showSpotDetailSheet(
      context: context,
      shareCode: widget.shareCode,
      place: place,
      activeMember: member,
      sessionToken: _controller.sessionToken,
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
      onUnauthorized: () => _controller.handleUnauthorized(),
    );

    if (action == null || !mounted) return;
    if (action.openEdit) {
      await _openPlaceForm(existingPlace: place);
      return;
    }
    if (action.visitUpdated) {
      _controller.applyVisitUpdate(place.id, member.id, action.updatedVisit);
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

  List<String> _availableTags(List<Place> modePlaces) => {
    for (final place in modePlaces)
      for (final tag in place.tags) tag.toLowerCase(),
  }.toList();

  @override
  Widget build(BuildContext context) {
    final payload = _controller.payload;
    final activeMember = _controller.activeMember;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: GoWhereColors.canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          payload?.workspace.name ?? 'GoWhere',
          style: textTheme.titleLarge,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (activeMember != null)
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
                          activeMember.avatarColor,
                          activeMember.displayName,
                        ),
                        child: Text(
                          activeMember.displayName.isNotEmpty
                              ? activeMember.displayName.characters.first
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
                          activeMember.displayName,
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
          PopupMenuButton<String>(
            tooltip: 'Board options',
            onSelected: (value) {
              if (value == 'rotate') _handleRotateRecoveryCode();
              if (value == 'forget') _handleForgetBoard();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rotate', child: Text('New recovery code')),
              PopupMenuItem(
                value: 'forget',
                child: Text(
                  'Forget board',
                  style: TextStyle(color: GoWhereColors.error),
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildRecoveryBanner(String code, TextTheme textTheme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GoWhereColors.mist,
        borderRadius: BorderRadius.circular(GoWhereRadii.card),
        border: Border.all(color: GoWhereColors.primary),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Save your recovery code',
                  style: textTheme.titleMedium?.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: GoWhereColors.ink,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy recovery code',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Recovery code copied.')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
          ),
          TextButton(
            onPressed: _controller.clearPendingRecoveryCode,
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final payload = _controller.payload;

    if (_controller.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_controller.error != null && payload == null) {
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
                _controller.error!,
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

    final data = payload!;
    final modePlaces = data.places.where((p) => p.boardMode == _mode).toList();
    final membersById = {for (final m in data.members) m.id: m};
    final myMemberId = _controller.activeMember?.id;
    final myVisitsByPlaceId = <String, PlaceVisit>{};
    final visitedMembersByPlaceId = <String, List<Member>>{};
    final seenMemberByPlaceId = <String, Set<String>>{};
    final ratingTotals = <String, ({int sum, int count})>{};
    final dishNamesByPlaceId = <String, Set<String>>{};

    for (final v in data.placeVisits) {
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
      if (member != null &&
          seenMemberByPlaceId
              .putIfAbsent(v.placeId, () => {})
              .add(v.memberId)) {
        visitedMembersByPlaceId.putIfAbsent(v.placeId, () => []).add(member);
      }
    }
    final myVisited = myVisitsByPlaceId.keys.toSet();

    final activeOuting = activeOutingForMode(data.outings, _mode);
    final isOpenOuting = activeOuting != null && activeOuting.status == 'open';
    final showOutingPill =
        activeOuting != null &&
        (activeOuting.status == 'open' || activeOuting.status == 'locked');
    final upvotesByPlaceId = <String, int>{};
    final myUpvotedPlaceIds = <String>{};
    if (isOpenOuting) {
      for (final v in data.votes) {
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
        : data.rsvps
              .where(
                (r) => r.outingId == activeOuting.id && r.status == 'going',
              )
              .length;
    final remainingVotes = activeOuting != null && myMemberId != null
        ? remainingVotesForMember(
            outing: activeOuting,
            votes: data.votes,
            memberId: myMemberId,
          )
        : 0;
    final winnerPlaceName = activeOuting?.winnerPlaceId == null
        ? null
        : data.places
              .where((p) => p.id == activeOuting!.winnerPlaceId)
              .map((p) => p.name)
              .firstOrNull;

    var attendingRsvps = const <Rsvp>[];
    if (isOpenOuting) {
      final outingRsvps = data.rsvps
          .where((r) => r.outingId == activeOuting.id)
          .toList();
      attendingRsvps = outingRsvps.where((r) => r.status == 'going').toList();
      if (attendingRsvps.isEmpty) {
        attendingRsvps = outingRsvps.where((r) => r.status == 'maybe').toList();
      }
    }
    final attendingMemberIds = {for (final r in attendingRsvps) r.memberId};
    final groupVisitedPlaceIds = <String>{
      for (final v in data.placeVisits)
        if (attendingMemberIds.contains(v.memberId)) v.placeId,
    };

    final filtered = filterPlaces(
      places: data.places,
      mode: _mode,
      filters: _filters,
      visitedPlaceIds: myVisited,
      groupVisitedPlaceIds: groupVisitedPlaceIds,
      groupBudgetCap: effectiveGroupBudgetCap(attendingRsvps),
      dishNamesByPlaceId: dishNamesByPlaceId,
    );
    final boardBottomPadding =
        (showOutingPill ? 152.0 : 112.0) + MediaQuery.paddingOf(context).bottom;
    final recoveryCode = _controller.pendingRecoveryCode;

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
                  if (recoveryCode != null)
                    _buildRecoveryBanner(recoveryCode, textTheme),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 144),
                            child: SlidingPillToggle<BoardMode>(
                              compact: true,
                              options: const [
                                SlidingPillOption(
                                  value: BoardMode.eat,
                                  label: 'Eat',
                                ),
                                SlidingPillOption(
                                  value: BoardMode.trip,
                                  label: 'Trip',
                                ),
                              ],
                              selected: _mode,
                              onChanged: (next) => setState(() => _mode = next),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (activeOuting == null) ...[
                        _CompactActionPill(
                          icon: Icons.groups_outlined,
                          label: 'Group poll',
                          onTap: () => _openOutingPoll(null),
                        ),
                        const SizedBox(width: 6),
                      ],
                      _CompactActionPill(
                        icon: Icons.casino_outlined,
                        label: 'Spin',
                        onTap: filtered.isEmpty
                            ? null
                            : () => _openSpinner(filtered),
                      ),
                    ],
                  ),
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
                        Icon(
                          _mode == BoardMode.eat
                              ? Icons.restaurant_outlined
                              : Icons.landscape_outlined,
                          size: 36,
                          color: GoWhereColors.muted,
                        ),
                        const SizedBox(height: 10),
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
                      upvoteCount: upvotesByPlaceId[place.id] ?? 0,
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

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Stack(
      children: [
        IndexedStack(
          index: _tabIndex,
          children: [
            boardTab,
            _mapMounted
                ? MapTab(
                    places: modePlaces,
                    visitedPlaceIds: myVisited,
                    visitCounts: visitedMembersByPlaceId.map(
                      (id, members) => MapEntry(id, members.length),
                    ),
                    onOpenSpot: _openSpotDetail,
                    onAddAtPin: (lat, lng) =>
                        _openPlaceForm(initialLat: lat, initialLng: lng),
                  )
                : const SizedBox.shrink(),
            DiaryTab(
              mode: _mode,
              places: data.places,
              visits: data.placeVisits,
              activeMemberId: myMemberId,
              members: data.members,
              onOpenSpot: _openSpotDetail,
            ),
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
                isLiveListenable: _controller.isLiveListenable,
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

  final IconData icon;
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
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: GoWhereColors.card,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
            border: Border.all(color: GoWhereColors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: enabled ? GoWhereColors.primary : GoWhereColors.muted,
              ),
              const SizedBox(width: 5),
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
