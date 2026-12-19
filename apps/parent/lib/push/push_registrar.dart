import 'dart:async';

import '../api/parent_api.dart';

/// Sends this device's push tokens to the backend after sign-in and on every refresh.
class PushRegistrar {
  PushRegistrar(
    this.api, {
    required this.platform,
    required this.fcmToken,
    required this.fcmTokenRefresh,
    required this.voipToken,
    this.voipTokenChanges = const Stream.empty(),
  });

  final ParentApi api;

  /// ios | android
  final String platform;
  final Future<String?> Function() fcmToken;
  final Stream<String> fcmTokenRefresh;
  final Future<String?> Function() voipToken;

  /// Fires when PushKit delivers or rotates the VoIP token (iOS).
  final Stream<void> voipTokenChanges;
  StreamSubscription<String>? _sub;
  StreamSubscription<void>? _voipSub;

  Future<void> register({String? fcm}) async {
    // Each token is fetched on its own: on iOS getToken() throws until APNs is ready,
    // which must not stop the VoIP token (the one that rings) from being sent.
    final f = fcm ?? await _quiet(fcmToken);
    final v = platform == 'ios' ? await _quiet(voipToken) : null;
    if (f == null && v == null) return;
    try {
      await api.registerPush(platform: platform, fcmToken: f, voipToken: v);
    } catch (_) {
      // Retried on the next app start or token refresh; never shown to the parent.
    }
  }

  static Future<String?> _quiet(Future<String?> Function() get) async {
    try {
      return await get();
    } catch (_) {
      return null;
    }
  }

  void listen() {
    _sub?.cancel();
    _sub = fcmTokenRefresh.listen((t) => register(fcm: t));
    _voipSub?.cancel();
    _voipSub = voipTokenChanges.listen((_) => register());
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
    _voipSub?.cancel();
    _voipSub = null;
  }
}
