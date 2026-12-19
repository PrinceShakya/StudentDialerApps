import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'dart:async';

import 'package:sd_parent/push/push_registrar.dart';
import 'package:sd_parent/session/session_controller.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  setUp(() => be = FakeBackend());

  test('requestOtp moves to awaiting otp with phone', () async {
    be.on('POST mobile/parent/otp', null, status: 204);
    final s = SessionController(be.api(), MemoryTokenStore());
    await s.requestOtp('9876543210');
    expect(s.awaitingOtp, isTrue);
    expect(s.phone, '9876543210');
  });

  test('verify stores token and signs in', () async {
    be.on('POST mobile/parent/otp', null, status: 204);
    be.on('POST mobile/parent/otp/verify', {'parent_token': 'abc'});
    final store = MemoryTokenStore();
    final s = SessionController(be.api(tokens: store), store);
    await s.requestOtp('9876543210');
    await s.verify('123456');
    expect(s.signedIn, isTrue);
    expect(s.awaitingOtp, isFalse);
    expect(await store.read(), 'abc');
    expect(await store.readPhone(), '9876543210');
  });

  test('signOut clears even when logout call fails', () async {
    be.on('POST mobile/parent/logout', {'message': 'boom'}, status: 500);
    final store = MemoryTokenStore('abc');
    final s = SessionController(be.api(tokens: store), store);
    await s.restore();
    await s.signOut();
    expect(s.signedIn, isFalse);
    expect(await store.read(), isNull);
  });

  test('restore with stored token signs in without network', () async {
    final store = MemoryTokenStore('abc');
    await store.writePhone('9876543210');
    final s = SessionController(be.api(tokens: store), store);
    expect(s.restoring, isTrue);
    await s.restore();
    expect(s.restoring, isFalse);
    expect(s.signedIn, isTrue);
    expect(s.phone, '9876543210');
    expect(be.requests, isEmpty);
  });

  test('onUnauthorized signs out without api call', () async {
    final store = MemoryTokenStore('abc');
    final s = SessionController(be.api(tokens: store), store);
    await s.restore();
    s.onUnauthorized();
    expect(s.signedIn, isFalse);
    expect(be.requests, isEmpty);
  });

  test('changeNumber returns to phone entry', () async {
    be.on('POST mobile/parent/otp', null, status: 204);
    final s = SessionController(be.api(), MemoryTokenStore());
    await s.requestOtp('9876543210');
    s.changeNumber();
    expect(s.awaitingOtp, isFalse);
  });

  test('restore and verify register push; signOut stops listening', () async {
    be.on('POST mobile/parent/push-token', null, status: 204);
    be.on('POST mobile/parent/logout', null, status: 204);
    final refresh = StreamController<String>.broadcast(sync: true);
    final store = MemoryTokenStore('abc');
    final api = be.api(tokens: store);
    final push = PushRegistrar(api, platform: 'android', fcmToken: () async => 'f1',
        fcmTokenRefresh: refresh.stream, voipToken: () async => null);
    final s = SessionController(api, store, push: push);
    await s.restore();
    await Future<void>.delayed(Duration.zero);
    expect(be.requests.where((r) => r.url.path.endsWith('/push-token')).length, 1);
    await s.signOut();
    refresh.add('f2');
    await Future<void>.delayed(Duration.zero);
    expect(be.requests.where((r) => r.url.path.endsWith('/push-token')).length, 1);
  });

  test('restore survives an unreadable token store', () async {
    final store = _BrokenStore();
    final s = SessionController(be.api(tokens: store), store);
    await s.restore();
    expect(s.restoring, isFalse);
    expect(s.signedIn, isFalse);
  });
}

class _BrokenStore extends MemoryTokenStore {
  @override
  Future<String?> read() => throw Exception('keychain locked');
  @override
  Future<String?> readPhone() => throw Exception('keychain locked');
}
