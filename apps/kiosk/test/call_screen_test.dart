import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/call/call_controller.dart';
import 'package:sd_kiosk/models/dashboard.dart';
import 'package:sd_kiosk/screens/call_screen.dart';

import 'call_controller_test.dart' show mother, start, status;
import 'fake_media.dart';
import 'fakes.dart';

void main() {
  late FakeBackend b;
  late FakeMediaSession media;
  late CallController c;
  var done = 0;

  setUp(() {
    b = FakeBackend();
    media = FakeMediaSession();
    c = CallController(b.student(), () => media, permissions: (_) async => true);
    done = 0;
    b.on('POST mobile/calls', start(), status: 201);
    b.on('POST mobile/calls/77/hangup', null, status: 204);
  });

  Future<void> pump(WidgetTester t, Contact who, String kind, {VoidCallback? onAnotherCall}) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: CallScreen(controller: c, onDone: () => done++, onAnotherCall: onAnotherCall),
      ),
    );
    c.place(who, kind);
    await t.pump();
    await t.pump();
  }

  testWidgets('ringing then connected with timer and hang up', (t) async {
    await pump(t, mother, 'audio');
    expect(find.text('Calling Mother…'), findsOneWidget);
    expect(find.text('Ringing…'), findsOneWidget);
    media.emit(MediaEvent.remoteJoined);
    await t.pump(const Duration(seconds: 5));
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
    b.on('GET mobile/calls/77', status('ended', secs: 5));
    await t.tap(find.text('Hang up'));
    await t.pump();
    await t.pump();
    expect(find.text('Call ended · 0:05'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('ending shows Ending call… instead of Calling', (t) async {
    b.on('GET mobile/calls/77', {'message': 'x'}, status: 500);
    await pump(t, mother, 'audio');
    media.emit(MediaEvent.remoteJoined);
    await t.pump();
    media.emit(MediaEvent.disconnected);
    await t.pump();
    await t.pump();
    expect(c.phase, CallPhase.ending);
    expect(find.text('Ending call…'), findsOneWidget);
    expect(find.text('Calling Mother…'), findsNothing);
    await t.pump(const Duration(seconds: 10));
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('outcome logs out after 5 s', (t) async {
    b.on('GET mobile/calls/77', status('missed'));
    await pump(t, mother, 'audio');
    media.emit(MediaEvent.disconnected);
    await t.pump();
    await t.pump();
    expect(find.text("Mother didn't answer."), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(done, 0);
    await t.pump(const Duration(seconds: 1));
    expect(done, 1);
    await t.pump(const Duration(seconds: 10));
    expect(done, 1);
  });

  testWidgets('make another call leaves without logging out', (t) async {
    b.on('GET mobile/calls/77', status('missed'));
    var another = 0;
    await pump(t, mother, 'audio', onAnotherCall: () => another++);
    media.emit(MediaEvent.disconnected);
    await t.pump();
    await t.pump();
    await t.tap(find.text('Make another call'));
    await t.pump(const Duration(seconds: 6)); // the auto-close no longer fires
    expect((another, done), (1, 0));
  });

  testWidgets('done button logs out immediately', (t) async {
    b.on('POST mobile/calls', {'error': 'outside_calling_hours'}, status: 422);
    await pump(t, mother, 'audio');
    expect(find.text('You can call only during calling hours.'), findsOneWidget);
    await t.tap(find.text('Done'));
    expect(done, 1);
    await t.pump(const Duration(seconds: 6));
    expect(done, 1);
  });

  testWidgets('disconnect without status shows generic end and still logs out', (t) async {
    b.on('GET mobile/calls/77', {'message': 'x'}, status: 500);
    await pump(t, mother, 'audio');
    media.emit(MediaEvent.remoteJoined);
    media.emit(MediaEvent.disconnected);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(b.requests.where((r) => r.method == 'GET'), hasLength(3));
    expect(find.text('Call ended.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    expect(done, 1);
  });

  testWidgets('one minute left banner', (t) async {
    b.on('POST mobile/calls', start(max: 60), status: 201);
    await pump(t, mother, 'audio');
    expect(find.text('1 minute left'), findsNothing);
    media.emit(MediaEvent.remoteJoined);
    await t.pump();
    expect(find.text('1 minute left'), findsOneWidget);
    c.dispose();
  });

  testWidgets('volume buttons, no camera switch', (t) async {
    await pump(t, mother, 'audio');
    expect(find.text('Quieter'), findsOneWidget);
    expect(find.text('Louder'), findsOneWidget);
    expect(find.text('Mute'), findsOneWidget);
    await t.tap(find.text('Mute'));
    await t.pump();
    expect(find.text('Unmute'), findsOneWidget);
    c.dispose();

    c = CallController(b.student(), () => media, permissions: (_) async => true);
    await t.pumpWidget(const SizedBox());
    await pump(t, mother, 'video');
    expect(find.text('Louder'), findsOneWidget);
    expect(find.text('Switch camera'), findsNothing);
    c.dispose();
  });
}
