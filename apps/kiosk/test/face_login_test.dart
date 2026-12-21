import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';
import 'package:sd_kiosk/screens/face_login_screen.dart';

import 'fake_face.dart';


void main() {
  late FakeSampler sampler;
  late FakeEmbedder embedder;
  final logins = <String>[];
  final pins = <String?>[];
  Object? loginError;

  setUp(() async {
    sampler = FakeSampler();
    embedder = FakeEmbedder([1, 0, 0]);
    logins.clear();
    pins.clear();
    loginError = null;
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: FaceLoginScreen(
          sampler: sampler,
          embedder: embedder,
          login: (probe) async {
            logins.add(probe);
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
    await pump(t);
    for (final s in [
      'Look at the camera',
      'Keep your face inside the circle, then blink slowly.',
      'Step 1 of 2 · Find your face',
      'Use Student ID and PIN instead',
      'No photo is saved, only a face code your school checks.',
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

  testWidgets('blink sends the normalised probe to the server', (t) async {
    embedder.out = [2, 0, 0];
    await pump(t);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(embedder.seen, ['probe']);
    expect(logins, [encodeEmbedding(Float32List.fromList([1, 0, 0]))]);
    expect(pins, isEmpty);
    expect(sampler.stops, 1);
  });

  testWidgets('server refusal falls back to pin with copy', (t) async {
    loginError = const ApiException(422, code: 'invalid_credentials');
    await pump(t);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(logins, hasLength(1));
    expect(pins, [nope]);
  });

  testWidgets('network error falls back with network copy', (t) async {
    loginError = const ApiException(0, network: true);
    await pump(t);
    sampler.blink();
    await t.pump();
    await t.pump();
    expect(pins, ['No internet connection.']);
  });

  testWidgets('no blink within 30 s goes back to pin', (t) async {
    await pump(t);
    await t.pump(const Duration(seconds: 29));
    expect(pins, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(pins, [null]);
    expect(sampler.stops, 1);
  });

  testWidgets('three failed blinks go to pin', (t) async {
    await pump(t);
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
