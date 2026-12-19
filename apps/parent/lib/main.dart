import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:sd_core/sd_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api/parent_api.dart';
import 'app.dart';
import 'call/call_coordinator.dart';
import 'call/callkit_call_ui.dart';
import 'call/incoming_call.dart';
import 'push/firebase_push.dart';
import 'push/push_registrar.dart';
import 'session/session_controller.dart';

const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (apiBaseUrl.isEmpty) {
    throw StateError('Build with --dart-define=API_BASE_URL=https://<portal host>');
  }
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);

  final tokens = SecureTokenStore();
  final api = ParentApi(ApiClient(baseUrl: Uri.parse(apiBaseUrl), tokens: tokens));
  final ui = CallkitCallUi();
  final messaging = FirebaseMessaging.instance;
  final push = PushRegistrar(
    api,
    platform: Platform.isIOS ? 'ios' : 'android',
    fcmToken: messaging.getToken,
    fcmTokenRefresh: messaging.onTokenRefresh,
    voipToken: ui.voipToken,
  );
  final session = SessionController(api, tokens, push: push);
  final coordinator = CallCoordinator(api, ui, LiveKitMediaSession.new)..start();
  listenForegroundPushes(ui, () => coordinator.activeCallId);

  var asked = false;
  void askPermissions() {
    if (!session.signedIn || asked) return;
    asked = true;
    messaging.requestPermission();
    if (Platform.isAndroid) {
      FlutterCallkitIncoming.requestNotificationPermission({
        'title': 'Notifications',
        'rationaleMessagePermission': 'Allow notifications so calls from your child ring on this phone.',
        'postNotificationMessageRequired': 'Allow notifications in Settings so calls can ring.',
      });
      FlutterCallkitIncoming.requestFullIntentPermission();
    }
  }

  session.addListener(askPermissions);
  await session.restore();
  askPermissions();

  // Cold start from tapping Accept while the app was closed: join that call now.
  for (final p in await FlutterCallkitIncoming.activeCalls()) {
    final call = IncomingCall.fromPush(Map<String, dynamic>.from(p.extra ?? const {}));
    if (p.isAccepted && call != null) coordinator.accept(call);
  }

  runApp(ParentApp(
    session: session,
    api: api,
    coordinator: coordinator,
    openCheckout: (url) => launchUrl(url, mode: LaunchMode.inAppBrowserView),
  ));
}
