import '../models/workspace_models.dart';

Outing? activeOutingForMode(List<Outing> outings, BoardMode mode) {
  final modeOutings = outings.where((o) => o.boardMode == mode).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  for (final outing in modeOutings) {
    if (outing.status == 'open') return outing;
  }
  for (final outing in modeOutings) {
    if (outing.status == 'locked') return outing;
  }
  return null;
}

class PlaceVoteTally {
  const PlaceVoteTally({
    required this.place,
    required this.upvotes,
    required this.vetoes,
    required this.myVote,
  });

  final Place place;
  final int upvotes;
  final int vetoes;
  final String? myVote;

  int get netScore => upvotes - vetoes;
}

List<PlaceVoteTally> tallyOutingPlaces({
  required Outing outing,
  required List<Place> places,
  required List<Vote> votes,
  required String? activeMemberId,
}) {
  final outingVotes = votes.where((v) => v.outingId == outing.id).toList();
  final modePlaces =
      places.where((p) => p.boardMode == outing.boardMode).toList();

  final tallies = modePlaces.map((place) {
    var upvotes = 0;
    var vetoes = 0;
    String? myVote;

    for (final vote in outingVotes) {
      if (vote.placeId != place.id) continue;
      if (vote.voteType == 'up') {
        upvotes += 1;
      } else if (vote.voteType == 'veto') {
        vetoes += 1;
      }
      if (activeMemberId != null && vote.memberId == activeMemberId) {
        myVote = vote.voteType;
      }
    }

    return PlaceVoteTally(
      place: place,
      upvotes: upvotes,
      vetoes: vetoes,
      myVote: myVote,
    );
  }).toList();

  tallies.sort((a, b) {
    final upDiff = b.upvotes.compareTo(a.upvotes);
    if (upDiff != 0) return upDiff;
    final vetoDiff = a.vetoes.compareTo(b.vetoes);
    if (vetoDiff != 0) return vetoDiff;
    return a.place.name.toLowerCase().compareTo(b.place.name.toLowerCase());
  });

  return tallies;
}

List<Place> tiedTopPlaces(List<PlaceVoteTally> tallies) {
  if (tallies.isEmpty) return const [];
  var maxUpvotes = 0;
  for (final tally in tallies) {
    if (tally.upvotes > maxUpvotes) {
      maxUpvotes = tally.upvotes;
    }
  }
  if (maxUpvotes == 0) return const [];
  return tallies
      .where((t) => t.upvotes == maxUpvotes)
      .map((t) => t.place)
      .toList();
}

int? effectiveGroupBudgetCap(List<Rsvp> rsvps) {
  int? minForStatus(String status) {
    int? minTier;
    for (final rsvp in rsvps) {
      if (rsvp.status != status || rsvp.maxBudgetTier == null) continue;
      final tier = rsvp.maxBudgetTier!;
      if (minTier == null || tier < minTier) {
        minTier = tier;
      }
    }
    return minTier;
  }

  return minForStatus('going') ?? minForStatus('maybe');
}

int remainingVotesForMember({
  required Outing outing,
  required List<Vote> votes,
  required String memberId,
}) {
  final used = votes
      .where(
        (v) =>
            v.outingId == outing.id &&
            v.memberId == memberId &&
            v.voteType == 'up',
      )
      .length;
  final left = outing.maxVotesPerMember - used;
  return left < 0 ? 0 : left;
}
