import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/app_env.dart';
import '../models/workspace_models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class CreateWorkspaceResult {
  const CreateWorkspaceResult({
    required this.workspace,
    required this.member,
  });

  final Workspace workspace;
  final Member member;
}

class GoWhereApi {
  GoWhereApi({
    http.Client? client,
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  })  : _client = client ?? http.Client(),
        baseUrl = (baseUrl ?? AppEnv.apiBaseUrl).replaceAll(RegExp(r'/+$'), '');

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  Future<CreateWorkspaceResult> createWorkspace({
    required String name,
    required String displayName,
  }) async {
    final json = await _send(
      'POST',
      '/api/workspaces',
      body: {
        'name': name.trim(),
        'displayName': displayName.trim(),
      },
    );
    return CreateWorkspaceResult(
      workspace: Workspace.fromJson(json['workspace'] as Map<String, dynamic>),
      member: Member.fromJson(json['member'] as Map<String, dynamic>),
    );
  }

  Future<WorkspacePayload> fetchWorkspace(String shareCode) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send('GET', '/api/workspaces/$encoded');
    return WorkspacePayload.fromJson(json);
  }

  Future<Member> joinWorkspace({
    required String shareCode,
    required String displayName,
  }) async {
    final encoded = Uri.encodeComponent(shareCode);
    final json = await _send(
      'POST',
      '/api/workspaces/$encoded/members',
      body: {
        'displayName': displayName.trim(),
      },
    );
    final memberMap = json['member'] is Map<String, dynamic>
        ? json['member'] as Map<String, dynamic>
        : json;
    return Member.fromJson(memberMap);
  }

  Future<({Place place, PlaceVisit? visit, String? warning})> createPlace({
    required String shareCode,
    required String addedBy,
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
      body: {
        'added_by': addedBy,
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
          'dishes':
              dishes.map((d) => {'name': d.name, 'verdict': d.verdict}).toList(),
        if (markVisited && photoUrl != null) 'photo_url': _nullIfBlank(photoUrl),
      },
    );
    return (
      place: Place.fromJson(json['place'] as Map<String, dynamic>),
      visit: json['visit'] is Map<String, dynamic>
          ? PlaceVisit.fromJson(json['visit'] as Map<String, dynamic>)
          : null,
      warning: json['warning'] as String?,
    );
  }

  Future<Place> updatePlace({
    required String shareCode,
    required String placeId,
    required String memberId,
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
      body: {
        'member_id': memberId,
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
    return Place.fromJson(json['place'] as Map<String, dynamic>);
  }

  Future<String> deletePlace({
    required String shareCode,
    required String placeId,
    required String memberId,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(placeId);
    final json = await _send(
      'DELETE',
      '/api/workspaces/$encodedCode/places/$encodedId',
      body: {'member_id': memberId},
    );
    return (json['deletedId'] as String?) ?? placeId;
  }

  Future<PlaceVisit?> setPlaceVisit({
    required String shareCode,
    required String placeId,
    required String memberId,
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
      body: {
        'member_id': memberId,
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

  Future<String> uploadPhoto({
    required String shareCode,
    required String memberId,
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final uri = Uri.parse('$baseUrl/api/workspaces/$encodedCode/upload');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..fields['member_id'] = memberId
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      );

    try {
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      Map<String, dynamic> decoded = const {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorMsg = decoded['error'] as String? ??
            _defaultErrorForStatus(response.statusCode);
        throw ApiException(errorMsg, statusCode: response.statusCode);
      }
      final url = decoded['url'] as String?;
      if (url == null || url.isEmpty) {
        throw const ApiException('Server did not return a photo URL.');
      }
      return url;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Upload timed out. Please try again.');
    } on SocketException {
      throw const ApiException('No internet connection. Check your network.');
    } on FormatException {
      throw const ApiException('Received an unexpected response from server.');
    } catch (error) {
      if (kDebugMode) debugPrint('GoWhereApi.uploadPhoto failed: $error');
      throw const ApiException('Could not upload photo. Please try again.');
    }
  }

  Future<Outing> createOuting({
    required String shareCode,
    required String memberId,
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
      body: {
        'member_id': memberId,
        'title': title.trim(),
        'board_mode': boardMode.value,
        'max_votes_per_member': maxVotesPerMember,
        'anchor_label': _nullIfBlank(anchorLabel),
        'anchor_lat': anchorLat,
        'anchor_lng': anchorLng,
        'planned_date': _nullIfBlank(plannedDate),
      },
    );
    return Outing.fromJson(json['outing'] as Map<String, dynamic>);
  }

  Future<Outing> updateOuting({
    required String shareCode,
    required String outingId,
    required String memberId,
    String? status,
    String? winnerPlaceId,
    bool includeWinnerPlaceId = false,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'PATCH',
      '/api/workspaces/$encodedCode/outings/$encodedId',
      body: {
        'member_id': memberId,
        'status': ?status,
        if (includeWinnerPlaceId) 'winner_place_id': winnerPlaceId,
      },
    );
    return Outing.fromJson(json['outing'] as Map<String, dynamic>);
  }

  Future<Rsvp> upsertRsvp({
    required String shareCode,
    required String outingId,
    required String memberId,
    required String status,
    int? maxBudgetTier,
    String? dietaryNote,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'PUT',
      '/api/workspaces/$encodedCode/outings/$encodedId/rsvp',
      body: {
        'member_id': memberId,
        'status': status,
        'max_budget_tier': maxBudgetTier,
        'dietary_note': _nullIfBlank(dietaryNote),
      },
    );
    return Rsvp.fromJson(json['rsvp'] as Map<String, dynamic>);
  }

  Future<Vote?> setVote({
    required String shareCode,
    required String outingId,
    required String memberId,
    required String placeId,
    required String? voteType,
  }) async {
    final encodedCode = Uri.encodeComponent(shareCode);
    final encodedId = Uri.encodeComponent(outingId);
    final json = await _send(
      'POST',
      '/api/workspaces/$encodedCode/outings/$encodedId/votes',
      body: {
        'member_id': memberId,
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
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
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
          final streamed = await _client.send(request).timeout(timeout);
          response = await http.Response.fromStream(streamed);
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }

      Map<String, dynamic> decoded = const {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errorMsg = decoded['error'] as String? ??
            _defaultErrorForStatus(response.statusCode);
        throw ApiException(errorMsg, statusCode: response.statusCode);
      }

      return decoded;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Request timed out. Please try again.');
    } on SocketException {
      throw const ApiException('No internet connection. Check your network.');
    } on FormatException {
      throw const ApiException('Received an unexpected response from server.');
    } catch (error) {
      if (kDebugMode) {
        debugPrint('GoWhereApi._send($method $path) failed: $error');
      }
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
