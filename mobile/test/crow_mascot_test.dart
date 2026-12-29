import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/screens/home_screen.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:gowhere_mobile/widgets/crow_mascot.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('CrowMascot renders all 4 moods and CrowMarkIcon cleanly', (
    tester,
  ) async {
    for (final mood in CrowMood.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: CrowMascot(size: 136, mood: mood)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(CrowMascot), findsOneWidget);
      expect(find.bySemanticsLabel('Pet the crow'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: CrowMarkIcon(size: 36))),
      ),
    );
    await tester.pump();
    expect(find.byType(CrowMarkIcon), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CrowMascot handles tap-to-pet animation cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: CrowMascot(size: 136))),
      ),
    );
    await tester.tap(find.byType(CrowMascot));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });

  testWidgets('CrowMascot stops tickers when disableAnimations is true', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: CrowMascot(size: 136, mood: CrowMood.sleepy)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CrowMascot));
    await tester.pump();
    expect(tester.takeException(), isNull);
    // Let the static pet pose timer expire cleanly so no pending timer remains.
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeScreen trash button removes recent board and local data', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    SharedPreferences.setMockInitialValues({});

    const created = '2026-12-29T00:00:00Z';
    const code = 'food9999';
    final store = LocalStore();
    await store.writeSession(
      code,
      const StoredMemberSession(workspaceId: 'w1', memberId: 'm1'),
    );
    await store.writeCachedWorkspace(
      code,
      const WorkspacePayload(
        workspace: Workspace(
          id: 'w1',
          name: 'Sunday Brunch',
          shareCode: code,
          createdAt: created,
        ),
        members: [],
        places: [],
        placeVisits: [],
        outings: [],
        rsvps: [],
        votes: [],
      ),
    );
    await store.upsertRecentBoard(
      const RecentBoard(
        shareCode: code,
        name: 'Sunday Brunch',
        memberName: 'Ame',
        visitedAt: created,
      ),
    );

    final api = GoWhereApi(
      client: MockClient((_) async => http.Response('{}', 200)),
      baseUrl: 'https://example.test',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(api: api, localStore: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sunday Brunch'), findsOneWidget);
    expect(find.byTooltip('Remove board'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove board'));
    await tester.pumpAndSettle();

    expect(find.text('Sunday Brunch'), findsNothing);
    expect(
      find.text('Removed Sunday Brunch from this device.'),
      findsOneWidget,
    );
    expect(await store.readRecentBoards(), isEmpty);
    expect(await store.readSession(code), isNull);
    expect(await store.readCachedWorkspace(code), isNull);
  });
}
