import 'package:flutter_test/flutter_test.dart';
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
    b.on('POST device/register', {'device_token': 'dt', 'school': {'id': 3, 'name': 'Saraswati', 'code': 'S'}});
    s = make();
    await s.start();
    await s.register(email: 'a', password: 'p', deviceName: 'Tab 1');
    expect(await dev.read(), 'dt');
    expect(await dev.readPhone(), 'Saraswati');
    expect((s.stage, s.schoolName), (KioskStage.login, 'Saraswati'));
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
