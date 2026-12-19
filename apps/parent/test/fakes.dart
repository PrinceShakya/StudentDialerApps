import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_parent/api/parent_api.dart';

/// Records requests; answers from [routes] keyed by "METHOD path" (path without /api/).
class FakeBackend {
  final requests = <http.Request>[];
  final Map<String, http.Response Function(http.Request)> routes = {};

  void on(String key, Object? json, {int status = 200}) =>
      routes[key] = (_) => http.Response(json == null ? '' : jsonEncode(json), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  ParentApi api({TokenStore? tokens, void Function()? onUnauthorized}) => ParentApi(ApiClient(
        baseUrl: Uri.parse('https://portal.test'),
        tokens: tokens ?? MemoryTokenStore('tok'),
        client: MockClient((r) async {
          requests.add(r);
          final key = '${r.method} ${r.url.path.replaceFirst('/api/', '')}';
          final h = routes[key];
          if (h == null) return http.Response('{"message":"no route $key"}', 404);
          return h(r);
        }),
        onUnauthorized: onUnauthorized,
      ));

  http.Request get last => requests.last;
  Map<String, dynamic> get lastBody => jsonDecode(last.body) as Map<String, dynamic>;
}

Map<String, dynamic> childJson({
  int id = 7,
  String name = 'Aarav Sharma',
  bool primary = true,
  bool refill = true,
  bool low = false,
  int talk = 42,
  double balance = 125.5,
  List<Map<String, dynamic>>? packs,
  bool custom = false,
}) =>
    {
      'id': id,
      'name': name,
      'class': 'IX-A',
      'student_code': '1239',
      'school': {'name': 'Saraswati Public School'},
      'is_primary': primary,
      'wallet': {'minutes_balance': 30, 'balance': balance},
      'low_balance': low,
      'refill_enabled': refill,
      'talk_minutes': talk,
      'refill': {
        'packs': packs ?? (refill ? [{'amount': 100.0, 'label': 'Starter', 'total_minutes': 60}] : []),
        'allow_custom_amount': custom,
      },
    };

http.Response jsonResponse(Object json, {int status = 200}) =>
    http.Response(jsonEncode(json), status, headers: {'content-type': 'application/json; charset=utf-8'});
