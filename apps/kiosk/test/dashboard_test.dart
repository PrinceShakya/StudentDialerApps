import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';
import 'package:sd_kiosk/models/dashboard.dart';
import 'package:sd_kiosk/screens/dashboard_screen.dart';
import 'package:sd_kiosk/screens/home_shell.dart';
import 'package:sd_kiosk/session/idle_timer.dart';
import 'package:sd_kiosk/session/kiosk_session.dart';

import 'fakes.dart';

void main() {
  late FakeBackend b;
  final calls = <(String, String)>[];
  var enrolls = 0;

  setUp(() {
    b = FakeBackend();
    calls.clear();
    enrolls = 0;
  });

  void tablet(WidgetTester t) {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  Future<void> pumpDash(WidgetTester t, Map<String, dynamic> json) async {
    tablet(t);
    b.on('GET mobile/student/dashboard', json);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: Scaffold(
          body: DashboardScreen(
            api: b.student(),
            onCall: (c, kind) => calls.add((c.label, kind)),
            onEnrollFace: () => enrolls++,
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('renders greeting, class, talk time, balance and calling hours', (t) async {
    await pumpDash(t, dashboardJson());
    for (final s in [
      'Hi, Aarav',
      'Std. IX-A · ID 1239',
      'Calling hours 4:00 – 7:00 PM',
      'Talk time left',
      '42',
      'min',
      '₹ 125.50',
      'Video uses 2 minutes per minute',
      'Who do you want to call?',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('5'), findsOneWidget); // contact count badge
  });

  testWidgets('no windows shows No calling hours today', (t) async {
    await pumpDash(t, dashboardJson(hours: []));
    expect(find.text('No calling hours today'), findsOneWidget);
  });

  test('formatWindows joins two windows', () {
    expect(formatWindows(const [CallingWindow('16:00', '19:00')]), '4:00 – 7:00 PM');
    expect(
      formatWindows(const [CallingWindow('09:30', '10:00'), CallingWindow('16:00', '19:00')]),
      '9:30 – 10:00 AM, 4:00 – 7:00 PM',
    );
    expect(formatWindows(const [CallingWindow('11:00', '13:00')]), '11:00 AM – 1:00 PM');
  });

  testWidgets('contact without app is greyed with no call buttons', (t) async {
    await pumpDash(t, dashboardJson());
    expect(find.text('Not on the app yet'), findsOneWidget);
    final uncle = find.ancestor(of: find.text('Uncle'), matching: find.byType(ContactRow));
    expect(find.descendant(of: uncle, matching: find.text('Call')), findsNothing);
    expect(find.descendant(of: uncle, matching: find.text('Video')), findsNothing);
    expect(t.widget<Opacity>(find.descendant(of: uncle, matching: find.byType(Opacity)).first).opacity, 0.5);
    expect(find.text('Call'), findsNWidgets(4));
  });

  testWidgets('primary badge on order 1-2', (t) async {
    await pumpDash(t, dashboardJson());
    expect(find.text('Primary'), findsNWidgets(2));
    final father = find.ancestor(of: find.text('Father'), matching: find.byType(ContactRow));
    expect(find.descendant(of: father, matching: find.text('Primary')), findsOneWidget);
  });

  testWidgets('tapping Video calls onCall with video', (t) async {
    await pumpDash(t, dashboardJson());
    final mother = find.ancestor(of: find.text('Mother'), matching: find.byType(ContactRow));
    await t.tap(find.descendant(of: mother, matching: find.text('Video')));
    await t.tap(find.descendant(of: mother, matching: find.text('Call')));
    expect(calls, [('Mother', 'video'), ('Mother', 'audio')]);
  });

  testWidgets('last call shows Video · date and 2 min 17 sec', (t) async {
    final at = DateTime(2026, 12, 18, 15, 38);
    await pumpDash(
      t,
      dashboardJson(
        lastCall: {'label': 'Father', 'kind': 'video', 'at': at.toUtc().toIso8601String(), 'billed_seconds': 137},
      ),
    );
    expect(find.text('Last call'), findsOneWidget);
    expect(find.text('Video · 18 Dec, 3:38 PM'), findsOneWidget);
    expect(find.text('2 min 17 sec'), findsOneWidget);
  });

  testWidgets('face card shows Turn on, or Face login is on / Turn off', (t) async {
    await pumpDash(t, dashboardJson());
    expect(find.text('Log in faster next time'), findsOneWidget);
    expect(find.text('Turn on face login and skip the PIN.'), findsOneWidget);
    await t.tap(find.text('Turn on'));
    expect(enrolls, 1);

    await t.pumpWidget(const SizedBox());
    await pumpDash(t, dashboardJson(face: true));
    expect(find.text('Face login is on'), findsOneWidget);
    expect(find.text('Turn off'), findsOneWidget);
  });

  testWidgets('turn off calls disableFace', (t) async {
    await pumpDash(t, dashboardJson(face: true));
    b.on('DELETE device/student-face', null, status: 204);
    b.on('GET mobile/student/dashboard', dashboardJson());
    await t.tap(find.text('Turn off'));
    await t.pump();
    await t.pump();
    expect(b.requests.where((r) => r.method == 'DELETE'), hasLength(1));
    expect(find.text('Turn on'), findsOneWidget);
  });

  testWidgets('load error shows copy and retry', (t) async {
    await pumpDash(t, {}); // malformed body
    b.on('GET mobile/student/dashboard', dashboardJson());
    expect(find.text('Retry'), findsOneWidget);
    await t.tap(find.text('Retry'));
    await t.pump();
    await t.pump();
    expect(find.text('Hi, Aarav'), findsOneWidget);
  });

  testWidgets('no enrol callback hides the face card', (t) async {
    tablet(t);
    b.on('GET mobile/student/dashboard', dashboardJson());
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: Scaffold(
          body: DashboardScreen(api: b.student(), onCall: (_, _) {}),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('Hi, Aarav'), findsOneWidget);
    expect(find.text('Turn on'), findsNothing);
  });

  testWidgets('turn on opens enrolment inside the shell and done returns home', (t) async {
    tablet(t);
    final dev = MemoryTokenStore('dt');
    final stu = MemoryTokenStore();
    final session = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    b.on('POST device/student-login', loginJson());
    b.on('GET mobile/student/dashboard', dashboardJson());
    await session.start();
    await session.loginWithPin('1239', '4321');
    final idle = IdleTimer(onIdle: () {});
    VoidCallback? finish;
    var built = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: HomeShell(
          session: session,
          api: session.studentApi,
          idle: idle,
          onCall: (_, _) {},
          enroll: (done) {
            built++;
            finish = done;
            return const Text('ENROL');
          },
        ),
      ),
    );
    await t.pump();
    await t.tap(find.text('Turn on'));
    await t.pump();
    expect(find.text('ENROL'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(idle.secondsLeft, lessThan(30)); // idle keeps counting during enrolment
    expect(built, 1);
    finish!();
    await t.pump();
    await t.pump();
    expect(find.text('Hi, Aarav'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('idle countdown visible and logs out at 0', (t) async {
    tablet(t);
    final dev = MemoryTokenStore('dt');
    final stu = MemoryTokenStore();
    final session = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    b.on('POST device/student-login', loginJson());
    b.on('POST device/student-logout', null, status: 204);
    b.on('GET mobile/student/dashboard', dashboardJson());
    await session.start();
    await session.loginWithPin('1239', '4321');
    final idle = IdleTimer(onIdle: session.logout);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: HomeShell(session: session, api: session.studentApi, idle: idle, onCall: (_, _) {}),
      ),
    );
    await t.pump();
    expect(find.text("Logging out if you're idle"), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);
    await t.pump(const Duration(seconds: 15));
    expect(find.text('00:15'), findsOneWidget);
    await t.tapAt(const Offset(400, 600));
    await t.pump();
    expect(find.text('00:30'), findsOneWidget);
    await t.pump(const Duration(seconds: 30));
    await t.pump();
    expect(session.stage, KioskStage.login);
    expect(b.requests.where((r) => r.url.path.endsWith('student-logout')), hasLength(1));
  });

  testWidgets('rail log out ends the session', (t) async {
    tablet(t);
    final dev = MemoryTokenStore('dt');
    final stu = MemoryTokenStore();
    final session = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    b.on('POST device/student-login', loginJson());
    b.on('POST device/student-logout', null, status: 204);
    b.on('GET mobile/student/dashboard', dashboardJson());
    b.on('GET mobile/student/calls', {'data': [], 'current_page': 1, 'last_page': 1});
    await session.start();
    await session.loginWithPin('1239', '4321');
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: HomeShell(
          session: session,
          api: session.studentApi,
          idle: IdleTimer(onIdle: () {}),
          onCall: (_, _) {},
        ),
      ),
    );
    await t.pump();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Calls'), findsOneWidget);
    await t.tap(find.text('Log out'));
    await t.pump();
    expect(session.stage, KioskStage.login);
    await t.pumpWidget(const SizedBox());
  });
}
