import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';
import 'package:sd_kiosk/session/kiosk_session.dart';

import 'fakes.dart';

void main() {
  late FakeBackend b;
  late MemoryTokenStore dev;
  late MemoryTokenStore stu;
  late KioskSession s;

  KioskSession make() => KioskSession(
    device: DeviceApi(b.apiClient(dev)),
    student: StudentApi(b.apiClient(stu)),
    deviceTokens: dev,
    studentTokens: stu,
  );

  setUp(() {
    b = FakeBackend();
    dev = MemoryTokenStore();
    stu = MemoryTokenStore();
  });

  test('start without device token goes to setup', () async {
    s = make();
    expect(s.stage, KioskStage.starting);
    await s.start();
    expect(s.stage, KioskStage.setup);
  });

  test('start with device token goes to login with school name', () async {
    dev = MemoryTokenStore('dt');
    await dev.writePhone('Saraswati Public School');
    s = make();
    await s.start();
    expect(s.stage, KioskStage.login);
    expect(s.schoolName, 'Saraswati Public School');
  });

  test('register stores token and school name', () async {
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'Saraswati', 'code': 'S'},
    });
    s = make();
    await s.start();
    await s.register(email: 'a', password: 'p', deviceName: 'Tab 1');
    expect(await dev.read(), 'dt');
    expect(await dev.readPhone(), 'Saraswati');
    expect((s.stage, s.schoolName), (KioskStage.login, 'Saraswati'));
  });

  test('revoking or re-linking the tablet calls onUnlinked', () async {
    var unlinked = 0;
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', {'message': 'Unauthenticated.'}, status: 401);
    b.on('POST device/register', {
      'device_token': 'dt2',
      'school': {'id': 4, 'name': 'Other', 'code': 'O'},
    });
    s = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(b.apiClient(stu)),
      deviceTokens: dev,
      studentTokens: stu,
      onUnlinked: () async => unlinked++,
    );
    await s.start();
    await expectLater(s.loginWithPin('1', '1234'), throwsA(anything));
    await pumpEventQueue();
    expect(unlinked, 1);
    await s.register(email: 'a', password: 'p', deviceName: 'T');
    expect(unlinked, 2);
  });

  test('pin login sets student and home', () async {
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', loginJson());
    s = make();
    await s.start();
    await s.loginWithPin('1239', '4321');
    expect(await stu.read(), 'stu-1');
    expect(s.student!.name, 'Aarav Sharma');
    expect(s.stage, KioskStage.home);
  });

  test('wrong pin throws and stays on login', () async {
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', {'error': 'invalid_credentials'}, status: 422);
    s = make();
    await s.start();
    await expectLater(s.loginWithPin('1239', '0000'), throwsA(isA<ApiException>()));
    expect(s.stage, KioskStage.login);
  });

  test('device 401 returns to setup', () async {
    dev = MemoryTokenStore('dt');
    await dev.writePhone('S');
    b.on('POST device/student-login', {'message': 'Unauthenticated.'}, status: 401);
    s = make();
    await s.start();
    await expectLater(s.loginWithPin('1239', '4321'), throwsA(isA<ApiException>()));
    expect(s.stage, KioskStage.setup);
    expect(await dev.read(), isNull);
    expect(s.schoolName, isNull);
  });

  test('student 401 returns to login', () async {
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', loginJson());
    b.on('GET mobile/student/dashboard', {'message': 'Unauthenticated.'}, status: 401);
    s = make();
    await s.start();
    await s.loginWithPin('1239', '4321');
    await expectLater(s.studentApi.dashboard(), throwsA(isA<ApiException>()));
    expect(s.stage, KioskStage.login);
    expect(s.student, isNull);
    expect(await stu.read(), isNull);
    expect(await dev.read(), 'dt');
  });

  test('logout ends the session at once even while the server call hangs', () async {
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', loginJson());
    final hang = Completer<http.Response>();
    final client = MockClient((r) async {
      b.requests.add(r);
      if (r.url.path.endsWith('student-logout')) return hang.future;
      return b.routes['${r.method} ${r.url.path.replaceFirst('/api/', '')}']!(r);
    });
    s = KioskSession(
      device: DeviceApi(b.apiClient(dev)),
      student: StudentApi(ApiClient(baseUrl: Uri.parse('https://portal.test'), tokens: stu, client: client)),
      deviceTokens: dev,
      studentTokens: stu,
    );
    await s.start();
    await s.loginWithPin('1239', '4321');
    final done = s.logout();
    await pumpEventQueue();
    expect((s.stage, s.student), (KioskStage.login, null));
    expect(await stu.read(), isNull);
    expect(b.requests.last.headers['Authorization'], 'Bearer stu-1'); // logout still sent with the old token
    hang.complete(http.Response('', 204));
    await done;
  });

  test('logout clears student token even if api fails', () async {
    dev = MemoryTokenStore('dt');
    b.on('POST device/student-login', loginJson());
    b.on('POST device/student-logout', {'message': 'boom'}, status: 500);
    s = make();
    await s.start();
    await s.loginWithPin('1239', '4321');
    await s.logout();
    expect(await stu.read(), isNull);
    expect((s.stage, s.student), (KioskStage.login, null));
  });
}
