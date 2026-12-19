import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  setUp(() => be = FakeBackend());

  test('requestOtp posts phone', () async {
    be.on('POST mobile/parent/otp', null, status: 204);
    await be.api().requestOtp('9876543210');
    expect(be.lastBody, {'phone': '9876543210'});
  });

  test('verifyOtp returns parent token', () async {
    be.on('POST mobile/parent/otp/verify', {'parent_token': 'abc'});
    expect(await be.api().verifyOtp('9876543210', '123456'), 'abc');
    expect(be.lastBody, {'phone': '9876543210', 'otp': '123456'});
  });

  test('registerPush sends platform and tokens', () async {
    be.on('POST mobile/parent/push-token', null, status: 204);
    await be.api().registerPush(platform: 'ios', fcmToken: 'f', voipToken: 'v');
    expect(be.lastBody, {'platform': 'ios', 'fcm_token': 'f', 'voip_token': 'v'});
  });

  test('logout posts', () async {
    be.on('POST mobile/parent/logout', null, status: 204);
    await be.api().logout();
    expect(be.last.method, 'POST');
  });

  test('children parses wallet, talk minutes and refill options', () async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    final c = (await be.api().children()).single;
    expect(c.id, 7);
    expect(c.name, 'Aarav Sharma');
    expect(c.className, 'IX-A');
    expect(c.studentCode, '1239');
    expect(c.schoolName, 'Saraswati Public School');
    expect(c.isPrimary, isTrue);
    expect(c.minutesBalance, 30);
    expect(c.balance, 125.5);
    expect(c.talkMinutes, 42);
    expect(c.lowBalance, isFalse);
    expect(c.refillEnabled, isTrue);
    expect(c.refill.packs.single.amount, 100.0);
    expect(c.refill.packs.single.label, 'Starter');
    expect(c.refill.packs.single.totalMinutes, 60);
    expect(c.refill.allowCustomAmount, isFalse);
  });

  test('calls passes student_id and page as query', () async {
    be.on('GET mobile/parent/calls', {
      'data': [
        {'label': 'Mother', 'kind': 'video', 'status': 'missed', 'rung_at': '2026-12-19T10:00:00+05:30',
         'billed_seconds': 0, 'cost': 0, 'student_id': 7},
      ],
      'current_page': 2,
      'last_page': 3,
    });
    final page = await be.api().calls(studentId: 7, page: 2);
    expect(be.last.url.queryParameters, {'student_id': '7', 'page': '2'});
    expect(page.currentPage, 2);
    expect(page.lastPage, 3);
    final c = page.items.single;
    expect(c.label, 'Mother');
    expect(c.kind, 'video');
    expect(c.status, 'missed');
    expect(c.rungAt, DateTime.parse('2026-12-19T10:00:00+05:30'));
    expect(c.billedSeconds, 0);
    expect(c.cost, 0.0);
    expect(c.studentId, 7);
  });

  test('calls parses laravel meta pagination', () async {
    be.on('GET mobile/parent/calls', {'data': [], 'meta': {'current_page': 1, 'last_page': 1}});
    final page = await be.api().calls();
    expect(be.last.url.queryParameters, {'page': '1'});
    expect(page.lastPage, 1);
  });

  test('numbers parses view', () async {
    be.on('GET mobile/parent/children/7/numbers', {
      'numbers': [
        {'order': 1, 'label': 'Mother', 'phone': '9876543210', 'is_primary': true, 'has_app': true, 'editable': false},
        {'order': 3, 'label': 'Uncle', 'phone': 'XXXXXX1234', 'is_primary': false, 'has_app': false, 'editable': true},
      ],
      'can_manage': true,
    });
    final v = await be.api().numbers(7);
    expect(v.canManage, isTrue);
    expect(v.numbers.map((n) => n.order), [1, 3]);
    expect(v.numbers[1].phone, 'XXXXXX1234');
    expect(v.numbers[1].hasApp, isFalse);
    expect(v.numbers[1].editable, isTrue);
    expect(v.numbers[0].isPrimary, isTrue);
  });

  test('sendNumberOtp posts phone', () async {
    be.on('POST mobile/parent/children/7/numbers/otp', null, status: 204);
    await be.api().sendNumberOtp(7, '9123456789');
    expect(be.lastBody, {'phone': '9123456789'});
  });

  test('saveNumber puts and omits null otp', () async {
    be.on('PUT mobile/parent/children/7/numbers/4', {'order': 4, 'label': 'Aunt', 'phone': '9123456789'});
    await be.api().saveNumber(7, 4, label: 'Aunt', phone: '9123456789');
    expect(be.lastBody, {'label': 'Aunt', 'phone': '9123456789'});
    await be.api().saveNumber(7, 4, label: 'Aunt', phone: '9123456789', otp: '111111');
    expect(be.lastBody['otp'], '111111');
  });

  test('removeNumber deletes', () async {
    be.on('DELETE mobile/parent/children/7/numbers/3', null, status: 204);
    await be.api().removeNumber(7, 3);
    expect(be.last.method, 'DELETE');
  });

  test('startRefill returns order and checkout url', () async {
    be.on('POST mobile/parent/children/7/refill', {'order_id': 55, 'checkout_url': 'https://portal.test/pay/55?sig=x'}, status: 201);
    final s = await be.api().startRefill(7, 100);
    expect(be.lastBody, {'amount': 100.0});
    expect(s.orderId, 55);
    expect(s.checkoutUrl, Uri.parse('https://portal.test/pay/55?sig=x'));
  });

  test('refillStatus parses', () async {
    be.on('GET mobile/parent/refill-orders/55', {'status': 'success', 'amount': '100.00', 'credited_minutes': 60});
    final s = await be.api().refillStatus(55);
    expect(s.status, 'success');
    expect(s.amount, 100.0);
    expect(s.creditedMinutes, 60);
  });

  test('acceptCall maps livekit_url', () async {
    be.on('POST mobile/calls/9/accept', {'room': 'call-1', 'livekit_url': 'wss://lk', 'token': 'jwt'});
    final j = await be.api().acceptCall(9);
    expect([j.room, j.url, j.token], ['call-1', 'wss://lk', 'jwt']);
  });

  test('declineCall and hangupCall post', () async {
    be.on('POST mobile/calls/9/decline', null, status: 204);
    be.on('POST mobile/calls/9/hangup', null, status: 204);
    await be.api().declineCall(9);
    await be.api().hangupCall(9);
    expect(be.requests.map((r) => r.url.path), ['/api/mobile/calls/9/decline', '/api/mobile/calls/9/hangup']);
  });

  test('acceptCall 410 surfaces call_not_ringing', () async {
    be.on('POST mobile/calls/9/accept', {'error': 'call_not_ringing'}, status: 410);
    expect(() => be.api().acceptCall(9),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'call_not_ringing')));
  });
}
