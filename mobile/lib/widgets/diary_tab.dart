import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/diary_stats.dart';
import 'editorial_ui.dart';
import 'share_card_sheet.dart';

class DiaryTab extends StatefulWidget {
  const DiaryTab({
    super.key,
    required this.mode,
    required this.places,
    required this.visits,
    required this.activeMemberId,
    required this.members,
    required this.onOpenSpot,
  });

  final BoardMode mode;
  final List<Place> places;
  final List<PlaceVisit> visits;
  final String? activeMemberId;
  final List<Member> members;
  final ValueChanged<Place> onOpenSpot;

  @override
  State<DiaryTab> createState() => _DiaryTabState();
}

class _DiaryTabState extends State<DiaryTab> {
  bool _everyone = false;

  String _memberName(String memberId) {
    for (final m in widget.members) {
      if (m.id == memberId) return m.displayName;
    }
    return 'Friend';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stats = computeDiaryStats(
      mode: widget.mode,
      places: widget.places,
      visits: widget.visits,
      activeMemberId: widget.activeMemberId,
      everyone: _everyone,
    );

    final avgText = stats.averageRating != null
        ? '${stats.averageRating!.toStringAsFixed(1)} ★'
        : '—';

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SlidingPillToggle<bool>(
                  options: const [
                    SlidingPillOption(value: false, label: 'My Diary'),
                    SlidingPillOption(value: true, label: 'Everyone'),
                  ],
                  selected: _everyone,
                  onChanged: (next) => setState(() => _everyone = next),
                ),
                const SizedBox(height: 14),
                _BillOutSummaryCard(
                  modeLabel: widget.mode.label.toUpperCase(),
                  visitedCount: stats.visitedCount,
                  avgText: avgText,
                  wantToTryCount: stats.wantToTryCount,
                  onShare: () => showShareCardSheet(
                    context: context,
                    sheet: ShareCardSheet.billOut(
                      mode: widget.mode,
                      visitedCount: stats.visitedCount,
                      avgText: avgText,
                      wantToTryCount: stats.wantToTryCount,
                      topSpots: stats.topFavorites,
                    ),
                  ),
                ),
                if (stats.topFavorites.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('Top Favorites', style: textTheme.titleLarge),
                      const Spacer(),
                      Text(
                        'TOP ${stats.topFavorites.length}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: GoWhereColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 184,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const PageScrollPhysics(),
                      itemCount: stats.topFavorites.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final entry = stats.topFavorites[index];
                        final photo =
                            entry.visit.photoUrl ?? entry.place.imageUrl;
                        return _PolaroidFavoriteCard(
                          rank: index + 1,
                          entry: entry,
                          photoUrl: photo,
                          onTap: () => widget.onOpenSpot(entry.place),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Text('Visit Timeline', style: textTheme.titleLarge),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
        if (stats.entries.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 36,
                        color: GoWhereColors.muted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _everyone
                            ? 'No logged visits yet'
                            : 'Your diary is empty',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Open any spot and mark it visited to start your timeline.',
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            sliver: SliverList.builder(
              itemCount: stats.entries.length,
              itemBuilder: (context, index) {
                final entry = stats.entries[index];
                return _ReceiptTimelineCard(
                  entry: entry,
                  showMember: _everyone,
                  memberName: _memberName(entry.visit.memberId),
                  onTap: () => widget.onOpenSpot(entry.place),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _BillOutSummaryCard extends StatelessWidget {
  const _BillOutSummaryCard({
    required this.modeLabel,
    required this.visitedCount,
    required this.avgText,
    required this.wantToTryCount,
    required this.onShare,
  });

  final String modeLabel;
  final int visitedCount;
  final String avgText;
  final int wantToTryCount;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _BillMetric(
                      label: 'Visited',
                      value: '$visitedCount',
                      valueColor: GoWhereColors.sage,
                      textTheme: textTheme,
                    ),
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: GoWhereColors.hairline,
                  ),
                  Expanded(
                    child: _BillMetric(
                      label: 'Avg ★',
                      value: avgText,
                      valueColor: GoWhereColors.star,
                      textTheme: textTheme,
                    ),
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: GoWhereColors.hairline,
                  ),
                  Expanded(
                    child: _BillMetric(
                      label: 'Want to try',
                      value: '$wantToTryCount',
                      valueColor: GoWhereColors.primary,
                      textTheme: textTheme,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const DashedDivider(),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 32),
                Expanded(
                  child: Center(
                    child: Text(
                      'BILL OUT · $modeLabel DIARY',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: GoWhereColors.muted,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Share diary card',
                  onPressed: onShare,
                  icon: const Icon(
                    Icons.ios_share_rounded,
                    size: 16,
                    color: GoWhereColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BillMetric extends StatelessWidget {
  const _BillMetric({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.textTheme,
  });

  final String label;
  final String value;
  final Color valueColor;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: 22,
              color: valueColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: GoWhereColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PolaroidFavoriteCard extends StatelessWidget {
  const _PolaroidFavoriteCard({
    required this.rank,
    required this.entry,
    required this.photoUrl,
    required this.onTap,
  });

  final int rank;
  final DiaryEntry entry;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rankColor = rank == 1 ? GoWhereColors.primary : GoWhereColors.ink;

    return SizedBox(
      width: 148,
      child: PressableScale(
        child: Container(
          decoration: BoxDecoration(
            color: GoWhereColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GoWhereColors.hairline),
            boxShadow: const [
              BoxShadow(
                color: Color(0x121C2029),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _MiniPhoto(
                              url: photoUrl,
                              mode: entry.place.boardMode,
                            ),
                            Positioned(
                              left: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: rankColor,
                                  borderRadius: BorderRadius.circular(
                                    GoWhereRadii.pill,
                                  ),
                                ),
                                child: Text(
                                  '#$rank',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: GoWhereColors.card,
                                  borderRadius: BorderRadius.circular(
                                    GoWhereRadii.pill,
                                  ),
                                ),
                                child: Text(
                                  '★ ${entry.visit.rating}',
                                  style: const TextStyle(
                                    color: GoWhereColors.star,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                      child: Text(
                        entry.place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge?.copyWith(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptTimelineCard extends StatelessWidget {
  const _ReceiptTimelineCard({
    required this.entry,
    required this.showMember,
    required this.memberName,
    required this.onTap,
  });

  final DiaryEntry entry;
  final bool showMember;
  final String memberName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return RepaintBoundary(
      child: PressableScale(
        child: Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(GoWhereRadii.card),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        entry.visit.visitedAt.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: GoWhereColors.muted,
                        ),
                      ),
                      const Spacer(),
                      if (showMember)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: GoWhereColors.sage.withValues(alpha: 0.12),
                            borderRadius:
                                BorderRadius.circular(GoWhereRadii.pill),
                          ),
                          child: Text(
                            memberName,
                            style: const TextStyle(
                              color: GoWhereColors.sage,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  const DashedDivider(),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(GoWhereRadii.button),
                        child: SizedBox(
                          width: 58,
                          height: 58,
                          child: _MiniPhoto(
                            url: entry.visit.photoUrl ?? entry.place.imageUrl,
                            mode: entry.place.boardMode,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.place.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleLarge?.copyWith(
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  budgetLabels[entry.place.budgetTier] ??
                                      'Budget',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: GoWhereColors.muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (entry.visit.rating != null) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: GoWhereColors.star
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(
                                        GoWhereRadii.pill,
                                      ),
                                    ),
                                    child: Text(
                                      '★ ${entry.visit.rating}/5',
                                      style: const TextStyle(
                                        color: GoWhereColors.star,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (entry.visit.reviewNote != null &&
                      entry.visit.reviewNote!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      entry.visit.reviewNote!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: GoWhereColors.ink,
                      ),
                    ),
                  ],
                  if (entry.visit.dishes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final dish in entry.visit.dishes)
                          _DishVerdictPill(dish: dish),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DishVerdictPill extends StatelessWidget {
  const _DishVerdictPill({required this.dish});

  final VisitDish dish;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, prefix) = switch (dish.verdict) {
      'loved' => (
          GoWhereColors.sage.withValues(alpha: 0.12),
          GoWhereColors.sage,
          '♥',
        ),
      'skip' => (
          GoWhereColors.sand,
          GoWhereColors.muted,
          '×',
        ),
      _ => (
          GoWhereColors.mist,
          GoWhereColors.primary,
          '✓',
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      ),
      child: Text(
        '$prefix ${dish.name}',
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MiniPhoto extends StatelessWidget {
  const _MiniPhoto({
    required this.url,
    required this.mode,
  });

  final String? url;
  final BoardMode mode;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return ColoredBox(
        color: GoWhereColors.sand,
        child: Center(
          child: Icon(
            mode == BoardMode.trip
                ? Icons.landscape_rounded
                : Icons.restaurant_rounded,
            color: GoWhereColors.muted,
            size: 24,
          ),
        ),
      );
    }
    return Image.network(
      url!,
      fit: BoxFit.cover,
      cacheWidth: 240,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => ColoredBox(
        color: GoWhereColors.sand,
        child: Center(
          child: Icon(
            mode == BoardMode.trip
                ? Icons.landscape_rounded
                : Icons.restaurant_rounded,
            color: GoWhereColors.muted,
            size: 24,
          ),
        ),
      ),
    );
  }
}
