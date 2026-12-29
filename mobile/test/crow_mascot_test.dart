import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/screens/home_screen.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:gowhere_mobile/widgets/crow_mascot.dart';
import 'package:gowhere_mobile/widgets/spinner_sheet.dart';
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

  for (final reduced in [false, true]) {
    testWidgets('Home crow reverses in place with reduced motion = $reduced', (
      tester,
    ) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      SharedPreferences.setMockInitialValues({});
      final api = GoWhereApi(
        client: MockClient((_) async => http.Response('{}', 200)),
        baseUrl: 'https://example.test',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(api: api, localStore: LocalStore()),
        ),
      );
      await tester.pump();
      final crow = find.byType(CrowMascot);
      String pose() => tester.getSemantics(crow).value;
      final bounds = tester.getRect(crow);
      expect(pose(), 'sitting');
      await tester.tap(crow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(pose(), 'standing');
      expect(tester.getRect(crow), bounds);
      await tester.tap(crow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 950));
      expect(pose(), 'sitting');
      expect(tester.getRect(crow), bounds);
      if (reduced) await tester.pumpAndSettle();
    });
  }

  testWidgets('Idle and pose animation reuse the painter and stop offstage', (
    tester,
  ) async {
    Widget scene(bool enabled) => MaterialApp(
      home: TickerMode(
        enabled: enabled,
        child: const Center(child: CrowMascot(togglePoseOnTap: true)),
      ),
    );
    await tester.pumpWidget(scene(true));
    final crow = find.byType(CrowMascot);
    final paint = find.descendant(of: crow, matching: find.byType(CustomPaint));
    CustomPainter painter() => tester.widget<CustomPaint>(paint).painter!;
    Future<void> checkFrames() async {
      final initial = painter();
      var requests = 0;
      void request() => requests++;
      initial.addListener(request);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(painter(), same(initial));
      }
      initial.removeListener(request);
      expect(requests, greaterThan(0));
    }

    await checkFrames();
    await tester.tap(crow);
    await tester.pump();
    await checkFrames();
    await tester.pumpWidget(scene(false));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('Picker crow stands for the winner on a small screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSpinnerSheet(
                context: context,
                candidates: [
                  for (final name in ['House of Noodles', 'Cafe Manila'])
                    Place(
                      id: name,
                      name: name,
                      boardMode: BoardMode.eat,
                      workspaceId: 'w',
                      budgetTier: 2,
                      estCostPhp: 350,
                      tags: const ['Coffee', 'Brunch'],
                      createdAt: '',
                    ),
                ],
              ),
              child: const Text('Pick'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    CrowMascot crow() => tester.widget<CrowMascot>(find.byType(CrowMascot));
    expect(crow().pose, CrowPose.sitting);
    expect(crow().mood, CrowMood.thinking);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(crow().pose, CrowPose.standing);
    expect(crow().mood, CrowMood.happy);
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(CrowMascot), findsNothing);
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
