import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/external_url_policy.dart';
import 'editorial_ui.dart';
import 'member_picker_sheet.dart';

class PlaceCard extends StatelessWidget {
  const PlaceCard({
    super.key,
    required this.place,
    required this.myVisit,
    required this.onTap,
    this.visitedByMembers = const [],
    this.averageRating,
    this.showVotePill = false,
    this.upvoteCount = 0,
    this.isUpvotedByMe = false,
    this.onToggleUpvote,
  });

  final Place place;
  final PlaceVisit? myVisit;
  final VoidCallback onTap;
  final List<Member> visitedByMembers;
  final double? averageRating;
  final bool showVotePill;
  final int upvoteCount;
  final bool isUpvotedByMe;
  final VoidCallback? onToggleUpvote;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final budget = budgetLabels[place.budgetTier] ?? 'Budget';
    final visited = visitedByMembers.isNotEmpty || myVisit != null;
    final area = place.address?.split(',').first.trim();
    final metadata = [
      if (area != null && area.isNotEmpty) area,
      if (area == null || area.isEmpty)
        if (place.tags.isNotEmpty) place.tags.first,
      budget,
      if (averageRating != null) '★ ${averageRating!.toStringAsFixed(1)}',
    ];

    return RepaintBoundary(
      child: PressableScale(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  SpotThumbnail(place: place, size: 76),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.name,
                          style: text.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          metadata.join(' · '),
                          style: text.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (visitedByMembers.isNotEmpty)
                              _VisitedAvatarStack(members: visitedByMembers)
                            else
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: visited
                                    ? GoWhereColors.sage
                                    : GoWhereColors.primary,
                              ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                visited
                                    ? 'Visited by ${visitedByMembers.isEmpty ? 1 : visitedByMembers.length}'
                                    : [
                                        'Want to try',
                                        if (place.tags.isNotEmpty)
                                          place.tags.first
                                        else if (place.estCostPhp != null)
                                          'PHP ${place.estCostPhp}',
                                      ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: visited
                                      ? GoWhereColors.onSageTint
                                      : GoWhereColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (showVotePill)
                    Tooltip(
                      message: isUpvotedByMe ? 'Remove upvote' : 'Upvote',
                      child: OutlinedButton(
                        onPressed: onToggleUpvote,
                        style: OutlinedButton.styleFrom(
                          fixedSize: const Size(44, 50),
                          minimumSize: const Size(44, 50),
                          padding: EdgeInsets.zero,
                          backgroundColor: isUpvotedByMe
                              ? GoWhereColors.mist
                              : GoWhereColors.card,
                          foregroundColor: isUpvotedByMe
                              ? GoWhereColors.primaryActive
                              : GoWhereColors.ink,
                          side: BorderSide(
                            color: isUpvotedByMe
                                ? GoWhereColors.primary
                                : GoWhereColors.hairline,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.arrow_drop_up_rounded, size: 20),
                            Text(
                              '$upvoteCount',
                              style: GoWhereTheme.monoStyle(
                                color: isUpvotedByMe
                                    ? GoWhereColors.primaryActive
                                    : GoWhereColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: GoWhereColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SpotThumbnail extends StatelessWidget {
  const SpotThumbnail({super.key, required this.place, required this.size});

  final Place place;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = MonogramStamp(name: place.name, mode: place.boardMode);
    final safeUri = ExternalUrlPolicy.validateImageUrl(place.imageUrl);
    return ClipRRect(
      borderRadius: BorderRadius.circular(GoWhereRadii.thumb),
      child: SizedBox.square(
        dimension: size,
        child: safeUri == null
            ? fallback
            : Image.network(
                safeUri.toString(),
                fit: BoxFit.cover,
                cacheWidth: 240,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback,
                frameBuilder: (_, child, frame, syncLoaded) =>
                    frame != null || syncLoaded ? child : fallback,
              ),
      ),
    );
  }
}

class MonogramStamp extends StatelessWidget {
  const MonogramStamp({super.key, required this.name, required this.mode});

  final String name;
  final BoardMode mode;

  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? '?'
        : words.length == 1
        ? words.first.characters.take(2).toString()
        : words.take(2).map((word) => word.characters.first).join();
    final isTrip = mode == BoardMode.trip;
    return ColoredBox(
      color: isTrip ? GoWhereColors.sand : GoWhereColors.mist,
      child: Center(
        child: Text(
          initials.toUpperCase(),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: isTrip ? GoWhereColors.ink : GoWhereColors.primaryActive,
          ),
        ),
      ),
    );
  }
}

class _VisitedAvatarStack extends StatelessWidget {
  const _VisitedAvatarStack({required this.members});

  final List<Member> members;

  @override
  Widget build(BuildContext context) {
    final visible = members.take(3).toList();
    const double radius = 7;
    const double diameter = radius * 2 + 3; // includes 1.5px white ring
    const double step = 11;
    final width = diameter + (visible.length - 1) * step;

    return SizedBox(
      width: width,
      height: diameter,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i += 1)
            Positioned(
              left: i * step,
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: CircleAvatar(
                  radius: radius,
                  backgroundColor: parseAvatarColor(
                    visible[i].avatarColor,
                    visible[i].displayName,
                  ),
                  child: Text(
                    visible[i].displayName.isNotEmpty
                        ? visible[i].displayName.characters.first.toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
