import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sd_core/sd_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'api/kiosk_api.dart';
import 'app.dart';
import 'face/camera_face_sampler.dart';
import 'face/face_store.dart';
import 'face/tflite_face_embedder.dart';
import 'kiosk/kiosk_lock.dart';
import 'session/kiosk_session.dart';

const _baseUrl = String.fromEnvironment('API_BASE_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_baseUrl.isEmpty) {
    runApp(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Build with --dart-define=API_BASE_URL=https://<portal>'))),
      ),
    );
    return;
  }
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  unawaited(WakelockPlus.enable());
  final locked = await KioskLock.enable();

  final deviceTokens = SecureTokenStore(key: 'sd_device_token', phoneKey: 'sd_device_school');
  final studentTokens = MemoryTokenStore();
  ApiClient client(TokenStore t) => ApiClient(baseUrl: Uri.parse(_baseUrl), tokens: t);
  final device = DeviceApi(client(deviceTokens));
  final embedder = await TfliteFaceEmbedder.load();
  final faces = FaceStore(File('${(await getApplicationSupportDirectory()).path}/faces.json'), device);
  final session = KioskSession(
    device: device,
    student: StudentApi(client(studentTokens)),
    deviceTokens: deviceTokens,
    studentTokens: studentTokens,
    onUnlinked: () => faces.clear(),
  );

  await faces.load();
  await session.start();

  // Face data refresh: on launch, whenever the login screen comes back, and every 15 min there.
  Future<void> sync() async {
    if (embedder == null || session.stage != KioskStage.login) return;
    try {
      await faces.sync();
    } catch (_) {
      // Offline or refused: keep the cached faces; the server still checks every face login.
    }
  }

  var last = session.stage;
  session.addListener(() {
    if (session.stage == KioskStage.login && last != KioskStage.login) sync();
    last = session.stage;
  });
  Timer.periodic(const Duration(minutes: 15), (_) => sync());
  unawaited(sync());

  runApp(
    KioskApp(
      session: session,
      kioskLocked: locked,
      faces: embedder == null ? null : faces,
      newSampler: embedder == null ? null : CameraFaceSampler.new,
      embedder: embedder,
    ),
  );
}
