import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WorkspacePayload buildSamplePayload() {
    return const WorkspacePayload(
      workspace: Workspace(
        id: 'ws-1',
        name: 'Weekend Eats',
        shareCode: 'TESTCODE1',
        createdAt: '2026-12-28T00:00:00Z',
      ),
      members: [
        Member(
          id: 'm-1',
          workspaceId: 'ws-1',
          displayName: 'Ame',
          avatarColor: '#3B5BDB',
          createdAt: '2026-12-28T00:00:00Z',
        ),
      ],
      places: [
        Place(
          id: 'p-1',
          workspaceId: 'ws-1',
          boardMode: BoardMode.eat,
          name: 'Ramen Nagi',
          address: 'Makati',
          lat: 14.5547,
          lng: 121.0244,
          mapsUrl: 'https://maps.google.com/?q=14.5547,121.0244',
          sourceUrl: 'https://example.com',
          imageUrl: 'https://example.com/ramen.jpg',
          budgetTier: 2,
          estCostPhp: 500,
          tags: ['ramen', 'dinner'],
          notes: 'Try the Red King',
          addedBy: 'm-1',
          createdAt: '2026-12-28T00:00:00Z',
        ),
      ],
      placeVisits: [
        PlaceVisit(
          placeId: 'p-1',
          memberId: 'm-1',
          visitedAt: '2026-12-28',
          rating: 5,
          reviewNote: 'So good',
          dishes: [VisitDish(name: 'Red King', verdict: 'loved')],
          photoUrl: 'https://example.com/visit.jpg',
        ),
      ],
      outings: [
        Outing(
          id: 'o-1',
          workspaceId: 'ws-1',
          boardMode: BoardMode.eat,
          title: 'Friday Dinner',
          status: 'open',
          anchorLabel: 'Makati',
          anchorLat: 14.5547,
          anchorLng: 121.0244,
          maxVotesPerMember: 3,
          winnerPlaceId: null,
          plannedDate: '2026-12-30',
          createdAt: '2026-12-28T00:00:00Z',
        ),
      ],
      rsvps: [
        Rsvp(
          outingId: 'o-1',
          memberId: 'm-1',
          status: 'going',
          maxBudgetTier: 2,
          dietaryNote: 'No peanuts',
        ),
      ],
      votes: [
        Vote(
          outingId: 'o-1',
          placeId: 'p-1',
          memberId: 'm-1',
          voteType: 'up',
          createdAt: '2026-12-28T00:00:00Z',
        ),
      ],
    );
  }

  test('WorkspacePayload toJson/fromJson round-trips all fields', () {
    final original = buildSamplePayload();
    final json = original.toJson();
    final restored = WorkspacePayload.fromJson(json);

    expect(restored.workspace.id, original.workspace.id);
    expect(restored.workspace.name, original.workspace.name);
    expect(restored.workspace.shareCode, original.workspace.shareCode);
    expect(restored.members.single.displayName, 'Ame');
    expect(restored.members.single.avatarColor, '#3B5BDB');
    expect(restored.places.single.boardMode, BoardMode.eat);
    expect(restored.places.single.estCostPhp, 500);
    expect(restored.places.single.tags, ['ramen', 'dinner']);
    expect(restored.placeVisits.single.rating, 5);
    expect(restored.placeVisits.single.dishes.single.name, 'Red King');
    expect(restored.placeVisits.single.dishes.single.verdict, 'loved');
    expect(restored.outings.single.title, 'Friday Dinner');
    expect(restored.outings.single.maxVotesPerMember, 3);
    expect(restored.rsvps.single.status, 'going');
    expect(restored.rsvps.single.dietaryNote, 'No peanuts');
    expect(restored.votes.single.voteType, 'up');
  });

  test('LocalStore caches and reads back WorkspacePayload', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LocalStore();
    final payload = buildSamplePayload();

    expect(await store.readCachedWorkspace('TESTCODE1'), isNull);

    await store.writeCachedWorkspace('TESTCODE1', payload);
    final cached = await store.readCachedWorkspace('TESTCODE1');

    expect(cached, isNotNull);
    expect(cached!.workspace.name, 'Weekend Eats');
    expect(cached.places.single.name, 'Ramen Nagi');
    expect(cached.votes.single.placeId, 'p-1');
  });

  test('LocalStore ignores corrupt cached JSON safely', () async {
    SharedPreferences.setMockInitialValues({
      'gowhere:cache:CORRUPT1': '{not valid json',
    });
    final store = LocalStore();

    expect(await store.readCachedWorkspace('CORRUPT1'), isNull);
  });
}
