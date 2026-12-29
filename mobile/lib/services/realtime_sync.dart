import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase/supabase.dart';

import '../config/app_env.dart';
import '../utils/external_url_policy.dart';

/// Listens to Supabase Realtime Broadcast notifications for `workspace:<shareCode>`.
///
/// Security boundary: broadcast events carry only `{ reason, at }` metadata (no PII
/// or board contents). Clients always re-fetch workspace state through the API.
/// Private broadcast channels require Supabase Auth JWTs, which conflicts with the
/// no-login model; this limitation is documented in the security report.
class WorkspaceRealtimeSync {
  WorkspaceRealtimeSync({
    required this.shareCode,
    required this.onWorkspaceUpdated,
    this.debounceDuration = const Duration(milliseconds: 300),
  });

  final String shareCode;
  final VoidCallback onWorkspaceUpdated;
  final Duration debounceDuration;

  final ValueNotifier<bool> isLive = ValueNotifier<bool>(false);

  SupabaseClient? _client;
  RealtimeChannel? _channel;
  Timer? _debounce;
  bool _starting = false;
  bool _disposed = false;

  void start() {
    if (_disposed ||
        _starting ||
        _channel != null ||
        !AppEnv.hasSupabaseConfig) {
      return;
    }
    final validUrl = ExternalUrlPolicy.validateExternalLaunchUrl(
      AppEnv.supabaseUrl,
    );
    if (validUrl == null) {
      isLive.value = false;
      return;
    }

    _starting = true;
    try {
      final client = SupabaseClient(
        validUrl.toString(),
        AppEnv.supabaseAnonKey,
      );
      _client = client;

      final channel = client.channel('workspace:$shareCode');
      _channel = channel;

      channel
          .onBroadcast(
            event: 'workspace-updated',
            callback: (_) => _scheduleRefresh(),
          )
          .subscribe((status, [error]) {
            if (_disposed) return;
            isLive.value = status == RealtimeSubscribeStatus.subscribed;
          });
    } catch (_) {
      isLive.value = false;
    } finally {
      _starting = false;
    }
  }

  void _scheduleRefresh() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      if (_disposed) return;
      onWorkspaceUpdated();
    });
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounce?.cancel();
    _debounce = null;

    final channel = _channel;
    _channel = null;
    final client = _client;
    _client = null;

    if (client != null && channel != null) {
      unawaited(client.removeChannel(channel));
    }
    if (client != null) {
      unawaited(client.dispose());
    }
    isLive.dispose();
  }
}
