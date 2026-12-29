import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/diary_stats.dart';
import '../utils/external_url_policy.dart';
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

    final bottomPadding = 112 + MediaQuery.paddingOf(context).bottom;
    final visitCounts = <String, int>{};
    final tagCounts = <String, int>{};
    int? estimatedSpend;
    for (final entry in stats.entries) {
      visitCounts.update(
        entry.place.name,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      for (final tag in entry.place.tags) {
        tagCounts.update(tag, (count) => count + 1, ifAbsent: () => 1);
      }
      if (entry.place.estCostPhp case final cost?) {
        estimatedSpend = (estimatedSpend ?? 0) + cost;
      }
    }
    final topTag = _mostFrequent(tagCounts);
    final mostVisited = _mostFrequent(visitCounts);

    final avgText = stats.averageRating != null
        ? '★ ${stats.averageRating!.toStringAsFixed(1)}'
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
                  estimatedSpend: estimatedSpend,
                  footerLabel: topTag == null ? 'Most visited' : 'Top tag',
                  footerValue: topTag ?? mostVisited,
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
                  Text('Top 4 Favorites', style: textTheme.titleLarge),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 162,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: stats.topFavorites.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final entry = stats.topFavorites[index];
                        final photo =
                            entry.visit.photoUrl ?? entry.place.imageUrl;
                        return _PolaroidFavoriteCard(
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
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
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
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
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

String? _mostFrequent(Map<String, int> counts) {
  String? best;
  var bestCount = 0;
  for (final entry in counts.entries) {
    if (entry.value > bestCount) {
      best = entry.key;
      bestCount = entry.value;
    }
  }
  return best;
}

class _BillOutSummaryCard extends StatelessWidget {
  const _BillOutSummaryCard({
    required this.modeLabel,
    required this.visitedCount,
    required this.avgText,
    required this.wantToTryCount,
    required this.estimatedSpend,
    required this.footerLabel,
    required this.footerValue,
    required this.onShare,
  });

  final String modeLabel;
  final int visitedCount;
  final String avgText;
  final int wantToTryCount;
  final int? estimatedSpend;
  final String footerLabel;
  final String? footerValue;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final monthLabel = localizations
        .formatMonthYear(DateTime.now())
        .toUpperCase();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text('Bill Out', style: text.titleLarge)),
                Flexible(
                  child: Text(
                    '$monthLabel · $modeLabel',
                    textAlign: TextAlign.end,
                    style: GoWhereTheme.monoStyle(fontSize: 10),
                  ),
                ),
                IconButton(
                  tooltip: 'Share diary card',
                  onPressed: onShare,
                  icon: const Icon(
                    Icons.ios_share_rounded,
                    size: 18,
                    color: GoWhereColors.primary,
                  ),
                ),
              ],
            ),
            const DashedDivider(),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _BillMetric(
                    label: 'Visited',
                    value: '$visitedCount spots',
                  ),
                ),
                Expanded(
                  child: _BillMetric(label: 'Avg rating', value: avgText),
                ),
                Expanded(
                  child: _BillMetric(
                    label: estimatedSpend == null
                        ? 'Want to try'
                        : 'Est. spend',
                    value: estimatedSpend == null
                        ? '$wantToTryCount'
                        : 'PHP ${localizations.formatDecimal(estimatedSpend!)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const DashedDivider(),
            if (footerValue != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Text(footerLabel, style: text.bodySmall)),
                  Flexible(
                    flex: 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: GoWhereColors.sageTint,
                        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          footerValue!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: GoWhereColors.onSageTint,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BillMetric extends StatelessWidget {
  const _BillMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(value, style: GoWhereTheme.monoStyle(color: GoWhereColors.ink)),
      ],
    );
  }
}

class _PolaroidFavoriteCard extends StatelessWidget {
  const _PolaroidFavoriteCard({
    required this.entry,
    required this.photoUrl,
    required this.onTap,
  });

  final DiaryEntry entry;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: 144,
      child: PressableScale(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(GoWhereRadii.thumb),
                      child: _MiniPhoto(
                        url: photoUrl,
                        mode: entry.place.boardMode,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    entry.place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '★ ${entry.visit.rating!.toStringAsFixed(1)} · ${budgetLabels[entry.place.budgetTier] ?? 'Budget'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoWhereTheme.monoStyle(
                      color: GoWhereColors.onSageTint,
                    ),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.place.name,
                          style: textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (entry.place.estCostPhp case final cost?) ...[
                        const SizedBox(width: 8),
                        Text(
                          'PHP ${MaterialLocalizations.of(context).formatDecimal(cost)}',
                          style: GoWhereTheme.monoStyle(
                            color: GoWhereColors.ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (DateTime.tryParse(entry.visit.visitedAt)
                          case final date?)
                        MaterialLocalizations.of(context)
                            .formatShortDate(date.toLocal())
                      else
                        entry.visit.visitedAt,
                      if (entry.place.address case final address?
                          when address.trim().isNotEmpty)
                        address.split(',').first.trim(),
                      if (showMember) memberName,
                      if (entry.visit.rating case final rating?) '★ $rating',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                  if (entry.visit.photoUrl case final photo?
                      when photo.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(GoWhereRadii.thumb),
                      child: SizedBox.square(
                        dimension: 56,
                        child: _MiniPhoto(
                          url: photo,
                          mode: entry.place.boardMode,
                        ),
                      ),
                    ),
                  ],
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
                          DishVerdictPill(dish: dish),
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

class _MiniPhoto extends StatelessWidget {
  const _MiniPhoto({required this.url, required this.mode});

  final String? url;
  final BoardMode mode;

  @override
  Widget build(BuildContext context) {
    final safeUri = ExternalUrlPolicy.validateImageUrl(url);
    if (safeUri == null) {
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
      safeUri.toString(),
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
