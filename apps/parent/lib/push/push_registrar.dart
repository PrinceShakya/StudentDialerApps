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
  });

  final ParentApi api;

  /// ios | android
  final String platform;
  final Future<String?> Function() fcmToken;
  final Stream<String> fcmTokenRefresh;
  final Future<String?> Function() voipToken;
  StreamSubscription<String>? _sub;

  Future<void> register({String? fcm}) async {
    try {
      await api.registerPush(
        platform: platform,
        fcmToken: fcm ?? await fcmToken(),
        voipToken: platform == 'ios' ? await voipToken() : null,
      );
    } catch (_) {
      // Retried on the next app start or token refresh; never shown to the parent.
    }
  }

  void listen() {
    _sub?.cancel();
    _sub = fcmTokenRefresh.listen((t) => register(fcm: t));
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
