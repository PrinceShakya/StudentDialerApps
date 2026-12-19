import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_parent/app.dart';
import 'package:sd_parent/call/call_coordinator.dart';
import 'package:sd_parent/call/call_ui.dart';
import 'package:sd_parent/call/incoming_call.dart';
import 'package:sd_parent/session/session_controller.dart';

import 'fake_call_ui.dart';
import 'fake_media.dart';
import 'fakes.dart';

void main() {
  testWidgets('in-call screen covers the app while a call is active; error shows after', (t) async {
    final be = FakeBackend()
      ..on('GET mobile/parent/children', {'children': [childJson()]})
      ..on('POST mobile/calls/9/accept', {'room': 'r', 'livekit_url': 'wss://lk', 'token': 'jwt'})
      ..on('POST mobile/calls/9/hangup', null, status: 204)
      ..on('POST mobile/calls/10/accept', {'error': 'call_not_ringing'}, status: 410);
    final store = MemoryTokenStore('tok');
    final api = be.api(tokens: store);
    final session = SessionController(api, store);
    await session.restore();
    final ui = FakeCallUi();
    final co = CallCoordinator(api, ui, FakeMediaSession.new, permissions: (_) async => true)..start();
    await t.pumpWidget(ParentApp(session: session, api: api, coordinator: co));
    await t.pumpAndSettle();
    expect(find.text('Your children'), findsOneWidget);

    await t.runAsync(() async {
      ui.emit(const CallAccepted(IncomingCall(callId: '9', kind: 'audio', studentName: 'Aarav Sharma', schoolName: 'S')));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await t.pump();
    expect(find.byTooltip('Hang up'), findsOneWidget);

    await t.tap(find.byTooltip('Hang up'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await t.pump();
    expect(find.byTooltip('Hang up'), findsNothing);
    expect(find.text('Your children'), findsOneWidget);

    await t.runAsync(() async {
      ui.emit(const CallAccepted(IncomingCall(callId: '10', kind: 'audio', studentName: 'A', schoolName: 'S')));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('This call has already ended.'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
  });
}
