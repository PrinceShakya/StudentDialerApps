import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';
import 'package:sd_kiosk/app.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';
import 'package:sd_kiosk/face/face_store.dart';
import 'package:sd_kiosk/face/face_types.dart';
import 'package:sd_kiosk/session/kiosk_session.dart';

import 'call_controller_test.dart' show start, status;
import 'fake_face.dart';
import 'fake_media.dart';
import 'fakes.dart';

void main() {
  late FakeBackend b;
  late FakeMediaSession media;
  late KioskSession session;

  setUp(() {
    b = FakeBackend();
    media = FakeMediaSession();
  });

  Future<void> pump(WidgetTester t, {FaceStore? faces, FakeSampler? sampler}) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dev = MemoryTokenStore();
    final stu = MemoryTokenStore();
    session = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    await session.start();
    await t.pumpWidget(
      KioskApp(
        session: session,
        newMediaSession: () => media,
        callPermissions: (_) async => true,
        faces: faces,
        newSampler: sampler == null ? null : () => sampler,
        embedder: FakeEmbedder([1, 0]),
      ),
    );
    await t.pump();
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.pump();
  }

  testWidgets('setup → pin login → dashboard → call → outcome → back to login', (t) async {
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'Saraswati Public School', 'code': 'S'},
    });
    b.on('POST device/student-login', loginJson());
    b.on('GET mobile/student/dashboard', dashboardJson());
    b.on('POST mobile/calls', start(), status: 201);
    b.on('POST mobile/calls/77/hangup', null, status: 204);
    b.on('GET mobile/calls/77', status('ended', secs: 65));
    b.on('POST device/student-logout', null, status: 204);
    await pump(t);

    await t.enterText(find.byKey(const Key('email')), 'a@s.in');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.enterText(find.byKey(const Key('device_name')), 'Tab 1');
    await t.pump();
    await t.tap(find.text('Link tablet'));
    await settle(t);

    await t.enterText(find.byKey(const Key('student_id')), '1239');
    await t.enterText(find.byKey(const Key('pin')), '4321');
    await t.pump();
    await t.tap(find.text('Log in'));
    await settle(t);
    await settle(t);
    expect(find.text('Hi, Aarav'), findsOneWidget);

    await t.tap(find.text('Call').first);
    await settle(t);
    expect(find.text('Ringing…'), findsOneWidget);
    expect(media.log.single, 'connect:wss://lk:lt:false');
    media.emit(MediaEvent.remoteJoined);
    await t.pump(const Duration(seconds: 40)); // idle is paused during the call
    expect(find.text('Connected'), findsOneWidget);
    media.emit(MediaEvent.remoteLeft);
    await settle(t);
    expect(find.text('Call ended · 1:05'), findsOneWidget);

    await t.pump(const Duration(seconds: 5));
    await settle(t);
    expect(find.text('Student login'), findsOneWidget);
    expect(session.student, isNull);
    expect(b.requests.where((r) => r.url.path.endsWith('student-logout')), hasLength(1));
  });

  Future<void> toDashboard(WidgetTester t) async {
    b.on('POST device/student-login', loginJson());
    b.on('GET mobile/student/dashboard', dashboardJson());
    b.on('POST device/student-logout', null, status: 204);
    await pump(t);
    await session.register(email: 'a', password: 'p', deviceName: 'T').catchError((_) {});
  }

  testWidgets('a refused call returns to the dashboard without logging out', (t) async {
    b.on('POST device/register', {'device_token': 'dt', 'school': {'id': 3, 'name': 'S', 'code': 'S'}});
    await toDashboard(t);
    await session.loginWithPin('1239', '4321');
    await settle(t);
    b.on('POST mobile/calls', {'error': 'contact_busy'}, status: 409);
    await t.tap(find.text('Call').first);
    await settle(t);
    expect(find.text('Mother is on another call. Try again soon.'), findsOneWidget);
    await t.tap(find.text('Done'));
    await settle(t);
    expect(session.stage, KioskStage.home);
    expect(find.text('Hi, Aarav'), findsOneWidget);
    expect(b.requests.where((r) => r.url.path.endsWith('student-logout')), isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('back at the root does not leave the app', (t) async {
    await pump(t);
    final pop = await t.binding.handlePopRoute();
    expect(pop, isTrue); // handled (blocked) by the app instead of closing it
    expect(find.text('Set up this tablet'), findsOneWidget);
  });

  testWidgets('face login from the login screen, falling back to pin with the reason', (t) async {
    final dir = Directory.systemTemp.createTempSync('faces');
    addTearDown(() => dir.deleteSync(recursive: true));
    b.on('GET device/face-embeddings', {
      'embeddings': [
        {
          'student_id': 9,
          'student_code': '1239',
          'embedding': encodeEmbedding(Float32List.fromList([1, 0])),
          'model_version': FaceModelSpec.version,
          'updated_at': 'x',
        },
      ],
      'deleted': [],
      'server_time': 't',
    });
    final faces = FaceStore(File('${dir.path}/f.json'), DeviceApi(b.apiClient(MemoryTokenStore('dt'))));
    await t.runAsync(faces.sync);
    final sampler = FakeSampler();
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'S', 'code': 'S'},
    });
    await pump(t, faces: faces, sampler: sampler);
    await session.register(email: 'a', password: 'p', deviceName: 'T');
    await settle(t);

    // Server refuses the matched face: back to PIN with the reason.
    b.on('POST device/student-login', {'error': 'invalid_credentials'}, status: 422);
    await t.tap(find.text('Log in with face'));
    await settle(t);
    expect(find.text('Look at the camera'), findsOneWidget);
    sampler.blink();
    await settle(t);
    await settle(t);
    expect(find.text('Student login'), findsOneWidget);
    expect(find.text("We couldn't recognise you. Use your Student ID and PIN."), findsOneWidget);

    // Second try succeeds.
    b.on('POST device/student-login', loginJson(face: true));
    b.on('GET mobile/student/dashboard', dashboardJson(face: true));
    await t.tap(find.text('Log in with face'));
    await settle(t);
    sampler.blink(t0: 10000);
    await settle(t);
    await settle(t);
    final body = jsonDecode(b.requests.lastWhere((r) => r.url.path.endsWith('student-login')).body) as Map;
    expect(body.keys, ['face', 'embedding', 'model_version']); // the server picks the student, not the tablet
    expect(body['model_version'], FaceModelSpec.version);
    expect(find.text('Hi, Aarav'), findsOneWidget);
    expect(sampler.stops, 2);
    await t.pumpWidget(const SizedBox());
  });
}
