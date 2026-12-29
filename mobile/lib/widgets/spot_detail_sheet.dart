import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/photo_service.dart';
import '../theme/gowhere_theme.dart';
import '../utils/external_url_policy.dart';
import 'editorial_ui.dart';
import 'photo_upload_field.dart';
import 'place_card.dart';

typedef SpotVoteState = ({bool upvoted, int count});

class SpotDetailAction {
  const SpotDetailAction.edit()
    : openEdit = true,
      visitUpdated = false,
      updatedVisit = null;

  const SpotDetailAction.visitSaved(this.updatedVisit)
    : openEdit = false,
      visitUpdated = true;

  final bool openEdit;
  final bool visitUpdated;
  final PlaceVisit? updatedVisit;
}

Future<SpotDetailAction?> showSpotDetailSheet({
  required BuildContext context,
  required String shareCode,
  required Place place,
  required Member activeMember,
  String? sessionToken,
  required List<Member> members,
  required List<PlaceVisit> visits,
  required GoWhereApi api,
  SpotVoteState? vote,
  Future<SpotVoteState?> Function()? onVote,
  VoidCallback? onUnauthorized,
}) {
  return showModalBottomSheet<SpotDetailAction>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    backgroundColor: GoWhereColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => _SpotDetailSheetBody(
      shareCode: shareCode,
      place: place,
      activeMember: activeMember,
      sessionToken: sessionToken,
      members: members,
      visits: visits,
      api: api,
      vote: vote,
      onVote: onVote,
      onUnauthorized: onUnauthorized,
    ),
  );
}

class _SpotDetailSheetBody extends StatefulWidget {
  const _SpotDetailSheetBody({
    required this.shareCode,
    required this.place,
    required this.activeMember,
    this.sessionToken,
    required this.members,
    required this.visits,
    required this.api,
    required this.vote,
    required this.onVote,
    this.onUnauthorized,
  });

  final String shareCode;
  final Place place;
  final Member activeMember;
  final String? sessionToken;
  final List<Member> members;
  final List<PlaceVisit> visits;
  final GoWhereApi api;
  final SpotVoteState? vote;
  final Future<SpotVoteState?> Function()? onVote;
  final VoidCallback? onUnauthorized;

  @override
  State<_SpotDetailSheetBody> createState() => _SpotDetailSheetBodyState();
}

class _SpotDetailSheetBodyState extends State<_SpotDetailSheetBody> {
  late bool _visited;
  late SpotVoteState? _vote;
  bool _voting = false;
  bool _showLogger = false;
  int? _rating;
  late final TextEditingController _reviewController;
  late final TextEditingController _photoUrlController;
  final TextEditingController _dishController = TextEditingController();
  PendingPhoto? _pendingPhoto;
  late List<VisitDish> _dishes;
  String _dishVerdict = 'loved';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    PlaceVisit? mine;
    for (final v in widget.visits) {
      if (v.memberId == widget.activeMember.id) {
        mine = v;
        break;
      }
    }
    _vote = widget.vote;
    _visited = mine != null;
    _rating = mine?.rating;
    _reviewController = TextEditingController(text: mine?.reviewNote ?? '');
    _photoUrlController = TextEditingController(text: mine?.photoUrl ?? '');
    _dishes = mine != null ? List<VisitDish>.from(mine.dishes) : [];
  }

  @override
  void dispose() {
    _reviewController.dispose();
    _photoUrlController.dispose();
    _dishController.dispose();
    super.dispose();
  }

  Future<void> _openInMaps() async {
    final place = widget.place;
    final raw = (place.mapsUrl != null && place.mapsUrl!.isNotEmpty)
        ? place.mapsUrl!
        : (place.lat != null && place.lng != null)
        ? 'https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}'
        : null;
    final uri = ExternalUrlPolicy.validateExternalLaunchUrl(raw);
    if (uri == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid or unsafe Maps link.')),
        );
      }
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Maps link.')),
      );
    }
  }

  void _addDish() {
    final name = _dishController.text.trim();
    if (name.isEmpty || _dishes.length >= 15) return;
    setState(() {
      _dishes.add(VisitDish(name: name, verdict: _dishVerdict));
      _dishController.clear();
    });
  }

  Future<void> _saveVisit() async {
    final rawPhoto = _photoUrlController.text.trim();
    if (_visited &&
        _pendingPhoto == null &&
        rawPhoto.isNotEmpty &&
        ExternalUrlPolicy.validateImageUrl(rawPhoto) == null) {
      setState(() => _error = 'Photo URL must be a valid HTTPS link.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final photoService = PhotoService(widget.api);
    String? uploadedRef;
    try {
      String? effectivePhoto = rawPhoto.isEmpty ? null : rawPhoto;
      if (_visited && _pendingPhoto != null) {
        final uploaded = await photoService.upload(
          widget.shareCode,
          _pendingPhoto!,
          sessionToken: widget.sessionToken,
        );
        uploadedRef = uploaded.storageRef;
        effectivePhoto = uploaded.storageRef;
      }

      final visit = await widget.api.setPlaceVisit(
        shareCode: widget.shareCode,
        placeId: widget.place.id,
        sessionToken: widget.sessionToken,
        visited: _visited,
        rating: _rating,
        reviewNote: _reviewController.text,
        dishes: _dishes,
        photoUrl: effectivePhoto,
      );
      await HapticFeedback.lightImpact();
      if (!mounted) return;
      Navigator.of(context).pop(SpotDetailAction.visitSaved(visit));
    } on UnauthorizedException catch (e) {
      if (uploadedRef != null) {
        await photoService.cleanupOrphan(
          widget.shareCode,
          uploadedRef,
          sessionToken: widget.sessionToken,
        );
      }
      widget.onUnauthorized?.call();
      if (!mounted) return;
      setState(() => _error = e.message);
    } on ApiException catch (e) {
      if (uploadedRef != null) {
        await photoService.cleanupOrphan(
          widget.shareCode,
          uploadedRef,
          sessionToken: widget.sessionToken,
        );
      }
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleVote() async {
    final previous = _vote;
    final onVote = widget.onVote;
    if (_voting || previous == null || onVote == null) return;
    setState(() {
      _voting = true;
      _vote = (
        upvoted: !previous.upvoted,
        count: previous.count + (previous.upvoted ? -1 : 1),
      );
    });
    try {
      final current = await onVote();
      if (mounted) setState(() => _vote = current);
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  Future<void> _copySpot() async {
    final place = widget.place;
    await Clipboard.setData(
      ClipboardData(
        text: [
          place.name,
          if (place.address case final address? when address.isNotEmpty)
            address,
          if (place.mapsUrl case final url? when url.isNotEmpty)
            url
          else if (place.lat != null && place.lng != null)
            'https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}',
        ].join('\n'),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Spot details copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final place = widget.place;
    final budgetText = budgetLabels[place.budgetTier] ?? 'Budget';
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final friendsVisits = widget.visits
        .where((v) => v.memberId != widget.activeMember.id)
        .toList();

    final ratings = widget.visits
        .map((visit) => visit.rating)
        .whereType<int>()
        .where((rating) => rating > 0)
        .toList();
    final visitorNames = widget.visits
        .map((visit) => visit.memberId)
        .toSet()
        .map(_memberName);
    final dishNotes = {
      for (final visit in widget.visits)
        for (final dish in visit.dishes)
          (dish.name.toLowerCase(), dish.verdict): dish,
    }.values;
    final budgetAndRating = [
      budgetText,
      if (ratings.isNotEmpty)
        '★ ${(ratings.reduce((a, b) => a + b) / ratings.length).toStringAsFixed(1)}',
      if (place.estCostPhp case final cost?) 'PHP $cost/person',
    ].join(' · ');
    final hasMaps =
        (place.mapsUrl?.isNotEmpty ?? false) ||
        (place.lat != null && place.lng != null);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset + safeBottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SpotThumbnail(place: place, size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(place.name, style: textTheme.titleLarge),
                        const SizedBox(height: 3),
                        Text(budgetAndRating, style: textTheme.bodySmall),
                        if (visitorNames.isNotEmpty)
                          Text(
                            'Visited by ${visitorNames.join(', ')}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: GoWhereColors.onSageTint,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close spot details',
                    style: IconButton.styleFrom(
                      backgroundColor: GoWhereColors.sand,
                    ),
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      label: 'Log Visit',
                      icon: Icons.check_circle_outline_rounded,
                      selected: _visited || _showLogger,
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _showLogger = !_showLogger;
                              if (_showLogger &&
                                  !widget.visits.any(
                                    (visit) =>
                                        visit.memberId ==
                                        widget.activeMember.id,
                                  )) {
                                _visited = true;
                              }
                            }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _QuickAction(
                      label: 'Maps',
                      icon: Icons.directions_outlined,
                      onPressed: hasMaps ? _openInMaps : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _QuickAction(
                      label: switch (_vote) {
                        (upvoted: true, :final count) => 'Voted ($count)',
                        (upvoted: false, :final count) => 'Vote ($count)',
                        null => 'Share',
                      },
                      icon: _vote == null
                          ? Icons.ios_share_rounded
                          : Icons.thumb_up_outlined,
                      selected: _vote?.upvoted ?? false,
                      onPressed: _vote == null
                          ? _copySpot
                          : (_voting ? null : _toggleVote),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _QuickAction(
                      label: 'Edit',
                      icon: Icons.edit_outlined,
                      onPressed: _saving
                          ? null
                          : () =>
                                Navigator.of(context)
                                    .pop(const SpotDetailAction.edit()),
                    ),
                  ),
                ],
              ),
              if (place.tags.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(place.tags.join(' · '), style: textTheme.bodyMedium),
              ],
              if (place.address != null && place.address!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: GoWhereColors.muted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        place.address!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: GoWhereColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (place.notes != null && place.notes!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(place.notes!, style: textTheme.bodyLarge),
              ],
              if (_showLogger) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text('My Visit', style: textTheme.titleLarge),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Visited this spot'),
                  value: _visited,
                  onChanged: (value) => setState(() => _visited = value),
                ),
                if (_visited) ...[
                  Row(
                    children: [
                      Text('Rating:', style: textTheme.bodyMedium),
                      const SizedBox(width: 6),
                      for (var star = 1; star <= 5; star += 1)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _rating = _rating == star ? null : star,
                          ),
                          icon: Icon(
                            (_rating ?? 0) >= star
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: GoWhereColors.star,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reviewController,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Quick review note (optional)',
                      filled: true,
                      fillColor: GoWhereColors.canvas,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          GoWhereRadii.button,
                        ),
                        borderSide: const BorderSide(
                          color: GoWhereColors.hairline,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dishes (${_dishes.length}/15)',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  if (_dishes.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < _dishes.length; i += 1)
                          InputChip(
                            label: Text(
                              '${_dishes[i].name} · ${dishVerdictLabel(_dishes[i].verdict)}',
                            ),
                            onDeleted: () =>
                                setState(() => _dishes.removeAt(i)),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _dishController,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addDish(),
                          decoration: InputDecoration(
                            hintText: 'Dish name',
                            isDense: true,
                            filled: true,
                            fillColor: GoWhereColors.canvas,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                GoWhereRadii.button,
                              ),
                              borderSide: const BorderSide(
                                color: GoWhereColors.hairline,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(60, 44),
                        ),
                        onPressed: _addDish,
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: const ['loved', 'liked', 'skip'].map((verdict) {
                      return ChoiceChip(
                        label: Text(dishVerdictLabel(verdict)),
                        selected: _dishVerdict == verdict,
                        onSelected: (_) =>
                            setState(() => _dishVerdict = verdict),
                        showCheckmark: false,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  PhotoUploadField(
                    controller: _photoUrlController,
                    pendingPhoto: _pendingPhoto,
                    onPendingPhotoChanged: (photo) =>
                        setState(() => _pendingPhoto = photo),
                    enabled: !_saving,
                    label: 'Visit photo (optional)',
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: GoWhereColors.error,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _saving ? null : _saveVisit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_visited ? 'Save visit' : 'Remove visit'),
                ),
              ],
              if (dishNotes.isNotEmpty) ...[
                const SizedBox(height: 14),
                _PaperNote(
                  children: [
                    Text('Dish notes', style: textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final dish in dishNotes)
                          DishVerdictPill(dish: dish),
                      ],
                    ),
                  ],
                ),
              ],
              if (friendsVisits.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text("Friends' Logs", style: textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final visit in friendsVisits) ...[
                  _FriendVisitCard(
                    memberName: _memberName(visit.memberId),
                    visit: visit,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _memberName(String memberId) {
    for (final m in widget.members) {
      if (m.id == memberId) return m.displayName;
    }
    return 'Friend';
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 56),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        backgroundColor: selected ? GoWhereColors.mist : GoWhereColors.card,
        foregroundColor: selected
            ? GoWhereColors.primaryActive
            : GoWhereColors.ink,
        side: BorderSide(
          color: selected ? GoWhereColors.primary : GoWhereColors.hairline,
        ),
      ),
      onPressed: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _PaperNote extends StatelessWidget {
  const _PaperNote({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GoWhereColors.canvas,
        borderRadius: BorderRadius.circular(GoWhereRadii.card),
        border: Border.all(color: GoWhereColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _FriendVisitCard extends StatelessWidget {
  const _FriendVisitCard({required this.memberName, required this.visit});

  final String memberName;
  final PlaceVisit visit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return _PaperNote(
      children: [
        Row(
          children: [
            Expanded(child: Text(memberName, style: textTheme.titleMedium)),
            if (visit.rating != null)
              Text(
                '★ ${visit.rating}/5',
                style: const TextStyle(
                  color: GoWhereColors.star,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        if (visit.reviewNote != null && visit.reviewNote!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(visit.reviewNote!, style: textTheme.bodyMedium),
        ],
        if (visit.dishes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final dish in visit.dishes) DishVerdictPill(dish: dish),
            ],
          ),
        ],
      ],
    );
  }
}
