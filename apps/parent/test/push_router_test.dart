import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/call/incoming_call.dart';
import 'package:sd_parent/call/push_router.dart';

import 'fake_call_ui.dart';

const ring = {
  'type': 'incoming_call',
  'call_id': '42',
  'kind': 'video',
  'student_name': 'Aarav Sharma',
  'school_name': 'Saraswati Public School',
};

void main() {
  late FakeCallUi ui;
  setUp(() => ui = FakeCallUi());

  test('incoming push shows call ui', () async {
    await routePush(Map.of(ring), ui);
    expect(ui.log, ['show:42']);
    final c = ui.shown.single;
    expect([c.kind, c.studentName, c.schoolName], ['video', 'Aarav Sharma', 'Saraswati Public School']);
  });

  test('malformed incoming push ignored', () async {
    await routePush(Map.of(ring)..remove('call_id'), ui);
    await routePush({'type': 'something_else', 'call_id': '1'}, ui);
    expect(IncomingCall.fromPush({...ring, 'type': 'call_cancelled'}), isNull);
    expect(ui.log, isEmpty);
  });

  test('cancel ends ringing call', () async {
    await routePush({'type': 'call_cancelled', 'call_id': '42', 'reason': 'hung_up'}, ui);
    expect(ui.log, ['end:42']);
  });

  test('missed cancel shows missed notification', () async {
    await routePush({'type': 'call_cancelled', 'call_id': '42', 'reason': 'missed'}, ui);
    expect(ui.log, ['end:42', 'missed:42']);
  });

  test('cancel for active call ignored', () async {
    await routePush({'type': 'call_cancelled', 'call_id': '42', 'reason': 'hung_up'}, ui, activeCallId: '42');
    expect(ui.log, isEmpty);
  });
}
