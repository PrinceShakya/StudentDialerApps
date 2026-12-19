import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../call/callkit_call_ui.dart';
import '../call/push_router.dart';

/// Runs in a background isolate when the app is closed (Android data push, iOS cancel alert).
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage m) async {
  await Firebase.initializeApp();
  await routePush(m.data, CallkitCallUi());
}

/// Foreground pushes. [activeCallId] lets a cancel for the connected call be ignored.
void listenForegroundPushes(CallkitCallUi ui, ValueGetter<String?> activeCallId) {
  FirebaseMessaging.onMessage.listen((m) => routePush(m.data, ui, activeCallId: activeCallId()));
}
