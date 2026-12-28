enum BoardMode {
  eat,
  trip;

  static BoardMode fromString(String? value) =>
      value == 'trip' ? BoardMode.trip : BoardMode.eat;

  String get value => name;
  String get label => this == BoardMode.eat ? 'Eat' : 'Trip';
}

final RegExp _shareCodeRegex = RegExp(r'^[A-Za-z0-9_-]{8,32}$');
final RegExp _shareUrlPathRegex = RegExp(r'/w/([A-Za-z0-9_-]+)');

String? extractShareCode(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  if (_shareCodeRegex.hasMatch(trimmed)) {
    return trimmed;
  }

  final uri = Uri.tryParse(trimmed);
  if (uri != null && uri.path.contains('/w/')) {
    final match = _shareUrlPathRegex.firstMatch(uri.path);
    final candidate = match?.group(1);
    if (candidate != null && _shareCodeRegex.hasMatch(candidate)) {
      return candidate;
    }
  }

  final fallback = _shareUrlPathRegex.firstMatch(trimmed)?.group(1);
  if (fallback != null && _shareCodeRegex.hasMatch(fallback)) {
    return fallback;
  }

  return null;
}

class Workspace {
  const Workspace({
    required this.id,
    required this.name,
    required this.shareCode,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String shareCode;
  final String createdAt;

  factory Workspace.fromJson(Map<String, dynamic> json) {
    return Workspace(
      id: json['id'] as String,
      name: json['name'] as String,
      shareCode: json['share_code'] as String,
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'share_code': shareCode,
        'created_at': createdAt,
      };
}

class Member {
  const Member({
    required this.id,
    required this.workspaceId,
    required this.displayName,
    this.avatarColor,
    required this.createdAt,
  });

  final String id;
  final String workspaceId;
  final String displayName;
  final String? avatarColor;
  final String createdAt;

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(
      id: json['id'] as String,
      workspaceId: json['workspace_id'] as String,
      displayName: json['display_name'] as String,
      avatarColor: json['avatar_color'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'workspace_id': workspaceId,
        'display_name': displayName,
        'avatar_color': avatarColor,
        'created_at': createdAt,
      };
}

class Place {
  const Place({
    required this.id,
    required this.workspaceId,
    required this.boardMode,
    required this.name,
    this.address,
    this.lat,
    this.lng,
    this.mapsUrl,
    this.sourceUrl,
    this.imageUrl,
    required this.budgetTier,
    this.estCostPhp,
    required this.tags,
    this.notes,
    this.addedBy,
    required this.createdAt,
  });

  final String id;
  final String workspaceId;
  final BoardMode boardMode;
  final String name;
  final String? address;
  final double? lat;
  final double? lng;
  final String? mapsUrl;
  final String? sourceUrl;
  final String? imageUrl;
  final int budgetTier;
  final int? estCostPhp;
  final List<String> tags;
  final String? notes;
  final String? addedBy;
  final String createdAt;

  factory Place.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList()
        : const <String>[];

    return Place(
      id: json['id'] as String,
      workspaceId: json['workspace_id'] as String,
      boardMode: BoardMode.fromString(json['board_mode'] as String?),
      name: json['name'] as String,
      address: json['address'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      mapsUrl: json['maps_url'] as String?,
      sourceUrl: json['source_url'] as String?,
      imageUrl: json['image_url'] as String?,
      budgetTier: (json['budget_tier'] as num?)?.toInt() ?? 1,
      estCostPhp: (json['est_cost_php'] as num?)?.toInt(),
      tags: tags,
      notes: json['notes'] as String?,
      addedBy: json['added_by'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'workspace_id': workspaceId,
        'board_mode': boardMode.value,
        'name': name,
        'address': address,
        'lat': lat,
        'lng': lng,
        'maps_url': mapsUrl,
        'source_url': sourceUrl,
        'image_url': imageUrl,
        'budget_tier': budgetTier,
        'est_cost_php': estCostPhp,
        'tags': tags,
        'notes': notes,
        'added_by': addedBy,
        'created_at': createdAt,
      };
}

class VisitDish {
  const VisitDish({
    required this.name,
    required this.verdict,
  });

  final String name;
  final String verdict;

  factory VisitDish.fromJson(Map<String, dynamic> json) {
    return VisitDish(
      name: (json['name'] as String?) ?? '',
      verdict: (json['verdict'] as String?) ?? 'liked',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'verdict': verdict,
      };
}

class PlaceVisit {
  const PlaceVisit({
    required this.placeId,
    required this.memberId,
    required this.visitedAt,
    this.rating,
    this.reviewNote,
    required this.dishes,
    this.photoUrl,
  });

  final String placeId;
  final String memberId;
  final String visitedAt;
  final int? rating;
  final String? reviewNote;
  final List<VisitDish> dishes;
  final String? photoUrl;

  factory PlaceVisit.fromJson(Map<String, dynamic> json) {
    final rawDishes = json['dishes'];
    final dishes = rawDishes is List
        ? rawDishes
            .whereType<Map<String, dynamic>>()
            .map(VisitDish.fromJson)
            .toList()
        : const <VisitDish>[];

    return PlaceVisit(
      placeId: json['place_id'] as String,
      memberId: json['member_id'] as String,
      visitedAt: (json['visited_at'] as String?) ?? '',
      rating: (json['rating'] as num?)?.toInt(),
      reviewNote: json['review_note'] as String?,
      dishes: dishes,
      photoUrl: json['photo_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'place_id': placeId,
        'member_id': memberId,
        'visited_at': visitedAt,
        'rating': rating,
        'review_note': reviewNote,
        'dishes': dishes.map((d) => d.toJson()).toList(),
        'photo_url': photoUrl,
      };
}

class Outing {
  const Outing({
    required this.id,
    required this.workspaceId,
    required this.boardMode,
    required this.title,
    required this.status,
    this.anchorLabel,
    this.anchorLat,
    this.anchorLng,
    required this.maxVotesPerMember,
    this.winnerPlaceId,
    this.plannedDate,
    required this.createdAt,
  });

  final String id;
  final String workspaceId;
  final BoardMode boardMode;
  final String title;
  final String status;
  final String? anchorLabel;
  final double? anchorLat;
  final double? anchorLng;
  final int maxVotesPerMember;
  final String? winnerPlaceId;
  final String? plannedDate;
  final String createdAt;

  factory Outing.fromJson(Map<String, dynamic> json) {
    return Outing(
      id: json['id'] as String,
      workspaceId: json['workspace_id'] as String,
      boardMode: BoardMode.fromString(json['board_mode'] as String?),
      title: json['title'] as String,
      status: (json['status'] as String?) ?? 'open',
      anchorLabel: json['anchor_label'] as String?,
      anchorLat: (json['anchor_lat'] as num?)?.toDouble(),
      anchorLng: (json['anchor_lng'] as num?)?.toDouble(),
      maxVotesPerMember: (json['max_votes_per_member'] as num?)?.toInt() ?? 3,
      winnerPlaceId: json['winner_place_id'] as String?,
      plannedDate: json['planned_date'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'workspace_id': workspaceId,
        'board_mode': boardMode.value,
        'title': title,
        'status': status,
        'anchor_label': anchorLabel,
        'anchor_lat': anchorLat,
        'anchor_lng': anchorLng,
        'max_votes_per_member': maxVotesPerMember,
        'winner_place_id': winnerPlaceId,
        'planned_date': plannedDate,
        'created_at': createdAt,
      };
}

class Rsvp {
  const Rsvp({
    required this.outingId,
    required this.memberId,
    required this.status,
    this.maxBudgetTier,
    this.dietaryNote,
  });

  final String outingId;
  final String memberId;
  final String status;
  final int? maxBudgetTier;
  final String? dietaryNote;

  factory Rsvp.fromJson(Map<String, dynamic> json) {
    return Rsvp(
      outingId: json['outing_id'] as String,
      memberId: json['member_id'] as String,
      status: (json['status'] as String?) ?? 'maybe',
      maxBudgetTier: (json['max_budget_tier'] as num?)?.toInt(),
      dietaryNote: json['dietary_note'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'outing_id': outingId,
        'member_id': memberId,
        'status': status,
        'max_budget_tier': maxBudgetTier,
        'dietary_note': dietaryNote,
      };
}

class Vote {
  const Vote({
    required this.outingId,
    required this.placeId,
    required this.memberId,
    required this.voteType,
    required this.createdAt,
  });

  final String outingId;
  final String placeId;
  final String memberId;
  final String voteType;
  final String createdAt;

  factory Vote.fromJson(Map<String, dynamic> json) {
    return Vote(
      outingId: json['outing_id'] as String,
      placeId: json['place_id'] as String,
      memberId: json['member_id'] as String,
      voteType: (json['vote_type'] as String?) ?? 'up',
      createdAt: (json['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'outing_id': outingId,
        'place_id': placeId,
        'member_id': memberId,
        'vote_type': voteType,
        'created_at': createdAt,
      };
}

class WorkspacePayload {
  const WorkspacePayload({
    required this.workspace,
    required this.members,
    required this.places,
    required this.placeVisits,
    required this.outings,
    required this.rsvps,
    required this.votes,
  });

  final Workspace workspace;
  final List<Member> members;
  final List<Place> places;
  final List<PlaceVisit> placeVisits;
  final List<Outing> outings;
  final List<Rsvp> rsvps;
  final List<Vote> votes;

  factory WorkspacePayload.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(
      String key,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().map(fromJson).toList();
    }

    return WorkspacePayload(
      workspace: Workspace.fromJson(json['workspace'] as Map<String, dynamic>),
      members: parseList('members', Member.fromJson),
      places: parseList('places', Place.fromJson),
      placeVisits: parseList('place_visits', PlaceVisit.fromJson),
      outings: parseList('outings', Outing.fromJson),
      rsvps: parseList('rsvps', Rsvp.fromJson),
      votes: parseList('votes', Vote.fromJson),
    );
  }

  Map<String, dynamic> toJson() => {
        'workspace': workspace.toJson(),
        'members': members.map((m) => m.toJson()).toList(),
        'places': places.map((p) => p.toJson()).toList(),
        'place_visits': placeVisits.map((v) => v.toJson()).toList(),
        'outings': outings.map((o) => o.toJson()).toList(),
        'rsvps': rsvps.map((r) => r.toJson()).toList(),
        'votes': votes.map((v) => v.toJson()).toList(),
      };
}

class StoredMemberSession {
  const StoredMemberSession({
    required this.workspaceId,
    required this.memberId,
  });

  final String workspaceId;
  final String memberId;

  Map<String, dynamic> toJson() => {
        'workspaceId': workspaceId,
        'memberId': memberId,
      };

  factory StoredMemberSession.fromJson(Map<String, dynamic> json) {
    return StoredMemberSession(
      workspaceId: json['workspaceId'] as String,
      memberId: json['memberId'] as String,
    );
  }
}

class RecentBoard {
  const RecentBoard({
    required this.shareCode,
    required this.name,
    required this.memberName,
    required this.visitedAt,
  });

  final String shareCode;
  final String name;
  final String memberName;
  final String visitedAt;

  Map<String, dynamic> toJson() => {
        'shareCode': shareCode,
        'name': name,
        'memberName': memberName,
        'visitedAt': visitedAt,
      };

  factory RecentBoard.fromJson(Map<String, dynamic> json) {
    return RecentBoard(
      shareCode: json['shareCode'] as String,
      name: json['name'] as String,
      memberName: (json['memberName'] as String?) ?? '',
      visitedAt: (json['visitedAt'] as String?) ?? '',
    );
  }
}
