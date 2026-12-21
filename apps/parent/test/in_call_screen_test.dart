import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/call/call_coordinator.dart';
import 'package:sd_parent/call/call_ui.dart';
import 'package:sd_parent/call/incoming_call.dart';
import 'package:sd_parent/screens/in_call_screen.dart';

import 'fake_call_ui.dart';
import 'fake_media.dart';
import 'fakes.dart';

void main() {
  testWidgets('in-call screen shows timer and hang up', (t) async {
    final be = FakeBackend()
      ..on('POST mobile/calls/9/accept', {'room': 'r', 'livekit_url': 'wss://lk', 'token': 'jwt'})
      ..on('POST mobile/calls/9/hangup', null, status: 204);
    final ui = FakeCallUi();
    final co = CallCoordinator(be.api(), ui, FakeMediaSession.new, permissions: (_) async => true)..start();
    await t.runAsync(() async {
      ui.emit(const CallAccepted(IncomingCall(callId: '9', kind: 'audio', studentName: 'Aarav Sharma', schoolName: 'Saraswati Public School')));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await t.pumpWidget(MaterialApp(home: InCallScreen(coordinator: co)));
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Saraswati Public School · Audio call'), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    await t.pump(const Duration(seconds: 65));
    expect(find.text('1:05'), findsOneWidget);
    expect(find.byTooltip('Switch camera'), findsNothing);
    await t.tap(find.byTooltip('Hang up'));
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    expect(co.active, isNull);
  });

  testWidgets('Back and the minimise button minimise instead of ending the call', (t) async {
    final be = FakeBackend()..on('POST mobile/calls/9/accept', {'room': 'r', 'livekit_url': 'wss://lk', 'token': 'jwt'});
    final ui = FakeCallUi();
    final co = CallCoordinator(be.api(), ui, FakeMediaSession.new, permissions: (_) async => true)..start();
    await t.runAsync(() async {
      ui.emit(const CallAccepted(IncomingCall(callId: '9', kind: 'audio', studentName: 'Aarav Sharma', schoolName: 'Saraswati Public School')));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    var minimised = 0;
    await t.pumpWidget(MaterialApp(home: InCallScreen(coordinator: co, onMinimize: () => minimised++)));
    await t.tap(find.byTooltip('Minimise'));
    await t.binding.handlePopRoute(); // system Back
    await t.pump();
    expect(minimised, 2);
    expect(co.active, isNotNull);
    expect(find.text('Aarav Sharma'), findsOneWidget);

    // Without a minimise action (iOS) there is no button
    await t.pumpWidget(MaterialApp(home: InCallScreen(coordinator: co)));
    expect(find.byTooltip('Minimise'), findsNothing);
  });
}
