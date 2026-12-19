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

  PushRegistrar make(String platform, StreamController<String> refresh, {String? voip}) => PushRegistrar(
        be.api(),
        platform: platform,
        fcmToken: () async => 'fcm-1',
        fcmTokenRefresh: refresh.stream,
        voipToken: () async => voip,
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
}
