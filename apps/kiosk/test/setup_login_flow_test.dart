import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';
import 'package:sd_kiosk/app.dart';
import 'package:sd_kiosk/session/kiosk_session.dart';

import 'fakes.dart';

void main() {
  late FakeBackend b;
  late KioskSession session;

  Future<void> pump(WidgetTester t, {String? deviceToken, String? school}) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dev = MemoryTokenStore(deviceToken);
    if (school != null) await dev.writePhone(school);
    final stu = MemoryTokenStore();
    session = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    await session.start();
    await t.pumpWidget(KioskApp(session: session));
    await t.pump();
  }

  ElevatedButton button(WidgetTester t, String label) =>
      t.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label));

  setUp(() => b = FakeBackend());

  testWidgets('link tablet disabled until email password and name filled', (t) async {
    await pump(t);
    expect(find.text('Set up this tablet'), findsOneWidget);
    expect(find.text('A school admin signs in once to link this tablet to the school.'), findsOneWidget);
    expect(button(t, 'Link tablet').onPressed, isNull);
    await t.enterText(find.byKey(const Key('email')), 'a@s.in');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.pump();
    expect(button(t, 'Link tablet').onPressed, isNull);
    await t.enterText(find.byKey(const Key('device_name')), 'Tab 1');
    await t.pump();
    expect(button(t, 'Link tablet').onPressed, isNotNull);
  });

  Future<void> fillSetup(WidgetTester t, {String school = ''}) async {
    await t.enterText(find.byKey(const Key('email')), 'a@s.in');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.enterText(find.byKey(const Key('device_name')), 'Tab 1');
    await t.enterText(find.byKey(const Key('school_id')), school);
    await t.pump();
    await t.tap(find.text('Link tablet'));
    await t.pump();
    await t.pump();
  }

  testWidgets('invalid device credentials show copy', (t) async {
    b.on('POST device/register', {'error': 'invalid_credentials'}, status: 401);
    await pump(t);
    await fillSetup(t);
    expect(find.text("Email or password is wrong, or this account can't set up tablets."), findsOneWidget);
  });

  testWidgets('school id is sent and linking goes to login with school name', (t) async {
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'Saraswati Public School', 'code': 'S'},
    });
    await pump(t);
    await fillSetup(t, school: '3');
    expect(b.lastBody['school_id'], 3);
    expect(find.text('Student login'), findsOneWidget);
    expect(find.text('Saraswati Public School'), findsOneWidget);
  });

  testWidgets('login shows school name from registration', (t) async {
    await pump(t, deviceToken: 'dt', school: 'Saraswati Public School');
    expect(find.text('Saraswati Public School'), findsOneWidget);
    for (final s in [
      'Student login',
      'Enter your Student ID and PIN to call home.',
      'Log in',
      'or',
      'Log in with face',
      'Face login works after you turn it on from your home screen.',
      'Need help? Contact your school office.',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('pin field obscured, digits only, max 6', (t) async {
    await pump(t, deviceToken: 'dt', school: 'S');
    final pin = find.byKey(const Key('pin'));
    expect(t.widget<TextField>(pin).obscureText, isTrue);
    await t.enterText(pin, '12a3456789');
    expect(t.widget<TextField>(pin).controller!.text, '123456');
  });

  testWidgets('log in needs student id and a 4+ digit pin', (t) async {
    await pump(t, deviceToken: 'dt', school: 'S');
    expect(button(t, 'Log in').onPressed, isNull);
    await t.enterText(find.byKey(const Key('student_id')), '1239');
    await t.enterText(find.byKey(const Key('pin')), '123');
    await t.pump();
    expect(button(t, 'Log in').onPressed, isNull);
    await t.enterText(find.byKey(const Key('pin')), '1234');
    await t.pump();
    expect(button(t, 'Log in').onPressed, isNotNull);
  });

  testWidgets('wrong pin shows Student ID or PIN is wrong.', (t) async {
    b.on('POST device/student-login', {'error': 'invalid_credentials'}, status: 422);
    await pump(t, deviceToken: 'dt', school: 'S');
    await t.enterText(find.byKey(const Key('student_id')), '1239');
    await t.enterText(find.byKey(const Key('pin')), '0000');
    await t.pump();
    await t.tap(find.text('Log in'));
    await t.pump();
    await t.pump();
    expect(find.text('Student ID or PIN is wrong.'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('pin'))).controller!.text, isEmpty);
  });

  testWidgets('right pin leaves the login screen', (t) async {
    b.on('POST device/student-login', loginJson());
    await pump(t, deviceToken: 'dt', school: 'S');
    await t.enterText(find.byKey(const Key('student_id')), '1239');
    await t.enterText(find.byKey(const Key('pin')), '4321');
    await t.pump();
    await t.tap(find.text('Log in'));
    await t.pump();
    await t.pump();
    expect(session.stage, KioskStage.home);
    expect(find.text('Student login'), findsNothing);
  });

  testWidgets('face button disabled without faces', (t) async {
    await pump(t, deviceToken: 'dt', school: 'S');
    expect(t.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Log in with face')).onPressed, isNull);
  });
}
