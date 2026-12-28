import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/utils/outing_logic.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Place _place(String id, String name, {BoardMode mode = BoardMode.eat}) => Place(
      id: id,
      workspaceId: 'ws-1',
      boardMode: mode,
      name: name,
      budgetTier: 2,
      tags: const [],
      createdAt: '2026-12-28T00:00:00Z',
    );

Outing _outing(
  String id,
  String title, {
  BoardMode mode = BoardMode.eat,
  String status = 'open',
  int maxVotes = 3,
  String createdAt = '2026-12-28T01:00:00Z',
}) =>
    Outing(
      id: id,
      workspaceId: 'ws-1',
      boardMode: mode,
      title: title,
      status: status,
      maxVotesPerMember: maxVotes,
      createdAt: createdAt,
    );

void main() {
  group('outing_logic', () {
    test('activeOutingForMode prefers newest open over locked', () {
      final outings = [
        _outing(
          'o-locked',
          'Locked',
          status: 'locked',
          createdAt: '2026-12-28T03:00:00Z',
        ),
        _outing(
          'o-old-open',
          'Old Open',
          status: 'open',
          createdAt: '2026-12-28T01:00:00Z',
        ),
        _outing(
          'o-new-open',
          'New Open',
          status: 'open',
          createdAt: '2026-12-28T02:00:00Z',
        ),
        _outing(
          'o-trip',
          'Trip Poll',
          mode: BoardMode.trip,
          status: 'done',
          createdAt: '2026-12-28T04:00:00Z',
        ),
      ];

      expect(activeOutingForMode(outings, BoardMode.eat)?.id, 'o-new-open');
      expect(activeOutingForMode(outings, BoardMode.trip), isNull);

      final lockedOnly = [outings.first];
      expect(activeOutingForMode(lockedOnly, BoardMode.eat)?.id, 'o-locked');
    });

    test('tallyOutingPlaces sorts by upvotes desc, vetoes asc, name asc', () {
      final outing = _outing('o1', 'Dinner');
      final pAlpha = _place('p1', 'Alpha');
      final pBeta = _place('p2', 'Beta');
      final pGamma = _place('p3', 'Gamma');
      final pTrip = _place('p4', 'Tagaytay', mode: BoardMode.trip);

      final votes = [
        const Vote(
          outingId: 'o1',
          placeId: 'p2',
          memberId: 'm1',
          voteType: 'up',
          createdAt: '',
        ),
        const Vote(
          outingId: 'o1',
          placeId: 'p1',
          memberId: 'm2',
          voteType: 'up',
          createdAt: '',
        ),
        const Vote(
          outingId: 'o1',
          placeId: 'p1',
          memberId: 'm3',
          voteType: 'veto',
          createdAt: '',
        ),
        const Vote(
          outingId: 'o1',
          placeId: 'p3',
          memberId: 'm1',
          voteType: 'up',
          createdAt: '',
        ),
        const Vote(
          outingId: 'o1',
          placeId: 'p3',
          memberId: 'm2',
          voteType: 'up',
          createdAt: '',
        ),
      ];

      final tallies = tallyOutingPlaces(
        outing: outing,
        places: [pAlpha, pBeta, pGamma, pTrip],
        votes: votes,
        activeMemberId: 'm1',
      );

      expect(tallies.map((t) => t.place.id).toList(), ['p3', 'p2', 'p1']);
      expect(tallies.first.upvotes, 2);
      expect(tallies.first.netScore, 2);
      expect(tallies.first.myVote, 'up');
      expect(tallies.last.vetoes, 1);
      expect(tallies.last.netScore, 0);
    });

    test('tiedTopPlaces returns tied leaders or empty when max is 0', () {
      final p1 = _place('p1', 'A');
      final p2 = _place('p2', 'B');
      final p3 = _place('p3', 'C');

      expect(
        tiedTopPlaces([
          PlaceVoteTally(place: p1, upvotes: 0, vetoes: 0, myVote: null),
        ]),
        isEmpty,
      );

      final tied = tiedTopPlaces([
        PlaceVoteTally(place: p1, upvotes: 2, vetoes: 0, myVote: null),
        PlaceVoteTally(place: p2, upvotes: 2, vetoes: 1, myVote: null),
        PlaceVoteTally(place: p3, upvotes: 1, vetoes: 0, myVote: null),
      ]);
      expect(tied.map((p) => p.id).toList(), ['p1', 'p2']);
    });

    test('effectiveGroupBudgetCap prefers going over maybe', () {
      const rsvps = [
        Rsvp(outingId: 'o1', memberId: 'm1', status: 'maybe', maxBudgetTier: 1),
        Rsvp(outingId: 'o1', memberId: 'm2', status: 'going', maxBudgetTier: 3),
        Rsvp(outingId: 'o1', memberId: 'm3', status: 'going', maxBudgetTier: 2),
      ];
      expect(effectiveGroupBudgetCap(rsvps), 2);

      const maybeOnly = [
        Rsvp(outingId: 'o1', memberId: 'm1', status: 'maybe', maxBudgetTier: 2),
        Rsvp(outingId: 'o1', memberId: 'm2', status: 'out', maxBudgetTier: 1),
      ];
      expect(effectiveGroupBudgetCap(maybeOnly), 2);
      expect(effectiveGroupBudgetCap(const []), isNull);
    });

    test('remainingVotesForMember counts only own upvotes', () {
      final outing = _outing('o1', 'Dinner', maxVotes: 2);
      const votes = [
        Vote(
          outingId: 'o1',
          placeId: 'p1',
          memberId: 'm1',
          voteType: 'up',
          createdAt: '',
        ),
        Vote(
          outingId: 'o1',
          placeId: 'p2',
          memberId: 'm1',
          voteType: 'veto',
          createdAt: '',
        ),
        Vote(
          outingId: 'o1',
          placeId: 'p3',
          memberId: 'm2',
          voteType: 'up',
          createdAt: '',
        ),
      ];

      expect(
        remainingVotesForMember(outing: outing, votes: votes, memberId: 'm1'),
        1,
      );
    });
  });

  group('GoWhereApi F3 endpoints', () {
    test('createOuting sends POST with expected body', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'outing': {
              'id': 'o1',
              'workspace_id': 'ws-1',
              'board_mode': 'eat',
              'title': 'Friday Dinner',
              'status': 'open',
              'max_votes_per_member': 3,
              'created_at': '2026-12-28T00:00:00Z',
            },
          }),
          201,
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final outing = await api.createOuting(
        shareCode: 'abc12345',
        memberId: 'm1',
        title: 'Friday Dinner',
        boardMode: BoardMode.eat,
        maxVotesPerMember: 3,
        plannedDate: '2026-12-30',
        anchorLabel: 'Makati',
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/workspaces/abc12345/outings');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['member_id'], 'm1');
      expect(body['board_mode'], 'eat');
      expect(body['max_votes_per_member'], 3);
      expect(body['planned_date'], '2026-12-30');
      expect(body['anchor_label'], 'Makati');
      expect(outing.id, 'o1');
    });

    test('updateOuting sends PATCH with winner_place_id', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'outing': {
              'id': 'o1',
              'workspace_id': 'ws-1',
              'board_mode': 'eat',
              'title': 'Friday Dinner',
              'status': 'locked',
              'winner_place_id': 'p1',
              'max_votes_per_member': 3,
              'created_at': '2026-12-28T00:00:00Z',
            },
          }),
          200,
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final outing = await api.updateOuting(
        shareCode: 'abc12345',
        outingId: 'o1',
        memberId: 'm1',
        status: 'locked',
        winnerPlaceId: 'p1',
        includeWinnerPlaceId: true,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.path, '/api/workspaces/abc12345/outings/o1');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['member_id'], 'm1');
      expect(body['status'], 'locked');
      expect(body['winner_place_id'], 'p1');
      expect(outing.status, 'locked');
    });

    test('upsertRsvp sends HTTP PUT to /rsvp', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'rsvp': {
              'outing_id': 'o1',
              'member_id': 'm1',
              'status': 'going',
              'max_budget_tier': 2,
              'dietary_note': 'No peanuts',
            },
          }),
          200,
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final rsvp = await api.upsertRsvp(
        shareCode: 'abc12345',
        outingId: 'o1',
        memberId: 'm1',
        status: 'going',
        maxBudgetTier: 2,
        dietaryNote: 'No peanuts',
      );

      expect(captured.method, 'PUT');
      expect(captured.url.path, '/api/workspaces/abc12345/outings/o1/rsvp');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['status'], 'going');
      expect(body['max_budget_tier'], 2);
      expect(body['dietary_note'], 'No peanuts');
      expect(rsvp.dietaryNote, 'No peanuts');
    });

    test('setVote sends up, veto, and null payloads', () async {
      final seenPayloads = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        seenPayloads.add(body);
        expect(request.method, 'POST');
        expect(request.url.path, '/api/workspaces/abc12345/outings/o1/votes');

        if (body['vote_type'] == null) {
          return http.Response(jsonEncode({'vote': null}), 200);
        }
        return http.Response(
          jsonEncode({
            'vote': {
              'outing_id': 'o1',
              'place_id': body['place_id'],
              'member_id': body['member_id'],
              'vote_type': body['vote_type'],
              'created_at': '2026-12-28T00:00:00Z',
            },
          }),
          200,
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final up = await api.setVote(
        shareCode: 'abc12345',
        outingId: 'o1',
        memberId: 'm1',
        placeId: 'p1',
        voteType: 'up',
      );
      final veto = await api.setVote(
        shareCode: 'abc12345',
        outingId: 'o1',
        memberId: 'm1',
        placeId: 'p1',
        voteType: 'veto',
      );
      final cleared = await api.setVote(
        shareCode: 'abc12345',
        outingId: 'o1',
        memberId: 'm1',
        placeId: 'p1',
        voteType: null,
      );

      expect(up?.voteType, 'up');
      expect(veto?.voteType, 'veto');
      expect(cleared, isNull);
      expect(seenPayloads.map((p) => p['vote_type']).toList(), [
        'up',
        'veto',
        null,
      ]);
    });
  });
}
