import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/theme/gowhere_theme.dart';
import 'package:gowhere_mobile/utils/diary_stats.dart';
import 'package:gowhere_mobile/utils/place_filters.dart';
import 'package:gowhere_mobile/utils/share_intent.dart';
import 'package:gowhere_mobile/widgets/share_card_sheet.dart';
import 'package:gowhere_mobile/widgets/swipe_vote_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('filterPlaces with groupFitOnly excludes group-visited and over-cap spots', () {
    const places = [
      Place(
        id: 'p1',
        workspaceId: 'ws1',
        boardMode: BoardMode.eat,
        name: 'Already Visited Cheap',
        budgetTier: 1,
        tags: ['ramen'],
        createdAt: '2026-12-28T00:00:00Z',
      ),
      Place(
        id: 'p2',
        workspaceId: 'ws1',
        boardMode: BoardMode.eat,
        name: 'New Pricey Spot',
        budgetTier: 3,
        tags: ['steak'],
        createdAt: '2026-12-28T00:00:00Z',
      ),
      Place(
        id: 'p3',
        workspaceId: 'ws1',
        boardMode: BoardMode.eat,
        name: 'New Mid Spot',
        budgetTier: 2,
        tags: ['cafe'],
        createdAt: '2026-12-28T00:00:00Z',
      ),
    ];

    const filters = PlaceFilterState(groupFitOnly: true);
    expect(filters.hasActiveFilters, isTrue);
    expect(filters.cleared().groupFitOnly, isFalse);

    final result = filterPlaces(
      places: places,
      mode: BoardMode.eat,
      filters: filters,
      visitedPlaceIds: const {},
      groupVisitedPlaceIds: const {'p1'},
      groupBudgetCap: 2,
    );

    expect(result.map((p) => p.id).toList(), ['p3']);
  });

  test('parseSharedText handles board links, Maps URLs, TikTok/IG URLs, and plain text', () {
    final boardDraft = parseSharedText('https://gowhere-six.vercel.app/w/ABC12345xyz');
    expect(boardDraft.shareCode, 'ABC12345xyz');
    expect(boardDraft.mapsUrl, isNull);
    expect(boardDraft.sourceUrl, isNull);

    final mapsWithName = parseSharedText(
      'Ramen Nagi - https://www.google.com/maps/place/Ramen+Nagi/@14.55,121.02,15z',
    );
    expect(mapsWithName.shareCode, isNull);
    expect(mapsWithName.suggestedName, 'Ramen Nagi');
    expect(
      mapsWithName.mapsUrl,
      'https://www.google.com/maps/place/Ramen+Nagi/@14.55,121.02,15z',
    );
    expect(mapsWithName.sourceUrl, isNull);

    final shortMaps = parseSharedText('https://maps.app.goo.gl/xyz123');
    expect(shortMaps.mapsUrl, 'https://maps.app.goo.gl/xyz123');
    expect(shortMaps.sourceUrl, isNull);

    final social = parseSharedText('Hidden Cafe https://www.tiktok.com/@food/video/123');
    expect(social.suggestedName, 'Hidden Cafe');
    expect(social.mapsUrl, isNull);
    expect(social.sourceUrl, 'https://www.tiktok.com/@food/video/123');

    final plain = parseSharedText('Mendokoro Ramenba');
    expect(plain.suggestedName, 'Mendokoro Ramenba');
    expect(plain.mapsUrl, isNull);
    expect(plain.sourceUrl, isNull);
  });

  testWidgets('SwipeVoteSheet renders spot and Skip/Veto/Upvote controls', (tester) async {
    const member = Member(
      id: 'm1',
      workspaceId: 'ws1',
      displayName: 'Ame',
      createdAt: '2026-12-28T00:00:00Z',
    );
    const outing = Outing(
      id: 'o1',
      workspaceId: 'ws1',
      boardMode: BoardMode.eat,
      title: 'Friday Dinner',
      status: 'open',
      maxVotesPerMember: 3,
      createdAt: '2026-12-28T00:00:00Z',
    );
    const place = Place(
      id: 'p1',
      workspaceId: 'ws1',
      boardMode: BoardMode.eat,
      name: 'Khao Ramen',
      budgetTier: 2,
      estCostPhp: 450,
      tags: ['ramen'],
      createdAt: '2026-12-28T00:00:00Z',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGoWhereTheme(),
        home: Scaffold(
          body: SwipeVoteSheet(
            shareCode: 'TESTCODE1',
            outing: outing,
            activeMember: member,
            places: const [place],
            votes: const [],
            api: GoWhereApi(baseUrl: 'https://example.test'),
            onVoteChanged: (_, _, _, _) {},
          ),
        ),
      ),
    );

    expect(find.text('Swipe vote'), findsOneWidget);
    expect(find.text('3 left'), findsOneWidget);
    expect(find.text('Khao Ramen'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Veto'), findsOneWidget);
    expect(find.text('Upvote'), findsOneWidget);
  });

  testWidgets('ShareCardSheet renders Winner and Bill Out cards', (tester) async {
    const place = Place(
      id: 'p1',
      workspaceId: 'ws1',
      boardMode: BoardMode.eat,
      name: 'Yardstick Coffee',
      budgetTier: 2,
      tags: ['coffee'],
      createdAt: '2026-12-28T00:00:00Z',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGoWhereTheme(),
        home: const Scaffold(
          body: ShareCardSheet.winner(place: place),
        ),
      ),
    );

    expect(find.text('CROWHERE'), findsOneWidget);
    expect(find.text("WE'RE GOING TO"), findsOneWidget);
    expect(find.text('Yardstick Coffee'), findsOneWidget);
    expect(find.text('gowhere-six.vercel.app'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGoWhereTheme(),
        home: const Scaffold(
          body: ShareCardSheet.billOut(
            mode: BoardMode.eat,
            visitedCount: 4,
            avgText: '4.5 ★',
            wantToTryCount: 6,
            topSpots: [
              DiaryEntry(
                place: place,
                visit: PlaceVisit(
                  placeId: 'p1',
                  memberId: 'm1',
                  visitedAt: '2026-12-28',
                  rating: 5,
                  dishes: [],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('BILL OUT · EAT DIARY'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('4.5 ★'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Yardstick Coffee'), findsOneWidget);
  });
}
