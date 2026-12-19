import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart' show MediaEvent;
import 'package:sd_parent/call/call_coordinator.dart';
import 'package:sd_parent/call/call_ui.dart';
import 'package:sd_parent/call/incoming_call.dart';
import 'package:sd_parent/call/push_router.dart';

import 'fake_call_ui.dart';
import 'fake_media.dart';
import 'fakes.dart';

const call = IncomingCall(callId: '9', kind: 'video', studentName: 'Aarav Sharma', schoolName: 'Saraswati Public School');

void main() {
  late FakeBackend be;
  late FakeCallUi ui;
  late FakeMediaSession media;
  late CallCoordinator co;
  var allowed = true;

  setUp(() {
    be = FakeBackend();
    ui = FakeCallUi();
    media = FakeMediaSession();
    allowed = true;
    co = CallCoordinator(be.api(), ui, () => media, permissions: (video) async => allowed)..start();
    be.on('POST mobile/calls/9/accept', {'room': 'call-1', 'livekit_url': 'wss://lk', 'token': 'jwt'});
    be.on('POST mobile/calls/9/hangup', null, status: 204);
    be.on('POST mobile/calls/9/decline', null, status: 204);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('accept connects with returned token', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    expect(media.log, ['connect:wss://lk:jwt:true']);
    expect(co.active?.callId, '9');
    expect(co.active?.studentName, 'Aarav Sharma');
    expect(co.activeCallId, '9');
  });

  test('accept after 410 ends call ui and never connects', () async {
    be.on('POST mobile/calls/9/accept', {'error': 'call_not_ringing'}, status: 410);
    ui.emit(const CallAccepted(call));
    await settle();
    expect(ui.log, ['end:9']);
    expect(media.log, isEmpty);
    expect(co.active, isNull);
    expect(co.lastError, 'This call has already ended.');
  });

  test('decline posts decline', () async {
    ui.emit(const CallDeclined('9'));
    await settle();
    expect(be.last.url.path, '/api/mobile/calls/9/decline');
  });

  test('decline failure is swallowed', () async {
    be.on('POST mobile/calls/9/decline', {'error': 'call_not_ringing'}, status: 410);
    ui.emit(const CallDeclined('9'));
    await settle();
    expect(co.lastError, isNull);
  });

  test('hangup posts hangup, disconnects and ends ui', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    await co.hangup();
    expect(be.last.url.path, '/api/mobile/calls/9/hangup');
    expect(media.log.last, 'disconnect');
    expect(ui.log, ['end:9']);
    expect(co.active, isNull);
  });

  test('remote left ends call once', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    media.emit(MediaEvent.remoteLeft);
    media.emit(MediaEvent.disconnected);
    await settle();
    await settle();
    expect(be.requests.where((r) => r.url.path.endsWith('/hangup')).length, 1);
    expect(ui.log, ['end:9']);
    expect(co.active, isNull);
  });

  test('ended from system ui hangs up', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    ui.emit(const CallEnded('9'));
    await settle();
    expect(be.requests.where((r) => r.url.path.endsWith('/hangup')).length, 1);
    expect(co.active, isNull);
  });

  test('cancel during active call is ignored', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    await routePush({'type': 'call_cancelled', 'call_id': '9', 'reason': 'hung_up'}, ui, activeCallId: co.activeCallId);
    expect(ui.log, isEmpty);
    expect(co.active, isNotNull);
  });

  test('mic permission denied hangs up', () async {
    allowed = false;
    ui.emit(const CallAccepted(call));
    await settle();
    expect(be.last.url.path, '/api/mobile/calls/9/hangup');
    expect(ui.log, ['end:9']);
    expect(media.log, isEmpty);
    expect(co.lastError, 'Allow microphone access to take calls.');
  });

  test('toggles drive the session', () async {
    ui.emit(const CallAccepted(call));
    await settle();
    await co.toggleMute();
    await co.toggleSpeaker();
    await co.toggleCamera();
    expect(media.log.sublist(1), ['mic:false', 'speaker:true', 'camera:false']);
    expect([co.active!.muted, co.active!.speaker, co.active!.cameraOn], [true, true, false]);
  });

  test('api error on accept ends ui with copy', () async {
    be.on('POST mobile/calls/9/accept', {'message': 'x'}, status: 500);
    ui.emit(const CallAccepted(call));
    await settle();
    expect(ui.log, ['end:9']);
    expect(co.lastError, isA<String>());
  });

  test('duplicate accept for the same call joins once', () async {
    await Future.wait([co.accept(call), co.accept(call)]);
    expect(be.requests.where((r) => r.url.path.endsWith('/accept')).length, 1);
    expect(media.log, ['connect:wss://lk:jwt:true']);
    expect(ui.log, isEmpty);
  });

  test('permission check that throws hangs up with copy', () async {
    final co2 = CallCoordinator(be.api(), ui, () => media, permissions: (_) async => throw StateError('busy'));
    await co2.accept(call);
    expect(be.last.url.path, '/api/mobile/calls/9/hangup');
    expect(ui.log, ['end:9']);
    expect(media.log, isEmpty);
    expect(co2.lastError, 'Allow microphone access to take calls.');
  });
}
