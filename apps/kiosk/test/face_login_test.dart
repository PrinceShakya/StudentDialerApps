import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';
import 'package:sd_kiosk/face/face_store.dart';
import 'package:sd_kiosk/face/face_types.dart';
import 'package:sd_kiosk/screens/face_login_screen.dart';

import 'fake_face.dart';
import 'fakes.dart';

Map<String, dynamic> remote(int id, String code, List<double> v) => {
  'student_id': id,
  'student_code': code,
  'embedding': encodeEmbedding(l2normalize(Float32List.fromList(v))),
  'model_version': FaceModelSpec.version,
  'updated_at': 'x',
};

void main() {
  late FakeBackend b;
  late FakeSampler sampler;
  late FakeEmbedder embedder;
  late FaceStore store;
  late Directory dir;
  final logins = <String>[];
  final pins = <String?>[];
  Object? loginError;

  setUp(() async {
    b = FakeBackend();
    sampler = FakeSampler();
    embedder = FakeEmbedder([1, 0, 0]);
    logins.clear();
    pins.clear();
    loginError = null;
    dir = Directory.systemTemp.createTempSync('faces');
    store = FaceStore(File('${dir.path}/f.json'), b.device());
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> pump(WidgetTester t, List<Map<String, dynamic>> faces) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    b.on('GET device/face-embeddings', {'embeddings': faces, 'deleted': [], 'server_time': 't'});
    await t.runAsync(store.sync);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: FaceLoginScreen(
          sampler: sampler,
          embedder: embedder,
          store: store,
          login: (code) async {
            logins.add(code);
            if (loginError != null) throw loginError!;
          },
          usePin: pins.add,
        ),
      ),
    );
    await t.pump();
  }

  const nope = "We couldn't recognise you. Use your Student ID and PIN.";

  testWidgets('shows the design copy and steps', (t) async {
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
    ]);
    for (final s in [
      'Look at the camera',
      'Keep your face inside the circle, then blink slowly.',
      'Step 1 of 2 · Find your face',
      'Use Student ID and PIN instead',
      'Your face is checked on this tablet only. No photo is saved.',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    sampler.send(sample(0));
    await t.pump();
    expect(find.text('Face found'), findsOneWidget);
    expect(find.text('Step 2 of 2 · Blink'), findsOneWidget);
    await t.tap(find.text('Use Student ID and PIN instead'));
    expect(pins, [null]);
  });

  testWidgets('blink then match logs in with student code', (t) async {
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
      remote(2, '2000', [0, 1, 0]),
    ]);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(embedder.seen, ['probe']);
    expect(logins, ['1239']);
    expect(pins, isEmpty);
    expect(sampler.stops, 1);
  });

  testWidgets('no match falls back to pin', (t) async {
    embedder.out = [0, 0, 1];
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
    ]);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(logins, isEmpty);
    expect(pins, [nope]);
  });

  testWidgets('ambiguous best match falls back to pin', (t) async {
    await pump(t, [
      remote(1, '1239', [1, 0.02, 0]),
      remote(2, '1240', [1, -0.02, 0]),
    ]);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(logins, isEmpty);
    expect(pins, [nope]);
  });

  testWidgets('server refusal after match falls back to pin with copy', (t) async {
    loginError = const ApiException(422, code: 'invalid_credentials');
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
    ]);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(logins, ['1239']);
    expect(pins, [nope]);
  });

  testWidgets('network error after match falls back with network copy', (t) async {
    loginError = const ApiException(0, network: true);
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
    ]);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(pins, ['No internet connection.']);
  });

  testWidgets('no blink within 30 s goes back to pin', (t) async {
    await pump(t, [remote(1, '1239', [1, 0, 0])]);
    await t.pump(const Duration(seconds: 29));
    expect(pins, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(pins, [null]);
    expect(sampler.stops, 1);
  });

  testWidgets('three failed blinks go to pin', (t) async {
    await pump(t, [
      remote(1, '1239', [1, 0, 0]),
    ]);
    for (var i = 0; i < 3; i++) {
      final t0 = i * 10000;
      sampler.send(sample(t0));
      sampler.send(sample(t0 + 6500)); // never blinked within 6 s
      await t.pump();
    }
    expect(logins, isEmpty);
    expect(pins, [nope]);
  });
}
