import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/main.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:gowhere_mobile/widgets/crow_mascot.dart';
import 'package:material_ui/material_ui.dart' show Size, TextField;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('GoWhereApp switches between create and join board tabs', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final mockApi = GoWhereApi(
      client: MockClient((_) async => http.Response('{}', 200)),
      baseUrl: 'https://example.test',
    );

    await tester.pumpWidget(GoWhereApp(api: mockApi, localStore: LocalStore()));
    await tester.pumpAndSettle();

    expect(find.text('CroWhere'), findsOneWidget);
    expect(find.text("Can't decide where to go?"), findsOneWidget);
    expect(find.text('Create Board'), findsWidgets);
    expect(find.text('Create & Open Board'), findsOneWidget);
    expect(find.text('Open Board'), findsNothing);
    await tester.tap(find.text('Join Code'));
    await tester.pumpAndSettle();
    expect(find.text('Create & Open Board'), findsNothing);
    expect(find.text('Open Board'), findsOneWidget);
  });

  testWidgets('A narrow recent board supports dish search and visit editing', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});

    const created = '2026-12-28T00:00:00Z';
    const code = 'cafe1234';
    const member = Member(
      id: 'm1',
      workspaceId: 'w1',
      displayName: 'Mia',
      createdAt: created,
    );
    const payload = WorkspacePayload(
      workspace: Workspace(
        id: 'w1',
        name: 'Friday food board',
        shareCode: code,
        createdAt: created,
      ),
      members: [member],
      places: [
        Place(
          id: 'p1',
          workspaceId: 'w1',
          boardMode: BoardMode.eat,
          name: 'Corner Cafe',
          budgetTier: 1,
          estCostPhp: 350,
          tags: ['cafe'],
          address: 'Poblacion, Makati',
          createdAt: created,
        ),
        Place(
          id: 'p2',
          workspaceId: 'w1',
          boardMode: BoardMode.eat,
          name: 'Noodle Shop',
          budgetTier: 2,
          tags: ['noodles'],
          createdAt: created,
        ),
      ],
      placeVisits: [
        PlaceVisit(
          placeId: 'p1',
          memberId: 'm1',
          visitedAt: created,
          rating: 5,
          dishes: [VisitDish(name: 'Garlic toast', verdict: 'loved')],
        ),
      ],
      outings: [],
      rsvps: [],
      votes: [],
    );

    final store = LocalStore();
    await store.writeSession(
      code,
      const StoredMemberSession(workspaceId: 'w1', memberId: 'm1'),
    );
    await store.upsertRecentBoard(
      const RecentBoard(
        shareCode: code,
        name: 'Friday food board',
        memberName: 'Mia',
        visitedAt: created,
      ),
    );
    final api = GoWhereApi(
      client: MockClient(
        (_) async => http.Response(jsonEncode(payload.toJson()), 200),
      ),
      baseUrl: 'https://example.test',
    );

    await tester.pumpWidget(GoWhereApp(api: api, localStore: store));
    await tester.pumpAndSettle();
    expect(find.text('Pick up where you left off.'), findsOneWidget);
    await tester.tap(find.text('Friday food board'));
    await tester.pumpAndSettle();

    expect(find.text('Noodle Shop'), findsOneWidget);
    expect(find.text('Poblacion · Budget · ★ 5.0'), findsOneWidget);
    Finder byMood(CrowMood mood) => find.byWidgetPredicate(
      (widget) => widget is CrowMascot && widget.mood == mood,
    );
    expect(byMood(CrowMood.peeking), findsNothing);
    await tester.tap(byMood(CrowMood.perched));
    await tester.pumpAndSettle();
    expect(byMood(CrowMood.happy), findsOneWidget);
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    expect(byMood(CrowMood.perched), findsNothing);
    expect(tester.getSize(byMood(CrowMood.looking)).width, 160);
    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(tester.getSize(byMood(CrowMood.sleepy)).width, 140);
    await tester.tap(find.text('Board'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'garlic toast');
    await tester.pumpAndSettle();
    expect(find.text('Noodle Shop'), findsNothing);
    expect(find.text('Corner Cafe'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Corner Cafe'));
    await tester.pumpAndSettle();
    expect(find.text('Garlic toast · Loved'), findsOneWidget);
    expect(find.text('Save visit'), findsNothing);
    await tester.tap(find.text('Log Visit'));
    await tester.pumpAndSettle();
    expect(find.text('Save visit'), findsOneWidget);
    await tester.tap(find.byTooltip('Close spot details'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(find.text('Bill Out'), findsOneWidget);
    expect(find.text('PHP 350'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
