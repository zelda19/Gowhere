import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/main.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('GoWhereApp renders create and join board cards', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final mockApi = GoWhereApi(
      client: MockClient((_) async => http.Response('{}', 200)),
      baseUrl: 'https://example.test',
    );

    await tester.pumpWidget(
      GoWhereApp(api: mockApi, localStore: LocalStore()),
    );
    await tester.pumpAndSettle();

    expect(find.text('GoWhere'), findsOneWidget);
    expect(find.text("Can't decide where to go?"), findsOneWidget);
    expect(find.text('Create Board'), findsWidgets);
    expect(find.text('Join a Board'), findsOneWidget);
    expect(find.text('Open Board'), findsOneWidget);
  });
}
