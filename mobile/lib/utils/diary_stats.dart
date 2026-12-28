import '../models/workspace_models.dart';

class DiaryEntry {
  const DiaryEntry({
    required this.place,
    required this.visit,
  });

  final Place place;
  final PlaceVisit visit;
}

class DiaryStats {
  const DiaryStats({
    required this.entries,
    required this.visitedCount,
    required this.wantToTryCount,
    required this.ratedCount,
    required this.averageRating,
    required this.topFavorites,
  });

  final List<DiaryEntry> entries;
  final int visitedCount;
  final int wantToTryCount;
  final int ratedCount;
  final double? averageRating;
  final List<DiaryEntry> topFavorites;
}

DiaryStats computeDiaryStats({
  required BoardMode mode,
  required List<Place> places,
  required List<PlaceVisit> visits,
  required String? activeMemberId,
  required bool everyone,
}) {
  final modePlaces = places.where((p) => p.boardMode == mode).toList();
  final placeById = {for (final place in modePlaces) place.id: place};

  final entries = <DiaryEntry>[];
  for (final visit in visits) {
    final place = placeById[visit.placeId];
    if (place == null) continue;
    if (!everyone && visit.memberId != activeMemberId) continue;
    entries.add(DiaryEntry(place: place, visit: visit));
  }

  entries.sort((a, b) => b.visit.visitedAt.compareTo(a.visit.visitedAt));

  final visitedIds = {for (final e in entries) e.place.id};
  final ratedEntries = entries
      .where((e) => e.visit.rating != null && e.visit.rating! > 0)
      .toList();

  double? avg;
  if (ratedEntries.isNotEmpty) {
    final sum = ratedEntries.fold<int>(0, (acc, e) => acc + e.visit.rating!);
    avg = sum / ratedEntries.length;
  }

  final sortedForFavorites = List<DiaryEntry>.from(ratedEntries)
    ..sort((a, b) {
      final ratingDiff = b.visit.rating!.compareTo(a.visit.rating!);
      if (ratingDiff != 0) return ratingDiff;
      return b.visit.visitedAt.compareTo(a.visit.visitedAt);
    });

  final favoritesByPlace = <String, DiaryEntry>{};
  for (final entry in sortedForFavorites) {
    if (favoritesByPlace.length >= 4) break;
    favoritesByPlace.putIfAbsent(entry.place.id, () => entry);
  }

  return DiaryStats(
    entries: entries,
    visitedCount: visitedIds.length,
    wantToTryCount: modePlaces.length - visitedIds.length,
    ratedCount: ratedEntries.length,
    averageRating: avg,
    topFavorites: favoritesByPlace.values.toList(),
  );
}
