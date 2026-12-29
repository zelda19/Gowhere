import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase/supabase.dart';

import '../config/app_env.dart';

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
  bool _disposed = false;

  void start() {
    if (_disposed || _channel != null || !AppEnv.hasSupabaseConfig) return;

    try {
      final client = SupabaseClient(
        AppEnv.supabaseUrl,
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
    } catch (error) {
      if (kDebugMode) debugPrint('WorkspaceRealtimeSync.start failed: $error');
      isLive.value = false;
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
