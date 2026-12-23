import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:sd_core/sd_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api/parent_api.dart';
import 'app.dart';
import 'call/background_call_events.dart';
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
  await FlutterCallkitIncoming.onBackgroundMessage(callkitBackgroundHandler);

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
    voipTokenChanges: ui.voipTokenChanges,
  );
  final session = SessionController(api, tokens, push: push);
  final coordinator = CallCoordinator(api, ui, LiveKitMediaSession.new)..start();
  listenForegroundPushes(ui, () => coordinator.activeCallId);

  // Android: the in-call screen may show over the lock screen and keeps the screen awake;
  // the rest of the app may not.
  if (Platform.isAndroid) {
    const lock = MethodChannel('sd/lockscreen');
    String? inCall; // call kind while a call is up
    coordinator.addListener(() {
      final now = coordinator.active?.kind;
      if (now != inCall) lock.invokeMethod<void>('setInCall', inCall = now);
    });
  }

  var asked = false;
  Future<void> askPermissions() async {
    if (!session.signedIn || asked) return;
    asked = true;
    // One request at a time: permission_handler and the call plugin throw if prompts overlap.
    // Mic and camera are asked up front so the first call isn't answered into a prompt.
    try {
      await messaging.requestPermission();
      if (Platform.isAndroid) {
        await FlutterCallkitIncoming.requestNotificationPermission({
          'title': 'Notifications',
          'rationaleMessagePermission': 'Allow notifications so calls from your child ring on this phone.',
          'postNotificationMessageRequired': 'Allow notifications in Settings so calls can ring.',
        });
        if (!await FlutterCallkitIncoming.canUseFullScreenIntent()) {
          await FlutterCallkitIncoming.requestFullIntentPermission();
        }
      }
      await requestCallPermissions(true);
    } catch (_) {
      // Checked again when a call is accepted.
    }
  }

  await session.restore();

  // Join any call the user accepted in the native call UI. Needed on cold start (app was
  // closed) and on resume: when the ring came in the background, the plugin delivers its
  // Accept event to the background isolate, so the main isolate's listener never sees it.
  // coordinator.accept ignores repeats, so the event and this check may both fire.
  Future<bool> joinAcceptedCalls() async {
    var answering = false;
    for (final p in await FlutterCallkitIncoming.activeCalls()) {
      final call = IncomingCall.fromPush(Map<String, dynamic>.from(p.extra ?? const {}));
      if (p.isAccepted && call != null) {
        answering = true;
        coordinator.accept(call);
      }
    }
    return answering;
  }

  // Leave the up-front prompts for later when answering, so they don't collide with the
  // accept's mic check.
  final answering = await joinAcceptedCalls();
  AppLifecycleListener(onResume: joinAcceptedCalls);
  session.addListener(askPermissions);
  if (!answering) askPermissions();

  runApp(ParentApp(
    session: session,
    api: api,
    coordinator: coordinator,
    openCheckout: (url) => launchUrl(url, mode: LaunchMode.inAppBrowserView),
    recharge: !Platform.isIOS,
  ));
}
