import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';
import 'package:sd_kiosk/face/face_types.dart';
import 'package:sd_kiosk/screens/face_enroll_screen.dart';

import 'fake_face.dart';
import 'fakes.dart';

void main() {
  late FakeBackend b;
  late FakeSampler sampler;
  late FakeEmbedder embedder;
  var done = 0;

  setUp(() {
    b = FakeBackend();
    sampler = FakeSampler();
    embedder = FakeEmbedder([1, 0]);
    done = 0;
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: FaceEnrollScreen(sampler: sampler, embedder: embedder, api: b.student(), onDone: () => done++),
      ),
    );
    await t.pump();
  }

  Future<void> feed(WidgetTester t, List<int> times, {int faces = 1}) async {
    for (final ms in times) {
      sampler.send(sample(ms, faces: faces), 'f$ms');
      await t.pump();
    }
  }

  testWidgets('takes five single-face frames spaced 300 ms and uploads the averaged embedding', (t) async {
    b.on('POST device/student-face', {'ok': true}, status: 201);
    embedder.queue.addAll([
      [1, 0],
      [0, 1],
      [1, 1],
      [2, 0],
      [0, 2],
    ]);
    await pump(t);
    expect(find.text('Turn on face login'), findsOneWidget);
    expect(find.text("Look at the camera. We'll take 5 quick pictures to learn your face."), findsOneWidget);
    expect(find.text('Your face is checked on this tablet only. No photo is saved.'), findsOneWidget);
    expect(find.text('0 of 5'), findsOneWidget);
    await feed(t, [0, 100, 300, 600]);
    expect(find.text('3 of 5'), findsOneWidget);
    expect(embedder.seen, ['f0', 'f300', 'f600']);
    await feed(t, [900, 1200, 1500]);
    await t.pump();
    expect(embedder.seen, hasLength(5));

    final body = jsonDecode(b.last.body) as Map<String, dynamic>;
    expect(body['model_version'], FaceModelSpec.version);
    final got = decodeEmbedding(body['embedding'] as String);
    final want = average([
      for (final v in [
        [1.0, 0.0],
        [0.0, 1.0],
        [1.0, 1.0],
        [2.0, 0.0],
        [0.0, 2.0],
      ])
        Float32List.fromList(v),
    ]);
    for (var i = 0; i < want.length; i++) {
      expect(got[i], closeTo(want[i], 1e-6));
    }
    expect(sampler.stops, 1);
    expect(find.text('Face login is on. Next time, just look at the camera.'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(done, 1);
  });

  testWidgets('frames with two faces are skipped', (t) async {
    await pump(t);
    await feed(t, [0, 300, 600], faces: 2);
    sampler.send(sample(900, eyes: 0.1));
    sampler.send(sample(1200, inCircle: false));
    await t.pump();
    expect(embedder.seen, isEmpty);
    expect(find.text('0 of 5'), findsOneWidget);
  });

  testWidgets('upload error shows copy and allows retry', (t) async {
    b.on('POST device/student-face', {'message': 'x'}, status: 500);
    await pump(t);
    await feed(t, [0, 300, 600, 900, 1200]);
    await t.pump();
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(sampler.starts, 1);
    b.on('POST device/student-face', {'ok': true}, status: 201);
    await t.tap(find.text('Try again'));
    await t.pump();
    expect(sampler.starts, 2);
    expect(find.text('0 of 5'), findsOneWidget);
    await feed(t, [2000, 2300, 2600, 2900, 3200]);
    await t.pump();
    expect(find.text('Face login is on. Next time, just look at the camera.'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('cancel leaves without uploading', (t) async {
    await pump(t);
    await t.tap(find.text('Cancel'));
    expect(done, 1);
    expect(b.requests, isEmpty);
  });
}
