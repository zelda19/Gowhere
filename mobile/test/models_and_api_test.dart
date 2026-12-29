import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('extractShareCode', () {
    test('accepts raw valid share codes', () {
      expect(extractShareCode('abc12345'), 'abc12345');
      expect(extractShareCode('  a1b2c3d4e5f  '), 'a1b2c3d4e5f');
      expect(extractShareCode('board_code-99'), 'board_code-99');
    });

    test('extracts share code from full URLs', () {
      expect(
        extractShareCode('https://gowhere-six.vercel.app/w/abc12345678'),
        'abc12345678',
      );
      expect(
        extractShareCode('https://gowhere-six.vercel.app/w/abc12345678/?foo=bar'),
        'abc12345678',
      );
    });

    test('rejects invalid inputs', () {
      expect(extractShareCode(''), isNull);
      expect(extractShareCode('abc'), isNull);
      expect(extractShareCode('abc1234'), isNull);
      expect(extractShareCode('https://gowhere-six.vercel.app/w/abc1234'), isNull);
      expect(extractShareCode('https://gowhere-six.vercel.app/'), isNull);
      expect(extractShareCode('not a valid code!'), isNull);
    });
  });

  group('WorkspacePayload.fromJson', () {
    test('parses nullable fields, tags, and dishes cleanly', () {
      final json = {
        'workspace': {
          'id': 'ws-1',
          'name': 'Weekend Spots',
          'share_code': 'abc12345678',
          'created_at': '2026-12-28T00:00:00Z',
        },
        'members': [
          {
            'id': 'mem-1',
            'workspace_id': 'ws-1',
            'display_name': 'Ame',
            'avatar_color': '#3b6fd8',
            'created_at': '2026-12-28T00:00:00Z',
          },
        ],
        'places': [
          {
            'id': 'pl-1',
            'workspace_id': 'ws-1',
            'board_mode': 'eat',
            'name': 'Ramen Nagi',
            'address': null,
            'lat': 14.65,
            'lng': 121.03,
            'maps_url': null,
            'source_url': null,
            'image_url': null,
            'budget_tier': 2,
            'est_cost_php': 450,
            'tags': ['ramen', 'solo'],
            'notes': 'Rich broth',
            'added_by': 'mem-1',
            'created_at': '2026-12-28T00:00:00Z',
          },
        ],
        'place_visits': [
          {
            'place_id': 'pl-1',
            'member_id': 'mem-1',
            'visited_at': '2026-12-28',
            'rating': 5,
            'review_note': 'Great bowl',
            'dishes': [
              {'name': 'Butao', 'verdict': 'loved'},
            ],
            'photo_url': null,
          },
        ],
        'outings': [],
        'rsvps': [],
        'votes': [],
      };

      final payload = WorkspacePayload.fromJson(json);
      expect(payload.workspace.name, 'Weekend Spots');
      expect(payload.members.single.displayName, 'Ame');
      expect(payload.places.single.boardMode, BoardMode.eat);
      expect(payload.places.single.estCostPhp, 450);
      expect(payload.places.single.tags, ['ramen', 'solo']);
      expect(payload.placeVisits.single.rating, 5);
      expect(payload.placeVisits.single.dishes.single.name, 'Butao');
      expect(payload.placeVisits.single.dishes.single.verdict, 'loved');
    });
  });

  group('GoWhereApi', () {
    test('fetchWorkspace handles 200 response', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/workspaces/abc12345678');
        return http.Response(
          jsonEncode({
            'workspace': {
              'id': 'ws-1',
              'name': 'Test Board',
              'share_code': 'abc12345678',
              'created_at': '2026-12-28T00:00:00Z',
            },
            'members': [],
            'places': [],
            'place_visits': [],
            'outings': [],
            'rsvps': [],
            'votes': [],
          }),
          200,
        );
      });

      final api = GoWhereApi(client: mockClient, baseUrl: 'https://example.test');
      final payload = await api.fetchWorkspace('abc12345678');
      expect(payload.workspace.shareCode, 'abc12345678');
    });

    test('fetchWorkspace throws ApiException on 404', () async {
      final mockClient = MockClient((_) async {
        return http.Response(jsonEncode({'error': 'Board not found'}), 404);
      });

      final api = GoWhereApi(client: mockClient, baseUrl: 'https://example.test');
      await expectLater(
        () => api.fetchWorkspace('missing1234'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Board not found'),
        ),
      );
    });

    test('createWorkspace sends camelCase displayName key', () async {
      Map<String, dynamic>? sentBody;
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/workspaces');
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'workspace': {
              'id': 'ws-1',
              'name': 'Weekend Food',
              'share_code': 'abc12345678',
              'created_at': '2026-12-28T00:00:00Z',
            },
            'member': {
              'id': 'mem-1',
              'workspace_id': 'ws-1',
              'display_name': 'Ame',
              'avatar_color': '#3b6fd8',
              'created_at': '2026-12-28T00:00:00Z',
            },
          }),
          201,
        );
      });

      final api = GoWhereApi(client: mockClient, baseUrl: 'https://example.test');
      final result = await api.createWorkspace(
        name: 'Weekend Food',
        displayName: 'Ame',
      );
      expect(sentBody, {'name': 'Weekend Food', 'displayName': 'Ame'});
      expect(sentBody!.containsKey('display_name'), isFalse);
      expect(result.workspace.shareCode, 'abc12345678');
      expect(result.member.displayName, 'Ame');
    });

    test('joinWorkspace sends camelCase displayName key', () async {
      Map<String, dynamic>? sentBody;
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/workspaces/abc12345678/members');
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'member': {
              'id': 'mem-2',
              'workspace_id': 'ws-1',
              'display_name': 'Kai',
              'avatar_color': '#1c2029',
              'created_at': '2026-12-28T00:00:00Z',
            },
          }),
          201,
        );
      });

      final api = GoWhereApi(client: mockClient, baseUrl: 'https://example.test');
      final joined = await api.joinWorkspace(
        shareCode: 'abc12345678',
        displayName: 'Kai',
      );
      expect(sentBody, {'displayName': 'Kai'});
      expect(sentBody!.containsKey('display_name'), isFalse);
      expect(joined.member.displayName, 'Kai');
    });

    test('joinWorkspace throws ApiException on 409 duplicate member', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Name already exists'}),
          409,
        );
      });

      final api = GoWhereApi(client: mockClient, baseUrl: 'https://example.test');
      await expectLater(
        () => api.joinWorkspace(shareCode: 'abc12345678', displayName: 'Ame'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.message, 'message', 'Name already exists'),
        ),
      );
    });
  });
}
