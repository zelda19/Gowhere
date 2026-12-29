import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../theme/gowhere_theme.dart';
import '../utils/outing_logic.dart';
import 'place_card.dart';

typedef VoteChangedCallback = void Function(
  String outingId,
  String placeId,
  String memberId,
  Vote? vote,
);

Future<void> showSwipeVoteSheet({
  required BuildContext context,
  required String shareCode,
  String? sessionToken,
  required Outing outing,
  required Member activeMember,
  required List<Place> places,
  required List<Vote> votes,
  required GoWhereApi api,
  required VoteChangedCallback onVoteChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: GoWhereColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => SwipeVoteSheet(
      shareCode: shareCode,
      sessionToken: sessionToken,
      outing: outing,
      activeMember: activeMember,
      places: places,
      votes: votes,
      api: api,
      onVoteChanged: onVoteChanged,
    ),
  );
}

enum _SwipeAction { up, skip, veto }

class SwipeVoteSheet extends StatefulWidget {
  const SwipeVoteSheet({
    super.key,
    required this.shareCode,
    this.sessionToken,
    required this.outing,
    required this.activeMember,
    required this.places,
    required this.votes,
    required this.api,
    required this.onVoteChanged,
  });

  final String shareCode;
  final String? sessionToken;
  final Outing outing;
  final Member activeMember;
  final List<Place> places;
  final List<Vote> votes;
  final GoWhereApi api;
  final VoteChangedCallback onVoteChanged;

  @override
  State<SwipeVoteSheet> createState() => _SwipeVoteSheetState();
}

class _SwipeVoteSheetState extends State<SwipeVoteSheet> {
  static const double _threshold = 80;

  late final List<Place> _deck;
  late List<Vote> _votes;
  int _index = 0;
  Offset _drag = Offset.zero;
  bool _dragging = false;
  bool _busy = false;
  _SwipeAction? _armed;
  String? _error;

  @override
  void initState() {
    super.initState();
    _votes = List<Vote>.from(widget.votes);
    final modePlaces = widget.places
        .where((p) => p.boardMode == widget.outing.boardMode)
        .toList();
    final myVotedIds = {
      for (final v in _votes)
        if (v.outingId == widget.outing.id &&
            v.memberId == widget.activeMember.id)
          v.placeId,
    };
    final unvoted =
        modePlaces.where((p) => !myVotedIds.contains(p.id)).toList();
    _deck = unvoted.isNotEmpty ? unvoted : modePlaces;
  }

  int get _remaining => remainingVotesForMember(
        outing: widget.outing,
        votes: _votes,
        memberId: widget.activeMember.id,
      );

  _SwipeAction? _actionFor(Offset offset) {
    if (offset.dy > _threshold && offset.dy > offset.dx.abs()) {
      return _SwipeAction.veto;
    }
    if (offset.dx > _threshold) return _SwipeAction.up;
    if (offset.dx < -_threshold) return _SwipeAction.skip;
    return null;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_busy) return;
    final next = _drag + details.delta;
    final armed = _actionFor(next);
    if (armed != null && armed != _armed) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _dragging = true;
      _drag = next;
      _armed = armed;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    final action = _actionFor(_drag);
    setState(() {
      _dragging = false;
      _armed = null;
    });
    if (action == null) {
      setState(() => _drag = Offset.zero);
      return;
    }
    _commit(action);
  }

  Future<void> _commit(_SwipeAction action) async {
    if (_busy || _index >= _deck.length) return;
    final place = _deck[_index];
    HapticFeedback.selectionClick();

    if (action == _SwipeAction.skip) {
      _advance();
      return;
    }

    final voteType = action == _SwipeAction.up ? 'up' : 'veto';
    Vote? existing;
    for (final v in _votes) {
      if (v.outingId == widget.outing.id &&
          v.placeId == place.id &&
          v.memberId == widget.activeMember.id) {
        existing = v;
        break;
      }
    }
    if (existing?.voteType == voteType) {
      _advance();
      return;
    }
    if (voteType == 'up' && _remaining <= 0) {
      setState(() {
        _drag = Offset.zero;
        _error = 'No upvotes left. Skip or veto instead.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final vote = await widget.api.setVote(
        shareCode: widget.shareCode,
        outingId: widget.outing.id,
        sessionToken: widget.sessionToken,
        placeId: place.id,
        voteType: voteType,
      );
      if (!mounted) return;
      setState(() {
        _votes = [
          ..._votes.where(
            (v) => !(v.outingId == widget.outing.id &&
                v.placeId == place.id &&
                v.memberId == widget.activeMember.id),
          ),
          ?vote,
        ];
        _busy = false;
      });
      widget.onVoteChanged(
        widget.outing.id,
        place.id,
        widget.activeMember.id,
        vote,
      );
      _advance();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _drag = Offset.zero;
        _error = e.message;
      });
    }
  }

  void _advance() {
    setState(() {
      _index += 1;
      _drag = Offset.zero;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final height = math.min(MediaQuery.sizeOf(context).height * 0.86, 660.0);
    final done = _index >= _deck.length;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Swipe vote',
                      style: textTheme.headlineMedium?.copyWith(fontSize: 22),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: GoWhereColors.mist,
                      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                    ),
                    child: Text(
                      '$_remaining left',
                      style: const TextStyle(
                        color: GoWhereColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                done
                    ? widget.outing.title
                    : 'Right = upvote · Left = skip · Down = veto',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: done ? _buildDone(textTheme) : _buildDeck(context),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: GoWhereColors.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (done)
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _DeckButton(
                        label: 'Skip',
                        icon: Icons.arrow_back_rounded,
                        color: GoWhereColors.muted,
                        onPressed:
                            _busy ? null : () => _commit(_SwipeAction.skip),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DeckButton(
                        label: 'Veto',
                        icon: Icons.block_rounded,
                        color: GoWhereColors.error,
                        onPressed:
                            _busy ? null : () => _commit(_SwipeAction.veto),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DeckButton(
                        label: 'Upvote',
                        icon: Icons.arrow_upward_rounded,
                        color: GoWhereColors.primary,
                        filled: true,
                        onPressed:
                            _busy ? null : () => _commit(_SwipeAction.up),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeck(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final current = _deck[_index];
    final next = _index + 1 < _deck.length ? _deck[_index + 1] : null;
    final transform = Matrix4.translationValues(_drag.dx, _drag.dy, 0)
      ..rotateZ(_drag.dx / 900);

    return Stack(
      children: [
        if (next != null)
          Positioned.fill(
            child: Transform.scale(
              scale: 0.95,
              alignment: Alignment.bottomCenter,
              child: Opacity(
                opacity: 0.6,
                child: _VoteCard(place: next),
              ),
            ),
          ),
        Positioned.fill(
          child: GestureDetector(
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: AnimatedContainer(
              duration: _dragging || disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              transform: transform,
              transformAlignment: Alignment.center,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _VoteCard(place: current),
                  if (_armed != null)
                    Positioned(
                      top: 18,
                      left: _armed == _SwipeAction.up ? 18 : null,
                      right: _armed == _SwipeAction.skip ? 18 : null,
                      child: _armed == _SwipeAction.veto
                          ? const SizedBox.shrink()
                          : _ActionBadge(action: _armed!),
                    ),
                  if (_armed == _SwipeAction.veto)
                    const Positioned(
                      top: 18,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _ActionBadge(action: _SwipeAction.veto),
                      ),
                    ),
                  if (_busy)
                    const Center(child: CircularProgressIndicator()),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDone(TextTheme textTheme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: GoWhereColors.mist,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 36,
              color: GoWhereColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text('All caught up!', style: textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Check the leaderboard to see where the group is leaning.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _VoteCard extends StatelessWidget {
  const _VoteCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = place.imageUrl != null && place.imageUrl!.isNotEmpty;
    final meta = <String>[
      budgetLabels[place.budgetTier] ?? 'Budget',
      if (place.estCostPhp != null) '~${place.estCostPhp} PHP/person',
    ].join(' · ');

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          color: GoWhereColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: GoWhereColors.hairline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x141C2029),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: hasPhoto
                  ? Image.network(
                      place.imageUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          MonogramStamp(name: place.name, mode: place.boardMode),
                    )
                  : MonogramStamp(name: place.name, mode: place.boardMode),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.headlineMedium?.copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (place.tags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      place.tags.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionBadge extends StatelessWidget {
  const _ActionBadge({required this.action});

  final _SwipeAction action;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (action) {
      _SwipeAction.up => ('UPVOTE', GoWhereColors.primary),
      _SwipeAction.skip => ('SKIP', GoWhereColors.muted),
      _SwipeAction.veto => ('VETO', GoWhereColors.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: GoWhereColors.card.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _DeckButton extends StatelessWidget {
  const _DeckButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        backgroundColor: filled ? color : GoWhereColors.card,
        foregroundColor: filled ? Colors.white : color,
        side: BorderSide(color: filled ? color : GoWhereColors.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GoWhereRadii.pill),
        ),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
