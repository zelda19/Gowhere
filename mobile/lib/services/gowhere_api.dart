import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/app_env.dart';
import '../models/workspace_models.dart';
import '../utils/external_url_policy.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.isTimeout = false});

  final String message;
  final int? statusCode;
  final bool isTimeout;

  @override
  String toString() => message;
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException([
    super.message = 'Session expired. Please sign in again.',
  ]) : super(statusCode: 401);
}

class MalformedResponseException extends ApiException {
  const MalformedResponseException([
    super.message = 'Received an unexpected response from server.',
  ]);
}

class AuthSessionResult {
  const AuthSessionResult({
    required this.member,
    this.sessionToken,
    this.recoveryCode,
  });

  final Member member;
  final String? sessionToken;
  final String? recoveryCode;
}

class CreateWorkspaceResult {
  const CreateWorkspaceResult({
    required this.workspace,
    required this.member,
    this.sessionToken,
    this.recoveryCode,
  });

  final Workspace workspace;
  final Member member;
  final String? sessionToken;
  final String? recoveryCode;
}

class GoWhereApi {
  GoWhereApi({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
    bool allowInsecureLocalhost = kDebugMode,
  }) : _client = client ?? http.Client(),
       baseUrl = ExternalUrlPolicy.validateApiBaseUrl(
         baseUrl ?? AppEnv.apiBaseUrl,
         allowInsecureLocalhost: allowInsecureLocalhost,
       );

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  Map<String, dynamic> _decodeObject(String raw) {
    if (raw.isEmpty) return const {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const MalformedResponseException();
    }
    return decoded;
  }

  Map<String, dynamic> _requireObject(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! Map<String, dynamic>) {
      throw const MalformedResponseException();
    }
    return value;
  }

  Future<CreateWorkspaceResult> createWorkspace({
    required String name,
    required String displayName,
  }) async {
    final json = await _send(
      'POST',
      '/api/workspaces',
      body: {'name': name.trim(), 'displayName': displayName.trim()},
    );
    return CreateWorkspaceResult(
      workspace: Workspace.fromJson(_requireObject(json, 'workspace')),
      member: Member.fromJson(_requireObject(json, 'member')),
      sessionToken: json['session_token'] as String?,
      recoveryCode: json['recovery_code'] as String?,
    );
  }

  Future<WorkspacePayload> fetchWorkspace(String shareCode) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send('GET', '/api/workspaces/$encoded');
    try {
      return WorkspacePayload.fromJson(json);
    } on TypeError {
      throw const MalformedResponseException();
    }
  }

  Future<AuthSessionResult> joinWorkspace({
    required String shareCode,
    required String displayName,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/members',
      body: {'displayName': displayName.trim()},
    );
    final memberMap = json['member'] is Map<String, dynamic>
        ? json['member'] as Map<String, dynamic>
        : json;
    return AuthSessionResult(
      member: Member.fromJson(memberMap),
      sessionToken: json['session_token'] as String?,
      recoveryCode: json['recovery_code'] as String?,
    );
  }

  Future<AuthSessionResult> claimMember({
    required String shareCode,
    required String memberId,
    String? recoveryCode,
    bool legacyClaim = false,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/members/claim',
      body: {
        'memberId': memberId,
        if (legacyClaim) 'legacyClaim': true,
        if (!legacyClaim && recoveryCode != null)
          'recoveryCode': recoveryCode.trim(),
      },
    );
    return AuthSessionResult(
      member: Member.fromJson(_requireObject(json, 'member')),
      sessionToken: json['session_token'] as String?,
      recoveryCode: json['recovery_code'] as String?,
    );
  }

  Future<String> rotateRecoveryCode({
    required String shareCode,
    required String? sessionToken,
    bool revokeOthers = true,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/members/rotate-recovery',
      sessionToken: sessionToken,
      body: {'revokeOthers': revokeOthers},
    );
    final code = json['recovery_code'] as String?;
    if (code == null || code.isEmpty) {
      throw const MalformedResponseException();
    }
    return code;
  }

  Future<void> revokeCurrentSession({
    required String shareCode,
    required String? sessionToken,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    await _send(
      'DELETE',
      '/api/workspaces/$encoded/sessions/current',
      sessionToken: sessionToken,
    );
  }

  Future<({Place place, PlaceVisit? visit, String? warning})> createPlace({
    required String shareCode,
    String? sessionToken,
    String? addedBy,
    required BoardMode boardMode,
    required String name,
    required int budgetTier,
    int? estCostPhp,
    List<String> tags = const [],
    String? imageUrl,
    String? mapsUrl,
    String? sourceUrl,
    String? notes,
    String? address,
    double? lat,
    double? lng,
    bool markVisited = false,
    int? rating,
    String? reviewNote,
    List<VisitDish> dishes = const [],
    String? photoUrl,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/places',
      sessionToken: sessionToken,
      body: {
        'added_by': ?addedBy,
        'board_mode': boardMode.value,
        'name': name.trim(),
        'budget_tier': budgetTier,
        'est_cost_php': estCostPhp,
        'tags': tags,
        'image_url': _nullIfBlank(imageUrl),
        'maps_url': _nullIfBlank(mapsUrl),
        'source_url': _nullIfBlank(sourceUrl),
        'notes': _nullIfBlank(notes),
        'address': _nullIfBlank(address),
        'lat': lat,
        'lng': lng,
        'mark_visited': markVisited,
        if (markVisited) 'rating': rating,
        if (markVisited && reviewNote != null)
          'review_note': _nullIfBlank(reviewNote),
        if (markVisited && dishes.isNotEmpty)
          'dishes': dishes
              .map((d) => {'name': d.name, 'verdict': d.verdict})
              .toList(),
        if (markVisited && photoUrl != null)
          'photo_url': _nullIfBlank(photoUrl),
      },
    );
    return (
      place: Place.fromJson(_requireObject(json, 'place')),
      visit: json['visit'] is Map<String, dynamic>
          ? PlaceVisit.fromJson(json['visit'] as Map<String, dynamic>)
          : null,
      warning: json['warning'] as String?,
    );
  }

  Future<Place> updatePlace({
    required String shareCode,
    required String placeId,
    String? sessionToken,
    String? memberId,
    required BoardMode boardMode,
    required String name,
    required int budgetTier,
    int? estCostPhp,
    List<String> tags = const [],
    String? imageUrl,
    String? mapsUrl,
    String? sourceUrl,
    String? notes,
    String? address,
    double? lat,
    double? lng,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(placeId);
    final json = await _send(
      'PATCH',
      '/api/workspaces/$encodedCode/places/$encodedId',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'board_mode': boardMode.value,
        'name': name.trim(),
        'budget_tier': budgetTier,
        'est_cost_php': estCostPhp,
        'tags': tags,
        'image_url': _nullIfBlank(imageUrl),
        'maps_url': _nullIfBlank(mapsUrl),
        'source_url': _nullIfBlank(sourceUrl),
        'notes': _nullIfBlank(notes),
        'address': _nullIfBlank(address),
        'lat': lat,
        'lng': lng,
      },
    );
    return Place.fromJson(_requireObject(json, 'place'));
  }

  Future<String> deletePlace({
    required String shareCode,
    required String placeId,
    String? sessionToken,
    String? memberId,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(placeId);
    final json = await _send(
      'DELETE',
      '/api/workspaces/$encodedCode/places/$encodedId',
      sessionToken: sessionToken,
      body: {'member_id': ?memberId},
    );
    return (json['deletedId'] as String?) ?? placeId;
  }

  Future<PlaceVisit?> setPlaceVisit({
    required String shareCode,
    required String placeId,
    String? sessionToken,
    String? memberId,
    required bool visited,
    int? rating,
    String? reviewNote,
    List<VisitDish> dishes = const [],
    String? photoUrl,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(placeId);
    final json = await _send(
      'POST',
      '/api/workspaces/$encodedCode/places/$encodedId/visit',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'visited': visited,
        'rating': visited ? rating : null,
        'review_note': visited ? _nullIfBlank(reviewNote) : null,
        'dishes': visited
            ? dishes.map((d) => {'name': d.name, 'verdict': d.verdict}).toList()
            : const [],
        'photo_url': visited ? _nullIfBlank(photoUrl) : null,
      },
    );
    return json['visit'] is Map<String, dynamic>
        ? PlaceVisit.fromJson(json['visit'] as Map<String, dynamic>)
        : null;
  }

  Future<({String signedUrl, String storageRef})> uploadPhoto({
    required String shareCode,
    String? sessionToken,
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final uri = Uri.parse('$baseUrl/api/workspaces/$encodedCode/upload');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      );
    if (sessionToken != null && sessionToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $sessionToken';
    }

    try {
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      final decoded = _decodeObject(response.body);
      if (response.statusCode == 401) {
        throw UnauthorizedException(
          decoded['error'] as String? ??
              'Session expired. Please sign in again.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorMsg =
            decoded['error'] as String? ??
            _defaultErrorForStatus(response.statusCode);
        throw ApiException(errorMsg, statusCode: response.statusCode);
      }
      final url = decoded['url'] as String?;
      final ref = decoded['ref'] as String?;
      if (url == null ||
          url.isEmpty ||
          ExternalUrlPolicy.validateImageUrl(url) == null) {
        throw const MalformedResponseException(
          'Server returned an invalid photo URL.',
        );
      }
      return (signedUrl: url, storageRef: ref ?? url);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Upload timed out. Please try again.',
        isTimeout: true,
      );
    } on SocketException {
      throw const ApiException('No internet connection. Check your network.');
    } on FormatException {
      throw const MalformedResponseException();
    } catch (_) {
      throw const ApiException('Could not upload photo. Please try again.');
    }
  }

  Future<void> deleteUploadedPhoto({
    required String shareCode,
    required String storageRef,
    String? sessionToken,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    await _send(
      'DELETE',
      '/api/workspaces/$encodedCode/upload',
      sessionToken: sessionToken,
      body: {'ref': storageRef},
    );
  }

  Future<Outing> createOuting({
    required String shareCode,
    String? sessionToken,
    String? memberId,
    required String title,
    required BoardMode boardMode,
    int maxVotesPerMember = 3,
    String? anchorLabel,
    double? anchorLat,
    double? anchorLng,
    String? plannedDate,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/outings',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'title': title.trim(),
        'board_mode': boardMode.value,
        'max_votes_per_member': maxVotesPerMember,
        'anchor_label': _nullIfBlank(anchorLabel),
        'anchor_lat': anchorLat,
        'anchor_lng': anchorLng,
        'planned_date': _nullIfBlank(plannedDate),
      },
    );
    return Outing.fromJson(_requireObject(json, 'outing'));
  }

  Future<Outing> updateOuting({
    required String shareCode,
    required String outingId,
    String? sessionToken,
    String? memberId,
    String? status,
    String? winnerPlaceId,
    bool includeWinnerPlaceId = false,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'PATCH',
      '/api/workspaces/$encodedCode/outings/$encodedId',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'status': ?status,
        if (includeWinnerPlaceId) 'winner_place_id': winnerPlaceId,
      },
    );
    return Outing.fromJson(_requireObject(json, 'outing'));
  }

  Future<Rsvp> upsertRsvp({
    required String shareCode,
    required String outingId,
    String? sessionToken,
    String? memberId,
    required String status,
    int? maxBudgetTier,
    String? dietaryNote,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'PUT',
      '/api/workspaces/$encodedCode/outings/$encodedId/rsvp',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'status': status,
        'max_budget_tier': maxBudgetTier,
        'dietary_note': _nullIfBlank(dietaryNote),
      },
    );
    return Rsvp.fromJson(_requireObject(json, 'rsvp'));
  }

  Future<Vote?> setVote({
    required String shareCode,
    required String outingId,
    String? sessionToken,
    String? memberId,
    required String placeId,
    required String? voteType,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'POST',
      '/api/workspaces/$encodedCode/outings/$encodedId/votes',
      sessionToken: sessionToken,
      body: {
        'member_id': ?memberId,
        'place_id': placeId,
        'vote_type': voteType,
      },
    );
    return json['vote'] is Map<String, dynamic>
        ? Vote.fromJson(json['vote'] as Map<String, dynamic>)
        : null;
  }

  String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? sessionToken,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (sessionToken != null && sessionToken.isNotEmpty)
        'Authorization': 'Bearer $sessionToken',
    };

    try {
      late final http.Response response;
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: jsonEncode(body))
              .timeout(timeout);
        case 'PUT':
          response = await _client
              .put(uri, headers: headers, body: jsonEncode(body))
              .timeout(timeout);
        case 'PATCH':
          response = await _client
              .patch(uri, headers: headers, body: jsonEncode(body))
              .timeout(timeout);
        case 'DELETE':
          final request = http.Request('DELETE', uri)
            ..headers.addAll(headers)
            ..body = jsonEncode(body ?? const {});
          response = await (() async {
            final streamed = await _client.send(request);
            return http.Response.fromStream(streamed);
          })().timeout(timeout);
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }

      final decoded = _decodeObject(response.body);
      if (response.statusCode == 401) {
        throw UnauthorizedException(
          decoded['error'] as String? ??
              'Session expired. Please sign in again.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorMsg =
            decoded['error'] as String? ??
            _defaultErrorForStatus(response.statusCode);
        throw ApiException(errorMsg, statusCode: response.statusCode);
      }

      return decoded;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Request timed out. Please try again.',
        isTimeout: true,
      );
    } on SocketException {
      throw const ApiException('No internet connection. Check your network.');
    } on FormatException {
      throw const MalformedResponseException();
    } catch (_) {
      throw const ApiException('Could not reach GoWhere. Please try again.');
    }
  }

  String _defaultErrorForStatus(int statusCode) {
    if (statusCode == 404) return 'Board not found.';
    if (statusCode == 409) return 'That name is already taken on this board.';
    if (statusCode >= 500) return 'Server error. Please try again shortly.';
    return 'Request failed ($statusCode).';
  }
}
