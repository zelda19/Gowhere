import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/utils/haversine.dart';
import 'package:gowhere_mobile/utils/maps_parser.dart';
import 'package:gowhere_mobile/utils/place_filters.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('maps_parser', () {
    test('detects short Google Maps URLs', () {
      expect(isShortMapsUrl('https://maps.app.goo.gl/abc123'), isTrue);
      expect(isShortMapsUrl('https://goo.gl/maps/xyz789'), isTrue);
      expect(isShortMapsUrl('https://www.google.com/maps/@14.6,121.0,15z'), isFalse);
      expect(isShortMapsUrl('https://example.com/maps/foo'), isFalse);
    });

    test('parses !3d!4d taking the last match', () {
      const url =
          'https://www.google.com/maps/dir/Start/End/data=!4m2!3d14.5500!4d121.0200!3d14.6510!4d121.0493!16s';
      final coords = parseGoogleMapsCoords(url);
      expect(coords, isNotNull);
      expect(coords!.lat, closeTo(14.6510, 0.0001));
      expect(coords.lng, closeTo(121.0493, 0.0001));
    });

    test('parses q=lat,lng and /@lat,lng URLs', () {
      final qCoords = parseGoogleMapsCoords(
        'https://maps.google.com/?q=14.5995,%20120.9842',
      );
      expect(qCoords, isNotNull);
      expect(qCoords!.lat, closeTo(14.5995, 0.0001));
      expect(qCoords.lng, closeTo(120.9842, 0.0001));

      final atCoords = parseGoogleMapsCoords(
        'https://www.google.com/maps/@14.5547,121.0244,17z',
      );
      expect(atCoords, isNotNull);
      expect(atCoords!.lat, closeTo(14.5547, 0.0001));
      expect(atCoords.lng, closeTo(121.0244, 0.0001));
    });

    test('rejects non-Google URLs', () {
      expect(parseGoogleMapsCoords('https://evil.test/maps/@14.5,121.0,15z'), isNull);
      expect(parseGoogleMapsCoords('not a url'), isNull);
    });
  });

  group('haversineKm', () {
    test('returns 0 for identical coordinates', () {
      expect(haversineKm(14.5995, 120.9842, 14.5995, 120.9842), 0);
    });

    test('computes reasonable Manila to Makati distance', () {
      final km = haversineKm(14.5995, 120.9842, 14.5547, 121.0244);
      expect(km, greaterThan(5.0));
      expect(km, lessThan(8.0));
    });
  });

  group('filterPlaces', () {
    final samplePlaces = <Place>[
      const Place(
        id: 'p1',
        workspaceId: 'w1',
        boardMode: BoardMode.eat,
        name: 'Mendokoro Ramenba',
        budgetTier: 2,
        tags: ['ramen', 'solo'],
        lat: 14.5600,
        lng: 121.0200,
        createdAt: '',
      ),
      const Place(
        id: 'p2',
        workspaceId: 'w1',
        boardMode: BoardMode.eat,
        name: 'Budget Street Tacos',
        budgetTier: 1,
        tags: ['street-food'],
        lat: 14.5610,
        lng: 121.0210,
        createdAt: '',
      ),
      const Place(
        id: 'p3',
        workspaceId: 'w1',
        boardMode: BoardMode.eat,
        name: 'Far Fine Dining',
        budgetTier: 4,
        tags: ['ramen', 'bar'],
        lat: 14.9000,
        lng: 121.1000,
        createdAt: '',
      ),
      const Place(
        id: 'p4',
        workspaceId: 'w1',
        boardMode: BoardMode.trip,
        name: 'Tagaytay Ridge',
        budgetTier: 2,
        tags: ['roadtrip'],
        createdAt: '',
      ),
    ];

    test('filters by mode, search, budget, visit status, tags, and distance', () {
      final byMode = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(),
        visitedPlaceIds: const {'p2'},
      );
      expect(byMode.map((p) => p.id), ['p1', 'p2', 'p3']);

      final bySearch = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(query: 'tacos'),
        visitedPlaceIds: const {},
      );
      expect(bySearch.map((p) => p.id), ['p2']);

      final byBudget = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(maxBudgetTier: 2),
        visitedPlaceIds: const {},
      );
      expect(byBudget.map((p) => p.id), ['p1', 'p2']);

      final unvisited = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(visitFilter: VisitFilter.unvisited),
        visitedPlaceIds: const {'p2'},
      );
      expect(unvisited.map((p) => p.id), ['p1', 'p3']);

      final visited = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(visitFilter: VisitFilter.visited),
        visitedPlaceIds: const {'p2'},
      );
      expect(visited.map((p) => p.id), ['p2']);

      final byTags = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(
          includedTags: {'ramen'},
          excludedTags: {'bar'},
        ),
        visitedPlaceIds: const {},
      );
      expect(byTags.map((p) => p.id), ['p1']);

      final byDistance = filterPlaces(
        places: samplePlaces,
        mode: BoardMode.eat,
        filters: const PlaceFilterState(
          anchorLat: 14.5600,
          anchorLng: 121.0200,
          maxDistanceKm: 5.0,
        ),
        visitedPlaceIds: const {},
      );
      expect(byDistance.map((p) => p.id), ['p1', 'p2']);
    });
  });

  group('GoWhereApi F2 endpoints', () {
    final samplePlaceJson = {
      'id': 'place-1',
      'workspace_id': 'ws-1',
      'board_mode': 'eat',
      'name': 'Mendokoro',
      'address': 'Makati',
      'lat': 14.56,
      'lng': 121.02,
      'maps_url': null,
      'source_url': null,
      'image_url': null,
      'budget_tier': 2,
      'est_cost_php': 500,
      'tags': ['ramen'],
      'notes': null,
      'added_by': 'mem-1',
      'created_at': '2026-12-28T00:00:00Z',
    };

    test('createPlace posts snake_case contract to /places', () async {
      Map<String, dynamic>? sentBody;
      final api = GoWhereApi(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/workspaces/abc12345/places');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'place': samplePlaceJson, 'visit': null}),
            201,
          );
        }),
      );

      final result = await api.createPlace(
        shareCode: 'abc12345',
        addedBy: 'mem-1',
        boardMode: BoardMode.eat,
        name: 'Mendokoro',
        budgetTier: 2,
        estCostPhp: 500,
        tags: const ['ramen'],
      );
      expect(sentBody!['added_by'], 'mem-1');
      expect(sentBody!['board_mode'], 'eat');
      expect(sentBody!['budget_tier'], 2);
      expect(sentBody!['est_cost_php'], 500);
      expect(result.place.id, 'place-1');
      expect(result.visit, isNull);
    });

    test('updatePlace patches /places/:id with member_id', () async {
      Map<String, dynamic>? sentBody;
      final api = GoWhereApi(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/api/workspaces/abc12345/places/place-1');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'place': samplePlaceJson}), 200);
        }),
      );

      final updated = await api.updatePlace(
        shareCode: 'abc12345',
        placeId: 'place-1',
        memberId: 'mem-1',
        boardMode: BoardMode.eat,
        name: 'Mendokoro',
        budgetTier: 2,
      );
      expect(sentBody!['member_id'], 'mem-1');
      expect(sentBody!['budget_tier'], 2);
      expect(updated.id, 'place-1');
    });

    test('deletePlace sends DELETE with member_id JSON body', () async {
      Map<String, dynamic>? sentBody;
      final api = GoWhereApi(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          expect(request.method, 'DELETE');
          expect(request.url.path, '/api/workspaces/abc12345/places/place-1');
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'deletedId': 'place-1'}), 200);
        }),
      );

      final deletedId = await api.deletePlace(
        shareCode: 'abc12345',
        placeId: 'place-1',
        memberId: 'mem-1',
      );
      expect(sentBody, {'member_id': 'mem-1'});
      expect(deletedId, 'place-1');
    });

    test('setPlaceVisit posts to singular /visit with dishes', () async {
      Map<String, dynamic>? sentBody;
      final api = GoWhereApi(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url.path,
            '/api/workspaces/abc12345/places/place-1/visit',
          );
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'visit': {
                'place_id': 'place-1',
                'member_id': 'mem-1',
                'visited_at': '2026-12-28',
                'rating': 5,
                'review_note': 'Awesome broth',
                'dishes': [
                  {'name': 'Shoyu', 'verdict': 'loved'},
                ],
                'photo_url': null,
              },
            }),
            200,
          );
        }),
      );

      final visit = await api.setPlaceVisit(
        shareCode: 'abc12345',
        placeId: 'place-1',
        memberId: 'mem-1',
        visited: true,
        rating: 5,
        reviewNote: 'Awesome broth',
        dishes: const [VisitDish(name: 'Shoyu', verdict: 'loved')],
      );
      expect(sentBody!['member_id'], 'mem-1');
      expect(sentBody!['visited'], isTrue);
      expect(sentBody!['dishes'], [
        {'name': 'Shoyu', 'verdict': 'loved'},
      ]);
      expect(visit!.rating, 5);
    });
  });
}
