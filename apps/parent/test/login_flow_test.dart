import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_parent/app.dart';
import 'package:sd_parent/session/session_controller.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  late SessionController session;

  Future<void> pump(WidgetTester t) async {
    final store = MemoryTokenStore();
    final api = be.api(tokens: store);
    session = SessionController(api, store);
    await session.restore();
    await t.pumpWidget(ParentApp(session: session, api: api));
    await t.pump();
  }

  ElevatedButton button(WidgetTester t, String label) =>
      t.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label));

  setUp(() => be = FakeBackend());

  testWidgets('send otp disabled until 10 digits', (t) async {
    await pump(t);
    expect(find.text('Welcome, parent'), findsOneWidget);
    expect(button(t, 'Send OTP').onPressed, isNull);
    await t.enterText(find.byKey(const Key('phone')), '98765');
    await t.pump();
    expect(button(t, 'Send OTP').onPressed, isNull);
    await t.enterText(find.byKey(const Key('phone')), '9876543210');
    await t.pump();
    expect(button(t, 'Send OTP').onPressed, isNotNull);
  });

  testWidgets('not_registered shows error copy', (t) async {
    be.on('POST mobile/parent/otp', {'error': 'not_registered'}, status: 404);
    await pump(t);
    await t.enterText(find.byKey(const Key('phone')), '9876543210');
    await t.pump();
    await t.tap(find.text('Send OTP'));
    await t.pumpAndSettle();
    expect(find.text("This number isn't registered with any school. Contact your school office."), findsOneWidget);
  });

  Future<void> toOtp(WidgetTester t) async {
    be.on('POST mobile/parent/otp', null, status: 204);
    await pump(t);
    await t.enterText(find.byKey(const Key('phone')), '9876543210');
    await t.pump();
    await t.tap(find.text('Send OTP'));
    await t.pump();
    await t.pump();
  }

  testWidgets('otp screen masks phone and disables resend for 30s', (t) async {
    await toOtp(t);
    expect(find.text('Verify your number'), findsOneWidget);
    expect(find.textContaining('+91 ••••• ••210'), findsOneWidget);
    expect(find.text('Resend code in 00:30'), findsOneWidget);
    await t.pump(const Duration(seconds: 30));
    expect(find.widgetWithText(TextButton, 'Resend code'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'Resend code'));
    await t.pump();
    await t.pump();
    expect(be.requests.where((r) => r.url.path.endsWith('/otp')).length, 2);
    expect(find.text('Resend code in 00:30'), findsOneWidget);
    await t.pump(const Duration(seconds: 31));
  });

  testWidgets('wrong otp shows invalid_otp copy', (t) async {
    await toOtp(t);
    be.on('POST mobile/parent/otp/verify', {'error': 'invalid_otp'}, status: 422);
    await t.enterText(find.byKey(const Key('otp')), '000000');
    await t.pump();
    await t.tap(find.text('Verify and continue'));
    await t.pump();
    await t.pump();
    expect(find.text("That code didn't work. Check it or request a new one."), findsOneWidget);
    expect(session.signedIn, isFalse);
    await t.pump(const Duration(seconds: 31));
  });

  testWidgets('change number returns to login', (t) async {
    await toOtp(t);
    await t.tap(find.text('Change number'));
    await t.pump();
    expect(find.text('Welcome, parent'), findsOneWidget);
    await t.pump(const Duration(seconds: 31));
  });
}
