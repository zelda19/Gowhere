import '../models/workspace_models.dart';
import 'haversine.dart';

enum VisitFilter { all, unvisited, visited }

class PlaceFilterState {
  const PlaceFilterState({
    this.query = '',
    this.maxBudgetTier,
    this.visitFilter = VisitFilter.all,
    this.includedTags = const {},
    this.excludedTags = const {},
    this.anchorLat,
    this.anchorLng,
    this.maxDistanceKm,
    this.groupFitOnly = false,
  });

  final String query;
  final int? maxBudgetTier;
  final VisitFilter visitFilter;
  final Set<String> includedTags;
  final Set<String> excludedTags;
  final double? anchorLat;
  final double? anchorLng;
  final double? maxDistanceKm;
  final bool groupFitOnly;

  bool get hasActiveFilters =>
      groupFitOnly ||
      query.trim().isNotEmpty ||
      maxBudgetTier != null ||
      visitFilter != VisitFilter.all ||
      includedTags.isNotEmpty ||
      excludedTags.isNotEmpty ||
      maxDistanceKm != null;

  PlaceFilterState copyWith({
    String? query,
    int? maxBudgetTier,
    bool clearMaxBudget = false,
    VisitFilter? visitFilter,
    Set<String>? includedTags,
    Set<String>? excludedTags,
    double? anchorLat,
    double? anchorLng,
    double? maxDistanceKm,
    bool clearDistance = false,
    bool? groupFitOnly,
  }) {
    return PlaceFilterState(
      query: query ?? this.query,
      maxBudgetTier: clearMaxBudget
          ? null
          : (maxBudgetTier ?? this.maxBudgetTier),
      visitFilter: visitFilter ?? this.visitFilter,
      includedTags: includedTags ?? this.includedTags,
      excludedTags: excludedTags ?? this.excludedTags,
      anchorLat: clearDistance ? null : (anchorLat ?? this.anchorLat),
      anchorLng: clearDistance ? null : (anchorLng ?? this.anchorLng),
      maxDistanceKm: clearDistance
          ? null
          : (maxDistanceKm ?? this.maxDistanceKm),
      groupFitOnly: groupFitOnly ?? this.groupFitOnly,
    );
  }

  PlaceFilterState toggleTag(String rawTag) {
    final tag = rawTag.trim().toLowerCase();
    final nextInclude = Set<String>.from(includedTags);
    final nextExclude = Set<String>.from(excludedTags)..remove(tag);

    if (nextInclude.contains(tag)) {
      nextInclude.remove(tag);
    } else {
      nextInclude.add(tag);
    }

    return copyWith(includedTags: nextInclude, excludedTags: nextExclude);
  }

  PlaceFilterState cycleTag(String rawTag) {
    final tag = rawTag.trim().toLowerCase();
    final nextInclude = Set<String>.from(includedTags);
    final nextExclude = Set<String>.from(excludedTags);

    if (nextInclude.contains(tag)) {
      nextInclude.remove(tag);
      nextExclude.add(tag);
    } else if (nextExclude.contains(tag)) {
      nextExclude.remove(tag);
    } else {
      nextInclude.add(tag);
    }

    return copyWith(includedTags: nextInclude, excludedTags: nextExclude);
  }

  PlaceFilterState cleared() => const PlaceFilterState();
}

List<Place> filterPlaces({
  required List<Place> places,
  required BoardMode mode,
  required PlaceFilterState filters,
  required Set<String> visitedPlaceIds,
  Set<String> groupVisitedPlaceIds = const {},
  int? groupBudgetCap,
  Map<String, Set<String>> dishNamesByPlaceId = const {},
}) {
  final needle = filters.query.trim().toLowerCase();
  final hasRadius =
      filters.anchorLat != null &&
      filters.anchorLng != null &&
      filters.maxDistanceKm != null;

  return places.where((place) {
    if (place.boardMode != mode) return false;

    if (filters.groupFitOnly) {
      if (groupVisitedPlaceIds.contains(place.id)) return false;
      if (groupBudgetCap != null && place.budgetTier > groupBudgetCap) {
        return false;
      }
    }

    if (filters.maxBudgetTier != null &&
        place.budgetTier > filters.maxBudgetTier!) {
      return false;
    }

    final isVisited = visitedPlaceIds.contains(place.id);
    if (filters.visitFilter == VisitFilter.unvisited && isVisited) {
      return false;
    }
    if (filters.visitFilter == VisitFilter.visited && !isVisited) {
      return false;
    }

    final placeTags = place.tags.map((t) => t.toLowerCase()).toSet();
    if (filters.includedTags.isNotEmpty &&
        !filters.includedTags.every(placeTags.contains)) {
      return false;
    }
    if (filters.excludedTags.any(placeTags.contains)) {
      return false;
    }

    if (hasRadius) {
      if (place.lat == null || place.lng == null) return false;
      final km = haversineKm(
        filters.anchorLat!,
        filters.anchorLng!,
        place.lat!,
        place.lng!,
      );
      if (km > filters.maxDistanceKm!) return false;
    }

    if (needle.isNotEmpty) {
      final haystacks = <String>[
        place.name,
        if (place.address != null) place.address!,
        if (place.notes != null) place.notes!,
        ...place.tags,
        ...?dishNamesByPlaceId[place.id],
      ];
      final matched = haystacks.any((h) => h.toLowerCase().contains(needle));
      if (!matched) return false;
    }

    return true;
  }).toList();
}
