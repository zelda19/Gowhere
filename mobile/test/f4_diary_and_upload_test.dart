import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/utils/diary_stats.dart';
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

void main() {
  group('computeDiaryStats', () {
    test('computes counts, average, timeline order, and top favorites', () {
      final places = [
        _place('p1', 'Ramen'),
        _place('p2', 'Cafe'),
        _place('p3', 'Bakery'),
        _place('p4', 'Sushi'),
        _place('p5', 'Bistro'),
        _place('p6', 'Trip Spot', mode: BoardMode.trip),
      ];

      const visits = [
        PlaceVisit(
          placeId: 'p1',
          memberId: 'm1',
          visitedAt: '2026-12-01',
          rating: 5,
          dishes: [],
        ),
        PlaceVisit(
          placeId: 'p2',
          memberId: 'm1',
          visitedAt: '2026-12-05',
          rating: 4,
          dishes: [],
        ),
        PlaceVisit(
          placeId: 'p3',
          memberId: 'm1',
          visitedAt: '2026-12-03',
          rating: 3,
          dishes: [],
        ),
        PlaceVisit(
          placeId: 'p4',
          memberId: 'm2',
          visitedAt: '2026-12-10',
          rating: 5,
          dishes: [],
        ),
        PlaceVisit(
          placeId: 'p5',
          memberId: 'm2',
          visitedAt: '2026-12-09',
          rating: 5,
          dishes: [],
        ),
        PlaceVisit(
          placeId: 'p6',
          memberId: 'm1',
          visitedAt: '2026-12-11',
          rating: 5,
          dishes: [],
        ),
      ];

      final mine = computeDiaryStats(
        mode: BoardMode.eat,
        places: places,
        visits: visits,
        activeMemberId: 'm1',
        everyone: false,
      );

      expect(mine.visitedCount, 3);
      expect(mine.wantToTryCount, 2);
      expect(mine.ratedCount, 3);
      expect(mine.averageRating, 4.0);
      expect(mine.entries.map((e) => e.place.id).toList(), ['p2', 'p3', 'p1']);
      expect(mine.topFavorites.map((e) => e.place.id).toList(), [
        'p1',
        'p2',
        'p3',
      ]);

      final everyone = computeDiaryStats(
        mode: BoardMode.eat,
        places: places,
        visits: visits,
        activeMemberId: 'm1',
        everyone: true,
      );

      expect(everyone.visitedCount, 5);
      expect(everyone.wantToTryCount, 0);
      expect(everyone.topFavorites.length, 4);
      expect(everyone.topFavorites.first.place.id, 'p4');
    });
  });

  group('GoWhereApi F4 upload & visit photo', () {
    test('uploadPhoto sends multipart with member_id and image/jpeg contentType',
        () async {
      late String capturedPath;
      late String capturedMethod;
      late String capturedContentType;
      late String capturedBody;

      late String capturedAuth;
      final client = MockClient.streaming((request, bodyStream) async {
        capturedPath = request.url.path;
        capturedMethod = request.method;
        capturedContentType = request.headers['content-type'] ?? '';
        capturedAuth = request.headers['authorization'] ?? '';
        final bytes = await bodyStream.toBytes();
        capturedBody = utf8.decode(bytes, allowMalformed: true);
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({
                'url': 'https://cdn.example.test/photo.jpg',
                'ref': 'storage://place-photos/ws-1/photo.jpg',
              }),
            ),
          ),
          201,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final uploaded = await api.uploadPhoto(
        shareCode: 'abc12345',
        sessionToken: 'tok-test-12345678901234567890',
        bytes: const [255, 216, 255, 224],
        filename: 'ramen.jpg',
        mimeType: 'image/jpeg',
      );

      expect(capturedMethod, 'POST');
      expect(capturedPath, '/api/workspaces/abc12345/upload');
      expect(capturedContentType, contains('multipart/form-data'));
      expect(capturedAuth, 'Bearer tok-test-12345678901234567890');
      expect(capturedBody, contains('name="file"'));
      expect(capturedBody.toLowerCase(), contains('content-type: image/jpeg'));
      expect(uploaded.signedUrl, 'https://cdn.example.test/photo.jpg');
      expect(uploaded.storageRef, 'storage://place-photos/ws-1/photo.jpg');
    });

    test('setPlaceVisit includes photo_url when visited', () async {
      late Map<String, dynamic> capturedBody;
      final client = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'visit': {
              'place_id': 'p1',
              'member_id': 'm1',
              'visited_at': '2026-12-28',
              'rating': 5,
              'review_note': 'Great',
              'dishes': [],
              'photo_url': 'https://cdn.example.test/visit.jpg',
            },
          }),
          200,
        );
      });

      final api = GoWhereApi(client: client, baseUrl: 'https://example.test');
      final visit = await api.setPlaceVisit(
        shareCode: 'abc12345',
        placeId: 'p1',
        memberId: 'm1',
        visited: true,
        rating: 5,
        reviewNote: 'Great',
        photoUrl: 'https://cdn.example.test/visit.jpg',
      );

      expect(capturedBody['photo_url'], 'https://cdn.example.test/visit.jpg');
      expect(visit?.photoUrl, 'https://cdn.example.test/visit.jpg');
    });
  });
}
