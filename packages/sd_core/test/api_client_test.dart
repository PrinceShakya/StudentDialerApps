import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sd_core/sd_core.dart';

ApiClient client(MockClientHandler h, {TokenStore? tokens, void Function()? onUnauthorized}) =>
    ApiClient(
      baseUrl: Uri.parse('https://portal.test'),
      tokens: tokens ?? MemoryTokenStore('tok'),
      client: MockClient(h),
      onUnauthorized: onUnauthorized,
    );

void main() {
  test('sends bearer token and json accept', () async {
    late http.Request seen;
    final api = client((r) async {
      seen = r;
      return http.Response('{"ok":true}', 200);
    });
    final body = await api.post('mobile/parent/otp', body: {'phone': '9876543210'});
    expect(seen.url.toString(), 'https://portal.test/api/mobile/parent/otp');
    expect(seen.headers['Authorization'], 'Bearer tok');
    expect(seen.headers['Accept'], 'application/json');
    expect(jsonDecode(seen.body), {'phone': '9876543210'});
    expect(body, {'ok': true});
  });

  test('get passes query', () async {
    late Uri url;
    final api = client((r) async {
      url = r.url;
      return http.Response('{}', 200);
    });
    await api.get('mobile/parent/calls', query: {'student_id': '4', 'page': '2'});
    expect(url.queryParameters, {'student_id': '4', 'page': '2'});
  });

  test('no auth header without token', () async {
    late http.Request seen;
    final api = client((r) async {
      seen = r;
      return http.Response('', 204);
    }, tokens: MemoryTokenStore());
    await api.post('x');
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('204 returns null', () async {
    final api = client((r) async => http.Response('', 204));
    expect(await api.delete('x'), isNull);
  });

  test('422 with error code throws ApiException(code)', () async {
    final api = client((r) async => http.Response('{"error":"invalid_otp"}', 422));
    expect(
      () => api.put('x', body: {}),
      throwsA(isA<ApiException>()
          .having((e) => e.status, 'status', 422)
          .having((e) => e.code, 'code', 'invalid_otp')),
    );
  });

  test('401 clears token and fires onUnauthorized once', () async {
    final tokens = MemoryTokenStore('tok');
    var fired = 0;
    final api = client((r) async => http.Response('{"message":"Unauthenticated."}', 401),
        tokens: tokens, onUnauthorized: () => fired++);
    await Future.wait([
      api.get('a').then((_) {}, onError: (_) {}),
      api.get('b').then((_) {}, onError: (_) {}),
    ]);
    expect(fired, 1);
    expect(await tokens.read(), isNull);
  });

  test('a late 401 for a replaced token leaves the new token alone', () async {
    final store = MemoryTokenStore('old');
    final gate = Completer<void>();
    var fired = 0;
    final api = client((r) async {
      await gate.future;
      return http.Response('{"message":"Unauthenticated."}', 401);
    }, tokens: store, onUnauthorized: () => fired++);
    final pending = api.post('device/student-logout');
    await Future<void>.delayed(Duration.zero); // request has read 'old'
    await store.write('new');
    gate.complete();
    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(await store.read(), 'new');
    expect(fired, 0);
  });

  test('socket exception maps to network', () async {
    final api = client((r) async => throw const SocketException('down'));
    expect(
      () => api.get('x'),
      throwsA(isA<ApiException>().having((e) => e.network, 'network', true).having((e) => e.status, 'status', 0)),
    );
  });

  test('timeout maps to network', () async {
    final api = client((r) async => throw TimeoutException('slow'));
    expect(() => api.get('x'), throwsA(isA<ApiException>().having((e) => e.network, 'network', true)));
  });

  test('memory token store keeps phone and clear wipes both', () async {
    final s = MemoryTokenStore('t');
    await s.writePhone('9876543210');
    expect(await s.readPhone(), '9876543210');
    await s.clear();
    expect(await s.read(), isNull);
    expect(await s.readPhone(), isNull);
  });
}
