import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../theme/gowhere_theme.dart';
import 'photo_upload_field.dart';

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
  required List<Member> members,
  required List<PlaceVisit> visits,
  required GoWhereApi api,
}) {
  return showModalBottomSheet<SpotDetailAction>(
    context: context,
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
      members: members,
      visits: visits,
      api: api,
    ),
  );
}

class _SpotDetailSheetBody extends StatefulWidget {
  const _SpotDetailSheetBody({
    required this.shareCode,
    required this.place,
    required this.activeMember,
    required this.members,
    required this.visits,
    required this.api,
  });

  final String shareCode;
  final Place place;
  final Member activeMember;
  final List<Member> members;
  final List<PlaceVisit> visits;
  final GoWhereApi api;

  @override
  State<_SpotDetailSheetBody> createState() => _SpotDetailSheetBodyState();
}

class _SpotDetailSheetBodyState extends State<_SpotDetailSheetBody> {
  late bool _visited;
  int? _rating;
  late final TextEditingController _reviewController;
  late final TextEditingController _photoUrlController;
  final TextEditingController _dishController = TextEditingController();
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
    if (raw == null) return;
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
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
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final visit = await widget.api.setPlaceVisit(
        shareCode: widget.shareCode,
        placeId: widget.place.id,
        memberId: widget.activeMember.id,
        visited: _visited,
        rating: _rating,
        reviewNote: _reviewController.text,
        dishes: _dishes,
        photoUrl: _photoUrlController.text,
      );
      await HapticFeedback.lightImpact();
      if (!mounted) return;
      Navigator.of(context).pop(SpotDetailAction.visitSaved(visit));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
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
                  Expanded(
                    child: Text(place.name, style: textTheme.headlineMedium),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pop(const SpotDetailAction.edit()),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              if (place.imageUrl != null && place.imageUrl!.isNotEmpty) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(GoWhereRadii.card),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      place.imageUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: GoWhereColors.sand,
                        child: Center(child: Icon(Icons.broken_image_outlined)),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Chip(label: Text(budgetText)),
                  if (place.estCostPhp != null)
                    Chip(label: Text('~${place.estCostPhp} PHP/person')),
                  Chip(label: Text(place.boardMode.label)),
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
              if ((place.mapsUrl != null && place.mapsUrl!.isNotEmpty) ||
                  (place.lat != null && place.lng != null)) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                  ),
                  onPressed: _openInMaps,
                  icon: const Icon(Icons.directions_outlined, size: 18),
                  label: const Text('Open in Maps'),
                ),
              ],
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
                      borderRadius: BorderRadius.circular(GoWhereRadii.button),
                      borderSide:
                          const BorderSide(color: GoWhereColors.hairline),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Dishes (${_dishes.length}/15)',
                    style: textTheme.titleMedium),
                const SizedBox(height: 6),
                if (_dishes.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < _dishes.length; i += 1)
                        InputChip(
                          label: Text(
                            '${_dishes[i].name} · ${_verdictLabel(_dishes[i].verdict)}',
                          ),
                          onDeleted: () => setState(() => _dishes.removeAt(i)),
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
                            borderRadius:
                                BorderRadius.circular(GoWhereRadii.button),
                            borderSide:
                                const BorderSide(color: GoWhereColors.hairline),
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
                      label: Text(_verdictLabel(verdict)),
                      selected: _dishVerdict == verdict,
                      onSelected: (_) => setState(() => _dishVerdict = verdict),
                      showCheckmark: false,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                PhotoUploadField(
                  shareCode: widget.shareCode,
                  memberId: widget.activeMember.id,
                  api: widget.api,
                  controller: _photoUrlController,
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

String _verdictLabel(String verdict) {
  return switch (verdict) {
    'loved' => 'Loved',
    'skip' => 'Skip',
    _ => 'Liked',
  };
}

class _FriendVisitCard extends StatelessWidget {
  const _FriendVisitCard({
    required this.memberName,
    required this.visit,
  });

  final String memberName;
  final PlaceVisit visit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GoWhereColors.canvas,
        borderRadius: BorderRadius.circular(GoWhereRadii.card),
        border: Border.all(color: GoWhereColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
              children: visit.dishes
                  .map(
                    (d) => Chip(
                      label: Text(
                        '${d.name} · ${_verdictLabel(d.verdict)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
