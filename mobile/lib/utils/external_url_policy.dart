class ExternalUrlPolicy {
  ExternalUrlPolicy._();

  static final RegExp _googleMapsHostRegex = RegExp(
    r'^(?:(?:www|maps)\.)?google\.(?:com|[a-z]{2}|(?:com|co)\.[a-z]{2})$',
    caseSensitive: false,
  );
  static final RegExp _mapsPathRegex = RegExp(
    r'^/maps(?:/|$)',
    caseSensitive: false,
  );
  static final RegExp _ipv4Regex = RegExp(
    r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
  );
  static final RegExp _controlCharsRegex = RegExp(r'[\x00-\x1F\x7F\s]');
  static final RegExp _shareCodeRegex = RegExp(r'^[A-Za-z0-9_-]{8,32}$');
  static final RegExp _shareUrlPathRegex = RegExp(r'/w/([A-Za-z0-9_-]+)');

  static String _normalizeHost(String rawHost) {
    var host = rawHost.trim().toLowerCase();
    if (host.startsWith('[') && host.endsWith(']')) {
      host = host.substring(1, host.length - 1);
    }
    while (host.endsWith('.')) {
      host = host.substring(0, host.length - 1);
    }
    return host;
  }

  static bool isPrivateOrLoopbackHost(String rawHost) {
    final host = _normalizeHost(rawHost);
    if (host.isEmpty) return true;
    if (host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local')) {
      return true;
    }
    if (host == '::1' ||
        host == '0.0.0.0' ||
        host.startsWith('fe80:') ||
        host.startsWith('fc') ||
        host.startsWith('fd')) {
      return true;
    }
    final match = _ipv4Regex.firstMatch(host);
    if (match != null) {
      final a = int.tryParse(match.group(1)!) ?? 0;
      final b = int.tryParse(match.group(2)!) ?? 0;
      if (a == 10 || a == 127 || a == 0) return true;
      if (a == 169 && b == 254) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
      if (a == 192 && b == 168) return true;
    }
    return false;
  }

  static Uri? _parseSafeHttps(
    String raw, {
    bool allowInsecureLocalhost = false,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || _controlCharsRegex.hasMatch(trimmed)) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;
    if (uri.userInfo.isNotEmpty) return null;

    final scheme = uri.scheme.toLowerCase();
    final host = _normalizeHost(uri.host);
    if (host.isEmpty) return null;

    if (scheme == 'http') {
      final isLoopback =
          host == 'localhost' || host == '127.0.0.1' || host == '::1';
      if (!allowInsecureLocalhost || !isLoopback) return null;
      return uri.replace(host: host);
    }

    if (scheme != 'https') return null;
    if (!allowInsecureLocalhost && isPrivateOrLoopbackHost(host)) return null;
    if (allowInsecureLocalhost && isPrivateOrLoopbackHost(host)) {
      final isLoopback =
          host == 'localhost' || host == '127.0.0.1' || host == '::1';
      if (!isLoopback) return null;
    }
    return uri.replace(host: host);
  }

  static String validateApiBaseUrl(
    String raw, {
    bool allowInsecureLocalhost = false,
  }) {
    final uri = _parseSafeHttps(
      raw,
      allowInsecureLocalhost: allowInsecureLocalhost,
    );
    if (uri == null) {
      throw ArgumentError.value(
        raw,
        'baseUrl',
        'API base URL must be a valid HTTPS origin without credentials.',
      );
    }
    return uri.toString().replaceAll(RegExp(r'/+$'), '');
  }

  static Uri? validateExternalLaunchUrl(String? raw) {
    if (raw == null) return null;
    return _parseSafeHttps(raw);
  }

  static Uri? validateImageUrl(String? raw) {
    if (raw == null) return null;
    return _parseSafeHttps(raw);
  }

  static bool isGoogleMapsUri(Uri uri) {
    final host = _normalizeHost(uri.host);
    final path = uri.path.toLowerCase();
    if (host == 'maps.app.goo.gl') return true;
    if (host == 'goo.gl' && _mapsPathRegex.hasMatch(path)) return true;
    if (_googleMapsHostRegex.hasMatch(host)) {
      return host.startsWith('maps.') || _mapsPathRegex.hasMatch(path);
    }
    return false;
  }

  static Uri? validateMapsUrl(String? raw) {
    if (raw == null) return null;
    final uri = _parseSafeHttps(raw);
    if (uri == null || !isGoogleMapsUri(uri)) return null;
    return uri;
  }

  static bool isShortMapsUri(Uri uri) {
    final host = _normalizeHost(uri.host);
    return host == 'maps.app.goo.gl' ||
        (host == 'goo.gl' && _mapsPathRegex.hasMatch(uri.path));
  }

  static String? extractBoardShareCode(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (_shareCodeRegex.hasMatch(trimmed)) {
      return trimmed;
    }

    final uri = _parseSafeHttps(trimmed);
    if (uri != null && uri.path.contains('/w/')) {
      final candidate = _shareUrlPathRegex.firstMatch(uri.path)?.group(1);
      if (candidate != null && _shareCodeRegex.hasMatch(candidate)) {
        return candidate;
      }
    }

    return null;
  }
}
