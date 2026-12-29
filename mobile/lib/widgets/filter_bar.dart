import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/place_filters.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.mode,
    required this.filters,
    required this.availableTags,
    required this.searchController,
    required this.onChanged,
    this.showGroupFit = false,
  });

  final bool showGroupFit;
  final BoardMode mode;
  final PlaceFilterState filters;
  final List<String> availableTags;
  final TextEditingController searchController;
  final ValueChanged<PlaceFilterState> onChanged;

  bool get _hasSheetFilters =>
      filters.visitFilter != VisitFilter.all || filters.maxBudgetTier != null;

  Future<void> _openFilterSheet(BuildContext context) async {
    final result = await showModalBottomSheet<PlaceFilterState>(
      context: context,
      sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
      backgroundColor: GoWhereColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(GoWhereRadii.sheet),
        ),
      ),
      builder: (ctx) => _FilterSheetBody(initialFilters: filters),
    );
    if (result != null && context.mounted) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSheetFilters = _hasSheetFilters;
    final unvisitedSelected = filters.visitFilter == VisitFilter.unvisited;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 46,
          decoration: BoxDecoration(
            color: GoWhereColors.card,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
            border: Border.all(color: GoWhereColors.hairline),
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Icon(
                Icons.search_rounded,
                size: 19,
                color: GoWhereColors.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: (value) =>
                      onChanged(filters.copyWith(query: value)),
                  style: const TextStyle(
                    fontSize: 14,
                    color: GoWhereColors.ink,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Search spots, dishes, or tags...',
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: GoWhereColors.muted,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (filters.query.isNotEmpty)
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  tooltip: 'Clear search',
                  onPressed: () {
                    searchController.clear();
                    onChanged(filters.copyWith(query: ''));
                  },
                ),
              Container(width: 1, height: 22, color: GoWhereColors.hairline),
              Tooltip(
                message: 'Filters',
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(GoWhereRadii.pill),
                  ),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _openFilterSheet(context);
                  },
                  child: SizedBox(
                    height: 46,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 19,
                            color: hasSheetFilters
                                ? GoWhereColors.primary
                                : GoWhereColors.ink,
                          ),
                          if (hasSheetFilters)
                            Positioned(
                              top: 10,
                              right: -2,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: GoWhereColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _FilterChipPill(
                label: 'Want to try',
                selected: unvisitedSelected,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(
                    filters.copyWith(
                      visitFilter: unvisitedSelected
                          ? VisitFilter.all
                          : VisitFilter.unvisited,
                    ),
                  );
                },
              ),
              if (showGroupFit) ...[
                const SizedBox(width: 6),
                _FilterChipPill(
                  label: 'Fits group',
                  selected: filters.groupFitOnly,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(
                      filters.copyWith(groupFitOnly: !filters.groupFitOnly),
                    );
                  },
                ),
              ],
              const SizedBox(width: 6),
              _FilterChipPill(
                label: 'Budget',
                selected: filters.maxBudgetTier == 1,
                onTap: () => onChanged(
                  filters.copyWith(
                    maxBudgetTier: 1,
                    clearMaxBudget: filters.maxBudgetTier == 1,
                  ),
                ),
              ),
              for (final tag in availableTags) ...[
                const SizedBox(width: 6),
                _FilterChipPill(
                  label: tag,
                  selected: filters.includedTags.contains(tag.toLowerCase()),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(filters.toggleTag(tag));
                  },
                ),
              ],
              if (filters.hasActiveFilters) ...[
                const SizedBox(width: 6),
                _FilterChipPill(
                  label: 'Clear',
                  selected: false,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    searchController.clear();
                    onChanged(filters.cleared());
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.minHeight = 44,
    this.horizontalPadding = 13,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double minHeight;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? GoWhereColors.mist : GoWhereColors.card,
          borderRadius: BorderRadius.circular(GoWhereRadii.pill),
          border: Border.all(
            color: selected ? GoWhereColors.primary : GoWhereColors.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? GoWhereColors.primaryActive
                    : GoWhereColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheetBody extends StatefulWidget {
  const _FilterSheetBody({required this.initialFilters});

  final PlaceFilterState initialFilters;

  @override
  State<_FilterSheetBody> createState() => _FilterSheetBodyState();
}

class _FilterSheetBodyState extends State<_FilterSheetBody> {
  late VisitFilter _visitFilter;
  late int? _maxBudgetTier;

  @override
  void initState() {
    super.initState();
    _visitFilter = widget.initialFilters.visitFilter;
    _maxBudgetTier = widget.initialFilters.maxBudgetTier;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              children: [
                Expanded(
                  child: Text('Filters', style: textTheme.headlineMedium),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _visitFilter = VisitFilter.all;
                      _maxBudgetTier = null;
                    });
                  },
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Visit', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in VisitFilter.values)
                  _FilterChipPill(
                    label: switch (option) {
                      VisitFilter.all => 'All',
                      VisitFilter.unvisited => 'Unvisited',
                      VisitFilter.visited => 'Visited',
                    },
                    selected: _visitFilter == option,
                    minHeight: 44,
                    horizontalPadding: 15,
                    onTap: () => setState(() => _visitFilter = option),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Max Budget', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChipPill(
                  label: 'Any',
                  selected: _maxBudgetTier == null,
                  minHeight: 44,
                  horizontalPadding: 15,
                  onTap: () => setState(() => _maxBudgetTier = null),
                ),
                for (final entry in budgetLabels.entries)
                  _FilterChipPill(
                    label: entry.value,
                    selected: _maxBudgetTier == entry.key,
                    minHeight: 44,
                    horizontalPadding: 15,
                    onTap: () => setState(() => _maxBudgetTier = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(
                  widget.initialFilters.copyWith(
                    visitFilter: _visitFilter,
                    maxBudgetTier: _maxBudgetTier,
                    clearMaxBudget: _maxBudgetTier == null,
                  ),
                );
              },
              child: const Text('Show spots'),
            ),
          ],
        ),
      ),
    );
  }
}
