import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/theme/gowhere_theme.dart';
import 'package:gowhere_mobile/widgets/floating_nav_dock.dart';
import 'package:gowhere_mobile/widgets/place_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('FloatingNavDock renders Board, Map, Diary and fires callbacks', (
    tester,
  ) async {
    int selected = 0;
    int addCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGoWhereTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(
              builder: (context, setState) => FloatingNavDock(
                selectedIndex: selected,
                onSelect: (index) => setState(() => selected = index),
                onAddPressed: () => addCount += 1,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Board'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Diary'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);

    await tester.tap(find.text('Diary'));
    await tester.pumpAndSettle();
    expect(selected, 2);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(addCount, 1);
  });

  testWidgets('PlaceCard renders monogram fallback when imageUrl is null', (
    tester,
  ) async {
    const place = Place(
      id: 'p-1',
      workspaceId: 'ws-1',
      boardMode: BoardMode.eat,
      name: 'Khao Ramen',
      budgetTier: 2,
      estCostPhp: 450,
      tags: ['ramen'],
      createdAt: '2026-12-28T00:00:00Z',
    );
    const member = Member(
      id: 'm-1',
      workspaceId: 'ws-1',
      displayName: 'Ame',
      avatarColor: '#3B6FD8',
      createdAt: '2026-12-28T00:00:00Z',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildGoWhereTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: 360,
              child: PlaceCard(
                place: place,
                myVisit: null,
                visitedByMembers: const [member],
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('K'), findsOneWidget);
    expect(find.text('Khao Ramen'), findsOneWidget);
    expect(find.text('Mid'), findsOneWidget);
    expect(find.text('~450 PHP/person · ramen'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
  });
}
