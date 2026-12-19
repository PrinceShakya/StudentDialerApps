import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/push/push_registrar.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  setUp(() {
    be = FakeBackend();
    be.on('POST mobile/parent/push-token', null, status: 204);
  });

  PushRegistrar make(String platform, StreamController<String> refresh,
          {String? voip, Stream<void>? voipChanges, Future<String?> Function()? fcm}) =>
      PushRegistrar(
        be.api(),
        platform: platform,
        fcmToken: fcm ?? () async => 'fcm-1',
        fcmTokenRefresh: refresh.stream,
        voipToken: () async => voip,
        voipTokenChanges: voipChanges ?? const Stream.empty(),
      );

  test('register posts fcm and voip on ios', () async {
    await make('ios', StreamController(), voip: 'voip-1').register();
    expect(be.lastBody, {'platform': 'ios', 'fcm_token': 'fcm-1', 'voip_token': 'voip-1'});
  });

  test('register posts fcm only on android', () async {
    await make('android', StreamController()).register();
    expect(be.lastBody, {'platform': 'android', 'fcm_token': 'fcm-1'});
  });

  test('token refresh re-registers', () {
    fakeAsync((fa) {
      final refresh = StreamController<String>();
      final r = make('android', refresh)..listen();
      refresh.add('fcm-2');
      fa.flushMicrotasks();
      expect(be.lastBody, {'platform': 'android', 'fcm_token': 'fcm-2'});
      r.dispose();
      refresh.add('fcm-3');
      fa.flushMicrotasks();
      expect(be.requests.length, 1);
    });
  });

  test('registration failure is swallowed', () async {
    be.on('POST mobile/parent/push-token', {'message': 'x'}, status: 500);
    await make('android', StreamController()).register();
    be.routes.remove('POST mobile/parent/push-token');
    await make('android', StreamController()).register();
  });

  test('late voip token re-registers on ios', () {
    fakeAsync((fa) {
      final changes = StreamController<void>();
      String? voip;
      final r = PushRegistrar(be.api(),
          platform: 'ios',
          fcmToken: () async => 'fcm-1',
          fcmTokenRefresh: const Stream.empty(),
          voipToken: () async => voip,
          voipTokenChanges: changes.stream)
        ..listen();
      voip = 'voip-late';
      changes.add(null);
      fa.flushMicrotasks();
      expect(be.lastBody, {'platform': 'ios', 'fcm_token': 'fcm-1', 'voip_token': 'voip-late'});
      r.dispose();
    });
  });

  test('fcm failure still posts voip token', () async {
    await make('ios', StreamController(), voip: 'voip-1', fcm: () async => throw StateError('apns not ready')).register();
    expect(be.lastBody, {'platform': 'ios', 'voip_token': 'voip-1'});
  });
}
