import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';
import 'package:sd_kiosk/call/call_controller.dart';
import 'package:sd_kiosk/models/dashboard.dart';

import 'fake_media.dart';
import 'fakes.dart';

const mother = Contact(id: 4, order: 1, label: 'Mother', isPrimary: true, hasApp: true);
Map<String, dynamic> start({int max = 600}) => {
  'call_id': 77,
  'room': 'r',
  'livekit_url': 'wss://lk',
  'token': 'lt',
  'max_seconds': max,
};
Map<String, dynamic> status(String s, {int secs = 0}) => {
  'id': 77,
  'status': s,
  'kind': 'audio',
  'answered_at': null,
  'ended_at': null,
  'billed_seconds': secs,
  'cost': 0,
};

void main() {
  late FakeBackend b;
  late FakeMediaSession media;
  late CallController c;
  late List<bool> rings;

  setUp(() {
    b = FakeBackend();
    media = FakeMediaSession();
    rings = [];
    c = CallController(b.student(), () => media, permissions: (_) async => true, ringback: rings.add);
    b.on('POST mobile/calls/77/hangup', null, status: 204);
  });

  int hangups() => b.requests.where((r) => r.url.path.endsWith('/hangup')).length;

  test('place connects with returned token and rings', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      c.place(mother, 'video');
      a.flushMicrotasks();
      expect(b.requests.first.body, '{"allowed_number_id":4,"kind":"video"}');
      expect(media.log, ['connect:wss://lk:lt:true']);
      expect((c.phase, c.contact!.label, c.kind, c.maxSeconds), (CallPhase.ringing, 'Mother', 'video', 600));
      c.dispose();
    });
  });

  test('remote joined connects and ticks', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      c.place(mother, 'audio');
      a.flushMicrotasks();
      expect(rings, [true]); // ringback while the parent's phone rings
      media.emit(MediaEvent.remoteJoined);
      expect(c.phase, CallPhase.connected);
      expect(rings, [true, false]);
      a.elapse(const Duration(seconds: 3));
      expect(c.elapsed, 3);
      c.dispose();
    });
  });

  test('refusal shows copy and never connects', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', {'error': 'insufficient_balance'}, status: 422);
      c.place(mother, 'audio');
      a.flushMicrotasks();
      expect((c.phase, c.message), (CallPhase.refused, 'Not enough talk time. Ask your parent to recharge.'));
      expect(media.log, isEmpty);

      b.on('POST mobile/calls', {'error': 'contact_busy'}, status: 409);
      c.place(mother, 'audio');
      a.flushMicrotasks();
      expect(c.message, 'Mother is on another call. Try again soon.');
      expect(media.log, isEmpty);
    });
  });

  test('microphone denied refuses without calling the server', () {
    fakeAsync((a) {
      c = CallController(b.student(), () => media, permissions: (_) async => false);
      c.place(mother, 'audio');
      a.flushMicrotasks();
      expect((c.phase, c.message), (CallPhase.refused, 'Allow the microphone to make calls.'));
      expect(b.requests, isEmpty);
    });
  });

  test('a permission error counts as a denial', () {
    fakeAsync((a) {
      c = CallController(b.student(), () => media, permissions: (_) async => throw StateError('busy'));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      expect((c.phase, c.message), (CallPhase.refused, 'Allow the microphone to make calls.'));
    });
  });

  test('video denial asks for microphone and camera', () {
    fakeAsync((a) {
      c = CallController(b.student(), () => media, permissions: (_) async => false);
      c.place(mother, 'video');
      a.flushMicrotasks();
      expect(c.message, 'Allow the microphone and camera to make video calls.');
    });
  });

  test('parent left: hangup posted once, status ended shows Call ended · 2:05', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      b.on('GET mobile/calls/77', status('ended', secs: 125));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      media.emit(MediaEvent.remoteJoined);
      media.emit(MediaEvent.remoteLeft);
      media.emit(MediaEvent.disconnected);
      a.flushMicrotasks();
      expect(hangups(), 1);
      expect(media.log.where((l) => l == 'disconnect'), hasLength(1));
      expect((c.phase, c.message), (CallPhase.outcome, 'Call ended · 2:05'));
    });
  });

  test('declined status shows can\'t talk copy', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      b.on('GET mobile/calls/77', status('declined'));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      media.emit(MediaEvent.disconnected);
      a.flushMicrotasks();
      expect(c.message, "Mother can't talk right now.");
    });
  });

  test('status still answered is retried, then the final one is used', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      var n = 0;
      b.routes['GET mobile/calls/77'] = (_) => jsonResponse(++n < 2 ? status('answered') : status('ended_no_balance'));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      media.emit(MediaEvent.disconnected);
      a.flushMicrotasks();
      expect(c.phase, CallPhase.ending);
      a.elapse(const Duration(seconds: 2));
      expect(c.message, 'Talk time finished.');
    });
  });

  test('a stalled network leaves the room at once and still ends within 20 s', () {
    fakeAsync((a) {
      final never = Completer<http.Response>();
      final client = MockClient((r) async {
        if (r.url.path.endsWith('/api/mobile/calls')) return jsonResponse(start(), status: 201);
        return never.future; // hangup and status never answer
      });
      c = CallController(
        StudentApi(
          ApiClient(baseUrl: Uri.parse('https://portal.test'), tokens: MemoryTokenStore('stu'), client: client),
        ),
        () => media,
        permissions: (_) async => true,
      );
      c.place(mother, 'audio');
      a.flushMicrotasks();
      media.emit(MediaEvent.remoteJoined);
      c.hangUp();
      a.flushMicrotasks();
      expect(media.log.last, 'disconnect'); // the mic leaves the room without waiting for the server
      expect(c.phase, CallPhase.ending);
      a.elapse(const Duration(seconds: 20));
      expect((c.phase, c.message), (CallPhase.outcome, 'Call ended.'));
    });
  });

  test('ring guard hangs up at 40 s', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      b.on('GET mobile/calls/77', status('missed'));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      a.elapse(const Duration(seconds: 39));
      expect(hangups(), 0);
      a.elapse(const Duration(seconds: 1));
      expect(hangups(), 1);
      expect(c.message, "Mother didn't answer.");
    });
  });

  test('one minute left when max_seconds - elapsed <= 60', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(max: 120), status: 201);
      c.place(mother, 'audio');
      a.flushMicrotasks();
      media.emit(MediaEvent.remoteJoined);
      a.elapse(const Duration(seconds: 59));
      expect(c.oneMinuteLeft, isFalse);
      a.elapse(const Duration(seconds: 1));
      expect(c.oneMinuteLeft, isTrue);
      c.dispose();
    });
  });

  test('mute and switch camera', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      c.place(mother, 'video');
      a.flushMicrotasks();
      c.toggleMute();
      expect(c.muted, isTrue);
      c.toggleMute();
      c.switchCamera();
      a.flushMicrotasks();
      expect(media.log.skip(1), ['mic:false', 'mic:true', 'switch']);
      c.dispose();
    });
  });

  test('hanging up while ringing stops the ringback', () {
    fakeAsync((a) {
      b.on('POST mobile/calls', start(), status: 201);
      b.on('GET mobile/calls/77', status('missed'));
      c.place(mother, 'audio');
      a.flushMicrotasks();
      c.hangUp();
      a.flushMicrotasks();
      expect(rings, [true, false]);
      c.dispose();
    });
  });
}
