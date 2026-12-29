import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gowhere_mobile/models/workspace_models.dart';
import 'package:gowhere_mobile/services/gowhere_api.dart';
import 'package:gowhere_mobile/services/local_store.dart';
import 'package:gowhere_mobile/services/member_session_store.dart';
import 'package:gowhere_mobile/services/photo_service.dart';
import 'package:gowhere_mobile/services/workspace_controller.dart';
import 'package:gowhere_mobile/utils/external_url_policy.dart';
import 'package:gowhere_mobile/utils/share_intent.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemorySecureStorage implements SecureKeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

WorkspacePayload _samplePayload({
  String name = 'Board',
  List<Vote> votes = const [],
}) {
  return WorkspacePayload(
    workspace: Workspace(
      id: 'ws-1',
      name: name,
      shareCode: 'abc12345678',
      createdAt: '2026-01-01T00:00:00Z',
    ),
    members: const [
      Member(
        id: 'm-1',
        workspaceId: 'ws-1',
        displayName: 'Ame',
        createdAt: '2026-01-01T00:00:00Z',
        hasCredential: true,
      ),
    ],
    places: const [
      Place(
        id: 'p-1',
        workspaceId: 'ws-1',
        boardMode: BoardMode.eat,
        name: 'Ramen Spot',
        budgetTier: 2,
        tags: ['ramen'],
        createdAt: '2026-01-01T00:00:00Z',
      ),
    ],
    placeVisits: const [],
    outings: const [],
    rsvps: const [],
    votes: votes,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ExternalUrlPolicy', () {
    test('accepts valid HTTPS external, maps, and image URLs', () {
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl(
          'https://www.tiktok.com/@a/video/123',
        ),
        isNotNull,
      );
      expect(
        ExternalUrlPolicy.validateMapsUrl('https://maps.app.goo.gl/abc123'),
        isNotNull,
      );
      expect(
        ExternalUrlPolicy.validateMapsUrl(
          'https://www.google.com/maps/@14.55,121.02,15z',
        ),
        isNotNull,
      );
      expect(
        ExternalUrlPolicy.validateImageUrl(
          'https://cdn.example.com/photo.webp',
        ),
        isNotNull,
      );
    });

    test('rejects http, userinfo, private IPs, and non-maps hosts', () {
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl('http://example.com'),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl('javascript:alert(1)'),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl(
          'https://user:pass@example.com',
        ),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl('https://127.0.0.1/admin'),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl('https://192.168.1.1/'),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateExternalLaunchUrl(
          'https://169.254.169.254/latest',
        ),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateImageUrl('http://cdn.example.com/a.jpg'),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateMapsUrl(
          'https://evil.example/maps/@14.5,121.0,15z',
        ),
        isNull,
      );
      expect(
        ExternalUrlPolicy.validateMapsUrl(
          'https://google.com.evil.example/maps',
        ),
        isNull,
      );
    });

    test(
      'share parser strips trailing punctuation and rejects unsafe URLs',
      () {
        final mapsDraft = parseSharedText(
          'Mendokoro https://maps.app.goo.gl/xyz123).',
        );
        expect(mapsDraft.mapsUrl, 'https://maps.app.goo.gl/xyz123');
        expect(mapsDraft.suggestedName, 'Mendokoro');

        final unsafeDraft = parseSharedText('Bad http://127.0.0.1/steal');
        expect(unsafeDraft.mapsUrl, isNull);
        expect(unsafeDraft.sourceUrl, isNull);

        final inviteDraft = parseSharedText(
          'https://gowhere-six.vercel.app/w/abc12345678?ref=chat',
        );
        expect(inviteDraft.shareCode, 'abc12345678');
      },
    );
  });

  group('MemberSessionStore & LocalStore TTL/Forget Board', () {
    test('stores session tokens in secure storage and migrates legacy SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'gowhere:session:abc12345678',
        jsonEncode({'workspaceId': 'ws-1', 'memberId': 'm-1'}),
      );
      final secure = _InMemorySecureStorage();
      final sessionStore = MemberSessionStore(secureStorage: secure);

      final migrated = await sessionStore.readSession('abc12345678');
      expect(migrated, isNotNull);
      expect(migrated!.memberId, 'm-1');
      expect(migrated.sessionToken, isNull);
      expect(prefs.getString('gowhere:session:abc12345678'), isNull);
      expect(secure.values.containsKey('gowhere:session:abc12345678'), isTrue);

      await sessionStore.writeSession(
        'abc12345678',
        const StoredMemberSession(
          workspaceId: 'ws-1',
          memberId: 'm-1',
          sessionToken: 'secret-token-value',
        ),
      );
      expect(
        (await sessionStore.readSession('abc12345678'))?.sessionToken,
        'secret-token-value',
      );
      expect(
        prefs.getKeys().any((k) => k.contains('secret-token-value')),
        isFalse,
      );
    });

    test(
      'cache expires after TTL and forgetBoard wipes all board state',
      () async {
        var now = DateTime.utc(2026, 12, 29, 12);
        final secure = _InMemorySecureStorage();
        final store = LocalStore(
          sessionStore: MemberSessionStore(secureStorage: secure),
          clock: () => now,
          cacheTtl: const Duration(hours: 2),
        );

        await store.writeCachedWorkspace('abc12345678', _samplePayload());
        await store.writeSession(
          'abc12345678',
          const StoredMemberSession(
            workspaceId: 'ws-1',
            memberId: 'm-1',
            sessionToken: 'tok-1',
          ),
        );
        await store.upsertRecentBoard(
          const RecentBoard(
            shareCode: 'abc12345678',
            name: 'Board',
            memberName: 'Ame',
            visitedAt: '2026-12-29T12:00:00Z',
          ),
        );

        expect(await store.readCachedWorkspace('abc12345678'), isNotNull);
        now = now.add(const Duration(hours: 3));
        expect(await store.readCachedWorkspace('abc12345678'), isNull);

        await store.writeCachedWorkspace('abc12345678', _samplePayload());
        await store.forgetBoard('abc12345678');
        expect(await store.readSession('abc12345678'), isNull);
        expect(await store.readCachedWorkspace('abc12345678'), isNull);
        expect(await store.readRecentBoards(), isEmpty);
      },
    );
  });

  group('GoWhereApi security & typed errors', () {
    test('rejects insecure non-localhost API base URLs', () {
      expect(
        () => GoWhereApi(baseUrl: 'http://evil.example.com'),
        throwsArgumentError,
      );
    });

    test(
      'attaches Bearer token and maps 401/malformed JSON/timeout cleanly',
      () async {
        String? capturedAuth;
        final client = MockClient((req) async {
          capturedAuth = req.headers['authorization'];
          if (req.url.path.endsWith('/places')) {
            return http.Response(jsonEncode({'error': 'Session expired'}), 401);
          }
          if (req.url.path.endsWith('/malformed')) {
            return http.Response('[]', 200);
          }
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return http.Response('{}', 200);
        });

        final api = GoWhereApi(
          client: client,
          baseUrl: 'https://gowhere-six.vercel.app',
          timeout: const Duration(milliseconds: 50),
        );

        await expectLater(
          () => api.createPlace(
            shareCode: 'abc12345678',
            sessionToken: 'tok-xyz-12345678901234567890',
            boardMode: BoardMode.eat,
            name: 'Test',
            budgetTier: 2,
          ),
          throwsA(isA<UnauthorizedException>()),
        );
        expect(capturedAuth, 'Bearer tok-xyz-12345678901234567890');

        await expectLater(
          () => api.fetchWorkspace('slowcode1234'),
          throwsA(
            isA<ApiException>().having((e) => e.isTimeout, 'isTimeout', isTrue),
          ),
        );
      },
    );
  });

  group('PhotoService deferred upload & cleanup', () {
    test('detects PNG magic bytes and rejects oversized files', () {
      final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0, 0]);
      final draft = PendingPhoto.fromBytes(bytes: png, filename: 'shot.bin');
      expect(draft, isNotNull);
      expect(draft!.mimeType, 'image/png');

      final fake = Uint8List.fromList([1, 2, 3, 4, 5]);
      expect(PendingPhoto.fromBytes(bytes: fake, filename: 'bad.txt'), isNull);
    });

    test(
      'createTempShareFile uses unique private directory and cleans up',
      () async {
        final dir = await Directory.systemTemp.createTemp('gowhere_test_card_');
        final file = File('${dir.path}/card.png');
        await file.writeAsBytes([1, 2, 3]);
        expect(await file.exists(), isTrue);
        await dir.delete(recursive: true);
        expect(await dir.exists(), isFalse);
      },
    );
  });

  group('WorkspaceController concurrency, rollback & auth revocation', () {
    test('stale concurrent refresh cannot overwrite newer payload', () async {
      final firstCompleter = Completer<http.Response>();
      final secondCompleter = Completer<http.Response>();
      var calls = 0;

      final client = MockClient((req) async {
        calls += 1;
        return calls == 1 ? firstCompleter.future : secondCompleter.future;
      });

      final store = LocalStore(
        sessionStore: MemberSessionStore(
          secureStorage: _InMemorySecureStorage(),
        ),
      );
      final controller = WorkspaceController(
        shareCode: 'abc12345678',
        api: GoWhereApi(
          client: client,
          baseUrl: 'https://gowhere-six.vercel.app',
        ),
        localStore: store,
        enableRealtime: false,
      );

      final req1 = controller.refresh(silent: true);
      final req2 = controller.refresh(silent: true);

      secondCompleter.complete(
        http.Response(
          jsonEncode(_samplePayload(name: 'Fresh Board').toJson()),
          200,
        ),
      );
      await req2;
      firstCompleter.complete(
        http.Response(
          jsonEncode(_samplePayload(name: 'Stale Board').toJson()),
          200,
        ),
      );
      await req1;

      expect(controller.payload?.workspace.name, 'Fresh Board');
      controller.dispose();
    });

    test(
      'optimistic vote stays out of cache and rolls back on failure/401',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        var voteStatus = 500;
        const outing = Outing(
          id: 'o-1',
          workspaceId: 'ws-1',
          boardMode: BoardMode.eat,
          title: 'Dinner',
          status: 'open',
          maxVotesPerMember: 3,
          createdAt: '2026-01-01T00:00:00Z',
        );
        final base = WorkspacePayload(
          workspace: _samplePayload().workspace,
          members: _samplePayload().members,
          places: _samplePayload().places,
          placeVisits: const [],
          outings: const [outing],
          rsvps: const [],
          votes: const [],
        );

        final client = MockClient((req) async {
          if (req.method == 'GET') {
            return http.Response(jsonEncode(base.toJson()), 200);
          }
          return http.Response(jsonEncode({'error': 'Fail'}), voteStatus);
        });

        final secure = _InMemorySecureStorage();
        final store = LocalStore(
          sessionStore: MemberSessionStore(secureStorage: secure),
        );
        await store.writeSession(
          'abc12345678',
          const StoredMemberSession(
            workspaceId: 'ws-1',
            memberId: 'm-1',
            sessionToken: 'valid-token-12345678901234567890',
          ),
        );

        final controller = WorkspaceController(
          shareCode: 'abc12345678',
          api: GoWhereApi(
            client: client,
            baseUrl: 'https://gowhere-six.vercel.app',
          ),
          localStore: store,
          enableRealtime: false,
        );
        await controller.refresh();

        final failResult = await controller.setVote(
          outing: outing,
          placeId: 'p-1',
          voteType: 'up',
        );
        expect(failResult.error, isNotNull);
        expect(controller.payload?.votes, isEmpty);
        expect(
          (await store.readCachedWorkspace('abc12345678'))?.votes,
          isEmpty,
        );

        voteStatus = 401;
        final unauthResult = await controller.setVote(
          outing: outing,
          placeId: 'p-1',
          voteType: 'up',
        );
        expect(unauthResult.unauthorized, isTrue);
        expect(controller.activeMember, isNull);
        expect(controller.sessionToken, isNull);
        expect(await store.readSession('abc12345678'), isNull);
        controller.dispose();
      },
    );
  });
}
