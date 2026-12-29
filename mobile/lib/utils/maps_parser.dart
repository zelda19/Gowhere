final RegExp _googleHostRegex = RegExp(
  r'^(?:(?:www|maps)\.)?google\.(?:com|[a-z]{2}|(?:com|co)\.[a-z]{2})$',
);
final RegExp _mapsPathRegex = RegExp(r'^/maps(?:/|$)');
final RegExp _exactPinRegex = RegExp(
  r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)(?=[!/]|$)',
);
final RegExp _pairRegex = RegExp(
  r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$',
);
final RegExp _viewportRegex = RegExp(
  r'/@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)(?=[,/]|$)',
);

Uri? _httpUri(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return uri;
}

({double lat, double lng})? _validCoords(RegExpMatch match) {
  final lat = double.tryParse(match.group(1) ?? '');
  final lng = double.tryParse(match.group(2) ?? '');
  if (lat == null || lng == null) return null;
  if (!lat.isFinite || lat.abs() > 90) return null;
  if (!lng.isFinite || lng.abs() > 180) return null;
  return (lat: lat, lng: lng);
}

bool isShortMapsUrl(String rawUrl) {
  final uri = _httpUri(rawUrl);
  if (uri == null) return false;
  return uri.host == 'maps.app.goo.gl' ||
      (uri.host == 'goo.gl' && _mapsPathRegex.hasMatch(uri.path));
}

({double lat, double lng})? parseGoogleMapsCoords(String rawUrl) {
  final uri = _httpUri(rawUrl);
  if (uri == null || !_googleHostRegex.hasMatch(uri.host)) return null;
  if (!uri.host.startsWith('maps.') && !_mapsPathRegex.hasMatch(uri.path)) {
    return null;
  }

  String path;
  try {
    path = Uri.decodeComponent(uri.path);
  } on ArgumentError {
    return null;
  }

  final data = uri.queryParameters['data'] ?? '';
  final exactMatches = _exactPinRegex.allMatches('$path/$data').toList();
  if (exactMatches.isNotEmpty) {
    return _validCoords(exactMatches.last);
  }

  for (final key in const ['destination', 'query', 'q', 'll']) {
    final value = uri.queryParameters[key]?.trim();
    if (value == null) continue;
    final pair = _pairRegex.firstMatch(value);
    if (pair != null) {
      return _validCoords(pair);
    }
  }

  final viewport = _viewportRegex.firstMatch(path);
  return viewport != null ? _validCoords(viewport) : null;
}
