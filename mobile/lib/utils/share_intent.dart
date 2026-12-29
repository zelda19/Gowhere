import 'package:flutter/services.dart';

import 'external_url_policy.dart';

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

const int _maxSharedTextLength = 2048;
final RegExp _urlRegex = RegExp(r'https?://\S+', caseSensitive: false);
final RegExp _trailingPunctuationRegex = RegExp(r'[.,;:!?)\]>]+$');

String? _cleanLeadingName(String text) {
  final cleaned = text
      .trim()
      .replaceAll(RegExp(r'[\s\-–—|:]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return null;
  return cleaned.length > 120 ? cleaned.substring(0, 120).trim() : cleaned;
}

SharedSpotDraft parseSharedText(String raw) {
  final bounded = raw.length > _maxSharedTextLength
      ? raw.substring(0, _maxSharedTextLength)
      : raw;
  final trimmed = bounded.trim();
  if (trimmed.isEmpty) return const SharedSpotDraft();

  final directShareCode = ExternalUrlPolicy.extractBoardShareCode(trimmed);
  if (directShareCode != null) {
    return SharedSpotDraft(shareCode: directShareCode);
  }

  final match = _urlRegex.firstMatch(trimmed);
  if (match == null) {
    return SharedSpotDraft(suggestedName: _cleanLeadingName(trimmed));
  }

  final rawUrl = match.group(0)!.replaceAll(_trailingPunctuationRegex, '');
  final leading = trimmed.substring(0, match.start);
  final suggestedName = _cleanLeadingName(leading);

  final embeddedCode = ExternalUrlPolicy.extractBoardShareCode(rawUrl);
  if (embeddedCode != null) {
    return SharedSpotDraft(shareCode: embeddedCode);
  }

  final mapsUri = ExternalUrlPolicy.validateMapsUrl(rawUrl);
  if (mapsUri != null) {
    return SharedSpotDraft(
      suggestedName: suggestedName,
      mapsUrl: mapsUri.toString(),
    );
  }

  final externalUri = ExternalUrlPolicy.validateExternalLaunchUrl(rawUrl);
  if (externalUri != null) {
    return SharedSpotDraft(
      suggestedName: suggestedName,
      sourceUrl: externalUri.toString(),
    );
  }

  return SharedSpotDraft(suggestedName: suggestedName);
}

class ShareIntentBridge {
  ShareIntentBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'app.gowhere/share_intent';
  final MethodChannel _channel;

  Future<String?> getInitialSharedText() async {
    try {
      final result = await _channel.invokeMethod<String>(
        'getInitialSharedText',
      );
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
