import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../theme/gowhere_theme.dart';
import '../utils/outing_logic.dart';
import 'share_card_sheet.dart';
import 'spinner_sheet.dart';
import 'swipe_vote_sheet.dart';

class OutingPollAction {
  const OutingPollAction({this.logVisitPlace});

  final Place? logVisitPlace;
}

Future<OutingPollAction?> showOutingPollSheet({
  required BuildContext context,
  required String shareCode,
  String? sessionToken,
  required BoardMode mode,
  required Member activeMember,
  required List<Member> members,
  required List<Place> places,
  required Outing? outing,
  required List<Rsvp> rsvps,
  required List<Vote> votes,
  required GoWhereApi api,
  required ValueChanged<Outing> onOutingChanged,
  required ValueChanged<Rsvp> onRsvpChanged,
  required void Function(String outingId, String placeId, String memberId, Vote? vote)
      onVoteChanged,
  Future<({Vote? vote, String? error, bool unauthorized})> Function(
    Outing outing,
    String placeId,
    String? voteType,
  )? onSetVote,
}) {
  return showModalBottomSheet<OutingPollAction>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    backgroundColor: GoWhereColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => _OutingPollSheetBody(
      shareCode: shareCode,
      sessionToken: sessionToken,
      mode: mode,
      activeMember: activeMember,
      members: members,
      places: places,
      initialOuting: outing,
      initialRsvps: rsvps,
      initialVotes: votes,
      api: api,
      onOutingChanged: onOutingChanged,
      onRsvpChanged: onRsvpChanged,
      onVoteChanged: onVoteChanged,
      onSetVote: onSetVote,
    ),
  );
}

class _OutingPollSheetBody extends StatefulWidget {
  const _OutingPollSheetBody({
    required this.shareCode,
    this.sessionToken,
    required this.mode,
    required this.activeMember,
    required this.members,
    required this.places,
    required this.initialOuting,
    required this.initialRsvps,
    required this.initialVotes,
    required this.api,
    required this.onOutingChanged,
    required this.onRsvpChanged,
    required this.onVoteChanged,
    this.onSetVote,
  });

  final String shareCode;
  final String? sessionToken;
  final BoardMode mode;
  final Member activeMember;
  final List<Member> members;
  final List<Place> places;
  final Outing? initialOuting;
  final List<Rsvp> initialRsvps;
  final List<Vote> initialVotes;
  final GoWhereApi api;
  final ValueChanged<Outing> onOutingChanged;
  final ValueChanged<Rsvp> onRsvpChanged;
  final void Function(String outingId, String placeId, String memberId, Vote? vote)
      onVoteChanged;
  final Future<({Vote? vote, String? error, bool unauthorized})> Function(
    Outing outing,
    String placeId,
    String? voteType,
  )? onSetVote;

  @override
  State<_OutingPollSheetBody> createState() => _OutingPollSheetBodyState();
}

class _OutingPollSheetBodyState extends State<_OutingPollSheetBody> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _meetupController = TextEditingController();
  final TextEditingController _dietaryController = TextEditingController();

  Outing? _outing;
  late List<Rsvp> _rsvps;
  late List<Vote> _votes;

  int _maxVotes = 3;
  String? _plannedDate;

  String _rsvpStatus = 'going';
  int? _rsvpBudgetTier;

  bool _busy = false;
  final Set<String> _pendingVotePlaceIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _outing = widget.initialOuting;
    _rsvps = List<Rsvp>.from(widget.initialRsvps);
    _votes = List<Vote>.from(widget.initialVotes);

    final active = _outing;
    if (active != null) {
      for (final rsvp in _rsvps) {
        if (rsvp.outingId == active.id &&
            rsvp.memberId == widget.activeMember.id) {
          _rsvpStatus = rsvp.status;
          _rsvpBudgetTier = rsvp.maxBudgetTier;
          _dietaryController.text = rsvp.dietaryNote ?? '';
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _meetupController.dispose();
    _dietaryController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() => _plannedDate = formatted);
  }

  Future<void> _createOuting() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title for the poll.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final created = await widget.api.createOuting(
        shareCode: widget.shareCode,
        sessionToken: widget.sessionToken,
        title: title,
        boardMode: widget.mode,
        maxVotesPerMember: _maxVotes,
        anchorLabel: _meetupController.text,
        plannedDate: _plannedDate,
      );
      if (!mounted) return;
      setState(() {
        _outing = created;
        _busy = false;
      });
      widget.onOutingChanged(created);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  Future<void> _saveRsvp() async {
    final outing = _outing;
    if (outing == null) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final saved = await widget.api.upsertRsvp(
        shareCode: widget.shareCode,
        outingId: outing.id,
        sessionToken: widget.sessionToken,
        status: _rsvpStatus,
        maxBudgetTier: _rsvpBudgetTier,
        dietaryNote: _dietaryController.text,
      );
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _rsvps = [
          saved,
          ..._rsvps.where(
            (r) =>
                !(r.outingId == saved.outingId &&
                    r.memberId == saved.memberId),
          ),
        ];
        _busy = false;
      });
      widget.onRsvpChanged(saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  Future<void> _toggleVote(PlaceVoteTally tally, String targetType) async {
    final outing = _outing;
    final placeId = tally.place.id;
    if (outing == null ||
        outing.status != 'open' ||
        _pendingVotePlaceIds.contains(placeId)) {
      return;
    }

    final previousVotes = List<Vote>.from(_votes);
    final nextType = tally.myVote == targetType ? null : targetType;
    final optimisticVote = nextType == null
        ? null
        : Vote(
            outingId: outing.id,
            placeId: placeId,
            memberId: widget.activeMember.id,
            voteType: nextType,
            createdAt: DateTime.now().toIso8601String(),
          );

    HapticFeedback.selectionClick();
    setState(() {
      _pendingVotePlaceIds.add(placeId);
      _error = null;
      _votes = [
        ..._votes.where(
          (v) => !(v.outingId == outing.id &&
              v.placeId == placeId &&
              v.memberId == widget.activeMember.id),
        ),
        ?optimisticVote,
      ];
    });

    if (widget.onSetVote != null) {
      final result = await widget.onSetVote!(outing, placeId, nextType);
      if (!mounted) return;
      setState(() {
        _pendingVotePlaceIds.remove(placeId);
        if (result.error != null) {
          _votes = previousVotes;
          _error = result.error;
        } else {
          _votes = [
            ..._votes.where(
              (v) => !(v.outingId == outing.id &&
                  v.placeId == placeId &&
                  v.memberId == widget.activeMember.id),
            ),
            ?result.vote,
          ];
        }
      });
      return;
    }

    widget.onVoteChanged(
      outing.id,
      placeId,
      widget.activeMember.id,
      optimisticVote,
    );

    try {
      final vote = await widget.api.setVote(
        shareCode: widget.shareCode,
        outingId: outing.id,
        sessionToken: widget.sessionToken,
        placeId: placeId,
        voteType: nextType,
      );
      if (!mounted) return;
      setState(() {
        _votes = [
          ..._votes.where(
            (v) => !(v.outingId == outing.id &&
                v.placeId == placeId &&
                v.memberId == widget.activeMember.id),
          ),
          ?vote,
        ];
        _pendingVotePlaceIds.remove(placeId);
      });
      widget.onVoteChanged(
        outing.id,
        placeId,
        widget.activeMember.id,
        vote,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      Vote? previousVote;
      for (final v in previousVotes) {
        if (v.outingId == outing.id &&
            v.placeId == placeId &&
            v.memberId == widget.activeMember.id) {
          previousVote = v;
          break;
        }
      }
      setState(() {
        _votes = previousVotes;
        _error = e.message;
        _pendingVotePlaceIds.remove(placeId);
      });
      widget.onVoteChanged(
        outing.id,
        placeId,
        widget.activeMember.id,
        previousVote,
      );
    }
  }

  Future<void> _updateOutingStatus({
    required String status,
    String? winnerPlaceId,
    bool includeWinner = false,
  }) async {
    final outing = _outing;
    if (outing == null || _busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final updated = await widget.api.updateOuting(
        shareCode: widget.shareCode,
        outingId: outing.id,
        sessionToken: widget.sessionToken,
        status: status,
        winnerPlaceId: winnerPlaceId,
        includeWinnerPlaceId: includeWinner,
      );
      if (!mounted) return;
      setState(() {
        _outing = updated;
        _busy = false;
      });
      widget.onOutingChanged(updated);
      if (status == 'done' && mounted) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  Future<void> _breakTie(List<Place> tiedPlaces) async {
    final winner = await showSpinnerSheet(
      context: context,
      candidates: tiedPlaces,
    );
    if (winner == null || !mounted) return;
    await _updateOutingStatus(
      status: 'locked',
      winnerPlaceId: winner.id,
      includeWinner: true,
    );
  }

  Member? _memberById(String id) {
    for (final m in widget.members) {
      if (m.id == id) return m;
    }
    return null;
  }

  Place? _placeById(String? id) {
    if (id == null) return null;
    for (final p in widget.places) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final textTheme = Theme.of(context).textTheme;
    final outing = _outing;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: outing == null ? 0.72 : 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GoWhereColors.hairline,
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      outing == null ? 'Start group poll' : outing.title,
                      style: textTheme.headlineMedium?.copyWith(fontSize: 22),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GoWhereColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(GoWhereRadii.button),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: GoWhereColors.error,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (outing == null)
                _buildCreateForm(textTheme)
              else
                _buildActiveOuting(textTheme, outing),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCreateForm(TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Create a ${widget.mode.label.toLowerCase()} poll for everyone on this board.',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _titleController,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Poll title',
            hintText: 'e.g. Friday dinner in Makati',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Max upvotes per member: $_maxVotes',
          style: textTheme.titleMedium?.copyWith(fontSize: 14),
        ),
        Slider(
          value: _maxVotes.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          activeColor: GoWhereColors.primary,
          label: '$_maxVotes',
          onChanged: (value) => setState(() => _maxVotes = value.round()),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(_plannedDate ?? 'Optional date'),
              ),
            ),
            if (_plannedDate != null) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Clear date',
                onPressed: () => setState(() => _plannedDate = null),
                icon: const Icon(Icons.clear_rounded),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _meetupController,
          maxLength: 160,
          decoration: const InputDecoration(
            labelText: 'Meetup area (optional)',
            hintText: 'e.g. Poblacion or Tagaytay',
          ),
        ),
        const SizedBox(height: 18),
        ElevatedButton(
          onPressed: _busy ? null : _createOuting,
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Start poll'),
        ),
      ],
    );
  }

  Widget _buildActiveOuting(TextTheme textTheme, Outing outing) {
    final outingRsvps =
        _rsvps.where((r) => r.outingId == outing.id).toList();
    final budgetCap = effectiveGroupBudgetCap(outingRsvps);
    final tallies = tallyOutingPlaces(
      outing: outing,
      places: widget.places,
      votes: _votes,
      activeMemberId: widget.activeMember.id,
    );
    final tied = tiedTopPlaces(tallies);
    final remaining = remainingVotesForMember(
      outing: outing,
      votes: _votes,
      memberId: widget.activeMember.id,
    );
    final isLocked = outing.status == 'locked';
    final winnerPlace = _placeById(outing.winnerPlaceId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outing.plannedDate != null || outing.anchorLabel != null) ...[
          Text(
            [
              if (outing.plannedDate != null) outing.plannedDate!,
              if (outing.anchorLabel != null) outing.anchorLabel!,
            ].join(' · '),
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
        ],
        if (isLocked) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: GoWhereColors.mist,
              borderRadius: BorderRadius.circular(GoWhereRadii.card),
              border: Border.all(color: GoWhereColors.primary, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Winner locked',
                  style: textTheme.bodySmall?.copyWith(
                    color: GoWhereColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  winnerPlace?.name ?? 'Selected spot',
                  style: textTheme.headlineMedium?.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (winnerPlace != null)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        onPressed: () => Navigator.of(context).pop(
                          OutingPollAction(logVisitPlace: winnerPlace),
                        ),
                        icon: const Icon(Icons.rate_review_outlined, size: 18),
                        label: const Text('Log visit'),
                      ),
                    if (winnerPlace != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        onPressed: () => showShareCardSheet(
                          context: context,
                          sheet: ShareCardSheet.winner(place: winnerPlace),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Share card'),
                      ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed: _busy
                          ? null
                          : () => _updateOutingStatus(status: 'open'),
                      child: const Text('Reopen poll'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed: _busy
                          ? null
                          : () => _updateOutingStatus(status: 'done'),
                      child: const Text('Finish outing'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        Text('Your RSVP', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final status in const ['going', 'maybe', 'out'])
              ChoiceChip(
                label: Text(
                  status == 'going'
                      ? 'Going'
                      : status == 'maybe'
                          ? 'Maybe'
                          : 'Out',
                ),
                selected: _rsvpStatus == status,
                onSelected: (_) => setState(() => _rsvpStatus = status),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<int?>(
          initialValue: _rsvpBudgetTier,
          decoration: const InputDecoration(
            labelText: 'Max budget',
          ),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('Any'),
            ),
            for (final entry in budgetLabels.entries)
              DropdownMenuItem<int?>(
                value: entry.key,
                child: Text(entry.value),
              ),
          ],
          onChanged: (value) => setState(() => _rsvpBudgetTier = value),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _dietaryController,
          maxLength: 200,
          decoration: const InputDecoration(
            labelText: 'Dietary note (optional)',
            hintText: 'e.g. No shellfish, vegetarian',
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton(
          onPressed: _busy ? null : _saveRsvp,
          child: const Text('Save RSVP'),
        ),
        if (outingRsvps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (budgetCap != null)
                Chip(
                  backgroundColor: GoWhereColors.mist,
                  label: Text(
                    'Group cap: ${budgetLabels[budgetCap] ?? 'Budget'}',
                    style: const TextStyle(
                      color: GoWhereColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              for (final rsvp in outingRsvps)
                Chip(
                  label: Text(
                    '${_memberById(rsvp.memberId)?.displayName ?? 'Member'} · ${rsvp.status}'
                    '${rsvp.dietaryNote != null ? ' (${rsvp.dietaryNote})' : ''}',
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text('Leaderboard', style: textTheme.titleMedium),
            ),
            if (!isLocked)
              Text(
                '$remaining of ${outing.maxVotesPerMember} left',
                style: textTheme.bodySmall?.copyWith(
                  color: GoWhereColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (!isLocked && tallies.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                ),
                onPressed: _busy
                    ? null
                    : () => showSwipeVoteSheet(
                          context: context,
                          shareCode: widget.shareCode,
                          sessionToken: widget.sessionToken,
                          outing: outing,
                          activeMember: widget.activeMember,
                          places: widget.places,
                          votes: _votes,
                          api: widget.api,
                          onVoteChanged: (oId, pId, mId, vote) {
                            setState(() {
                              _votes = [
                                ..._votes.where(
                                  (v) => !(v.outingId == oId &&
                                      v.placeId == pId &&
                                      v.memberId == mId),
                                ),
                                ?vote,
                              ];
                            });
                            widget.onVoteChanged(oId, pId, mId, vote);
                          },
                        ),
                icon: const Icon(Icons.swipe_rounded, size: 18),
                label: const Text('Swipe vote'),
              ),
              if (tied.length > 1)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: _busy ? null : () => _breakTie(tied),
                  icon: const Icon(Icons.casino_outlined, size: 18),
                  label: const Text('Break tie'),
                ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  backgroundColor: GoWhereColors.ink,
                ),
                onPressed: _busy
                    ? null
                    : () => _updateOutingStatus(
                          status: 'locked',
                          winnerPlaceId: tallies.first.place.id,
                          includeWinner: true,
                        ),
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text('Lock winner'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (tallies.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Add a ${widget.mode.label.toLowerCase()} spot to start voting.',
                style: textTheme.bodyMedium,
              ),
            ),
          )
        else
          for (final tally in tallies)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tally.place.name,
                                style: textTheme.titleMedium?.copyWith(
                                  fontSize: 15.5,
                                ),
                              ),
                              Text(
                                budgetLabels[tally.place.budgetTier] ??
                                    'Budget',
                                style: textTheme.bodySmall?.copyWith(
                                  color: GoWhereColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLocked)
                          IconButton(
                            tooltip: 'Lock ${tally.place.name}',
                            onPressed: _busy
                                ? null
                                : () => _updateOutingStatus(
                                      status: 'locked',
                                      winnerPlaceId: tally.place.id,
                                      includeWinner: true,
                                    ),
                            icon: const Icon(Icons.lock_outline_rounded, size: 20),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            backgroundColor: tally.myVote == 'up'
                                ? GoWhereColors.primary
                                : GoWhereColors.mist,
                            foregroundColor: tally.myVote == 'up'
                                ? Colors.white
                                : GoWhereColors.ink,
                          ),
                          onPressed: isLocked
                              ? null
                              : () => _toggleVote(tally, 'up'),
                          icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                          label: Text('${tally.upvotes}'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            backgroundColor: tally.myVote == 'veto'
                                ? GoWhereColors.error
                                : GoWhereColors.sand,
                            foregroundColor: tally.myVote == 'veto'
                                ? Colors.white
                                : GoWhereColors.ink,
                          ),
                          onPressed: isLocked
                              ? null
                              : () => _toggleVote(tally, 'veto'),
                          icon: const Icon(Icons.block_rounded, size: 16),
                          label: Text('${tally.vetoes}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
