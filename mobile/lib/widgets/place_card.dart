import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import 'editorial_ui.dart';
import 'member_picker_sheet.dart';

class PlaceCard extends StatelessWidget {
  const PlaceCard({
    super.key,
    required this.place,
    required this.myVisit,
    required this.onTap,
    this.visitedByMembers = const [],
    this.showVotePill = false,
    this.upvoteCount = 0,
    this.isUpvotedByMe = false,
    this.onToggleUpvote,
  });

  final Place place;
  final PlaceVisit? myVisit;
  final VoidCallback onTap;
  final List<Member> visitedByMembers;
  final bool showVotePill;
  final int upvoteCount;
  final bool isUpvotedByMe;
  final VoidCallback? onToggleUpvote;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final budgetText = budgetLabels[place.budgetTier] ?? 'Budget';
    final badge = _buildBadge();
    final hasPhoto = place.imageUrl != null && place.imageUrl!.isNotEmpty;
    final metadataParts = <String>[
      if (place.estCostPhp != null) '~${place.estCostPhp} PHP/person',
      if (place.tags.isNotEmpty) place.tags.join(' · '),
    ];

    return RepaintBoundary(
      child: PressableScale(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildPhoto(context, hasPhoto),
                      if (hasPhoto)
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.55, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Color(0x451C2029),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: badge.backgroundColor,
                            borderRadius:
                                BorderRadius.circular(GoWhereRadii.pill),
                            border: Border.all(color: GoWhereColors.hairline),
                          ),
                          child: Text(
                            badge.label,
                            style: TextStyle(
                              color: badge.textColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (visitedByMembers.isNotEmpty)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: _VisitedAvatarStack(
                            members: visitedByMembers,
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              place.name,
                              style: textTheme.titleLarge?.copyWith(fontSize: 19),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: GoWhereColors.sand,
                              borderRadius:
                                  BorderRadius.circular(GoWhereRadii.pill),
                            ),
                            child: Text(
                              budgetText,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                              style: const TextStyle(
                                color: GoWhereColors.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (showVotePill || metadataParts.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: metadataParts.isNotEmpty
                                  ? Text(
                                      metadataParts.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: GoWhereColors.muted,
                                        fontSize: 13,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            if (showVotePill) ...[
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: onToggleUpvote,
                                borderRadius:
                                    BorderRadius.circular(GoWhereRadii.pill),
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 32),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isUpvotedByMe
                                        ? GoWhereColors.primary
                                        : GoWhereColors.mist,
                                    borderRadius: BorderRadius.circular(
                                      GoWhereRadii.pill,
                                    ),
                                    border: Border.all(
                                      color: isUpvotedByMe
                                          ? GoWhereColors.primary
                                          : GoWhereColors.hairline,
                                    ),
                                  ),
                                  child: Text(
                                    '▲ $upvoteCount',
                                    style: TextStyle(
                                      color: isUpvotedByMe
                                          ? Colors.white
                                          : GoWhereColors.ink,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto(BuildContext context, bool hasPhoto) {
    if (!hasPhoto) {
      return MonogramStamp(
        name: place.name,
        mode: place.boardMode,
      );
    }
    return Image.network(
      place.imageUrl!,
      fit: BoxFit.cover,
      cacheWidth: 900,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => MonogramStamp(
        name: place.name,
        mode: place.boardMode,
      ),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return MonogramStamp(
          name: place.name,
          mode: place.boardMode,
        );
      },
    );
  }

  _BadgeSpec _buildBadge() {
    final visit = myVisit;
    if (visit != null) {
      if (visit.rating != null && visit.rating! > 0) {
        return _BadgeSpec(
          label: '★ ${visit.rating}/5',
          backgroundColor: GoWhereColors.card,
          textColor: GoWhereColors.star,
        );
      }
      return const _BadgeSpec(
        label: 'Visited ✓',
        backgroundColor: GoWhereColors.card,
        textColor: GoWhereColors.sage,
      );
    }
    return const _BadgeSpec(
      label: 'Want to try',
      backgroundColor: GoWhereColors.card,
      textColor: GoWhereColors.ink,
    );
  }
}

class MonogramStamp extends StatelessWidget {
  const MonogramStamp({
    super.key,
    required this.name,
    required this.mode,
  });

  final String name;
  final BoardMode mode;

  static const List<_StampPalette> _palettes = [
    _StampPalette(
      bg: GoWhereColors.mist,
      border: Color(0xFFC8D7F4),
      fg: GoWhereColors.primary,
    ),
    _StampPalette(
      bg: Color(0xFFEAF5EF),
      border: Color(0xFFBFDDC9),
      fg: GoWhereColors.sage,
    ),
    _StampPalette(
      bg: GoWhereColors.sand,
      border: Color(0xFFDCD3C6),
      fg: GoWhereColors.ink,
    ),
    _StampPalette(
      bg: Color(0xFFFCF3E3),
      border: Color(0xFFEED7AD),
      fg: GoWhereColors.star,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter =
        trimmed.isNotEmpty ? trimmed.characters.first.toUpperCase() : '?';
    var hash = 0;
    for (final code in trimmed.codeUnits) {
      hash = (hash * 31 + code) & 0x7FFFFFFF;
    }
    final palette = _palettes[hash % _palettes.length];
    final icon = mode == BoardMode.trip
        ? Icons.landscape_rounded
        : Icons.restaurant_rounded;
    final serifStyle = Theme.of(context).textTheme.displayMedium;

    return ColoredBox(
      color: palette.bg,
      child: Center(
        child: Container(
          width: 96,
          height: 96,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: GoWhereColors.canvas.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border, width: 1.2),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: palette.border.withValues(alpha: 0.85),
                width: 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  letter,
                  style: serifStyle?.copyWith(
                    color: palette.fg,
                    fontSize: 34,
                    height: 1.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Icon(
                  icon,
                  size: 14,
                  color: palette.fg.withValues(alpha: 0.72),
                ),
              ],
            ),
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
    const double radius = 10;
    const double diameter = radius * 2 + 3; // includes 1.5px white ring
    const double step = 14;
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
                      fontSize: 9.5,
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

class _StampPalette {
  const _StampPalette({
    required this.bg,
    required this.border,
    required this.fg,
  });

  final Color bg;
  final Color border;
  final Color fg;
}

class _BadgeSpec {
  const _BadgeSpec({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
}
