import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/api/kiosk_api.dart';

/// Records requests; answers from [routes] keyed by "METHOD path" (path without /api/).
class FakeBackend {
  final requests = <http.Request>[];
  final Map<String, http.Response Function(http.Request)> routes = {};

  void on(String key, Object? json, {int status = 200}) => routes[key] = (_) => jsonResponse(json, status: status);

  http.Client get client => MockClient((r) async {
        requests.add(r);
        final h = routes['${r.method} ${r.url.path.replaceFirst('/api/', '')}'];
        if (h == null) return http.Response('{"message":"no route"}', 404);
        return h(r);
      });

  ApiClient apiClient(TokenStore tokens, {void Function()? onUnauthorized}) =>
      ApiClient(baseUrl: Uri.parse('https://portal.test'), tokens: tokens, client: client, onUnauthorized: onUnauthorized);

  DeviceApi device([TokenStore? t]) => DeviceApi(apiClient(t ?? MemoryTokenStore('dev')));
  StudentApi student([TokenStore? t]) => StudentApi(apiClient(t ?? MemoryTokenStore('stu')));

  http.Request get last => requests.last;
  Map<String, dynamic> get lastBody => jsonDecode(last.body) as Map<String, dynamic>;
}

http.Response jsonResponse(Object? json, {int status = 200}) => http.Response(json == null ? '' : jsonEncode(json), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> contactJson(int id, int order, String label, {bool app = true}) =>
    {'id': id, 'order': order, 'label': label, 'is_primary': order <= 2, 'has_app': app};

Map<String, dynamic> dashboardJson({
  bool face = false,
  List<Map<String, dynamic>>? hours,
  Map<String, dynamic>? lastCall,
  List<Map<String, dynamic>>? contacts,
}) =>
    {
      'student': {'name': 'Aarav Sharma', 'class': 'IX-A', 'student_code': '1239', 'face_login_enabled': face},
      'school': {'name': 'Saraswati Public School'},
      'wallet': {'minutes_balance': 30, 'balance': 125.5, 'rate_per_min': 1.5, 'video_multiplier': 2},
      'talk_minutes': 42,
      'contacts': contacts ??
          [
            contactJson(1, 1, 'Mother'),
            contactJson(2, 2, 'Father'),
            contactJson(3, 3, 'Grandfather'),
            contactJson(4, 4, 'Aunt'),
            contactJson(5, 5, 'Uncle', app: false),
          ],
      'last_call': lastCall,
      'calling_hours_today': hours ?? [{'start': '16:00', 'end': '19:00'}],
    };

Map<String, dynamic> loginJson({bool face = false}) => {
      'student_token': 'stu-1',
      'expires_at': '2026-12-21T11:10:00Z',
      'student': {'id': 9, 'name': 'Aarav Sharma', 'class': 'IX-A', 'face_login_enabled': face},
    };
