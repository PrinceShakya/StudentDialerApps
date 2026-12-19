import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/call/background_call_events.dart';
import 'package:sd_parent/call/callkit_call_ui.dart';
import 'package:sd_parent/call/incoming_call.dart';

import 'fakes.dart';

void main() {
  const ring = IncomingCall(callId: '9', kind: 'audio', studentName: 'A', schoolName: 'S');

  test('decline tapped while the app is closed posts decline', () async {
    final be = FakeBackend()..on('POST mobile/calls/9/decline', null, status: 204);
    await handleBackgroundCallEvent(CallEventActionCallDecline(CallkitCallUi.params(ring)), be.api());
    expect(be.last.url.path, '/api/mobile/calls/9/decline');
  });

  test('other background events send nothing', () async {
    final be = FakeBackend();
    await handleBackgroundCallEvent(CallEventActionCallAccept(CallkitCallUi.params(ring)), be.api());
    await handleBackgroundCallEvent(const CallEventActionCallTimeout('x'), be.api());
    expect(be.requests, isEmpty);
  });

  test('decline failure is swallowed', () async {
    final be = FakeBackend()..on('POST mobile/calls/9/decline', {'error': 'call_not_ringing'}, status: 410);
    await handleBackgroundCallEvent(CallEventActionCallDecline(CallkitCallUi.params(ring)), be.api());
  });
}
