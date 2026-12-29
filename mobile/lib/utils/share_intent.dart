import 'package:flutter/services.dart';

import '../models/workspace_models.dart';

class SharedSpotDraft {
  const SharedSpotDraft({
    this.shareCode,
    this.suggestedName,
    this.mapsUrl,
    this.sourceUrl,
  });

  final String? shareCode;
  final String? suggestedName;
  final String? mapsUrl;
  final String? sourceUrl;

  bool get hasSpotData =>
      (suggestedName != null && suggestedName!.isNotEmpty) ||
      (mapsUrl != null && mapsUrl!.isNotEmpty) ||
      (sourceUrl != null && sourceUrl!.isNotEmpty);
}

final RegExp _urlRegex = RegExp(r'https?://\S+', caseSensitive: false);
final RegExp _googleMapsHostRegex = RegExp(
  r'^(?:(?:www|maps)\.)?google\.(?:com|[a-z]{2}|(?:com|co)\.[a-z]{2})$',
  caseSensitive: false,
);

bool _isGoogleMapsUrl(String rawUrl) {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null || !uri.hasScheme) return false;
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();
  if (host == 'maps.app.goo.gl') return true;
  if (host == 'goo.gl' && (path == '/maps' || path.startsWith('/maps/'))) {
    return true;
  }
  if (_googleMapsHostRegex.hasMatch(host)) {
    return host.startsWith('maps.') ||
        path == '/maps' ||
        path.startsWith('/maps/');
  }
  return false;
}

String? _cleanLeadingName(String text) {
  final cleaned = text
      .trim()
      .replaceAll(RegExp(r'[\s\-–—|:]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? null : cleaned;
}

SharedSpotDraft parseSharedText(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return const SharedSpotDraft();

  final shareCode = extractShareCode(trimmed);
  if (shareCode != null) {
    return SharedSpotDraft(shareCode: shareCode);
  }

  final match = _urlRegex.firstMatch(trimmed);
  if (match == null) {
    return SharedSpotDraft(suggestedName: _cleanLeadingName(trimmed));
  }

  final url = match.group(0)!;
  final leading = trimmed.substring(0, match.start);
  final suggestedName = _cleanLeadingName(leading);

  if (_isGoogleMapsUrl(url)) {
    return SharedSpotDraft(
      suggestedName: suggestedName,
      mapsUrl: url,
    );
  }

  return SharedSpotDraft(
    suggestedName: suggestedName,
    sourceUrl: url,
  );
}

class ShareIntentBridge {
  ShareIntentBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'app.gowhere/share_intent';
  final MethodChannel _channel;

  Future<String?> getInitialSharedText() async {
    try {
      final result = await _channel.invokeMethod<String>('getInitialSharedText');
      final trimmed = result?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  void listen(void Function(String text) onSharedText) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText' && call.arguments is String) {
        final text = (call.arguments as String).trim();
        if (text.isNotEmpty) {
          onSharedText(text);
        }
      }
    });
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
  }
}
