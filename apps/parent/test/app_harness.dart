import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_parent/app.dart';
import 'package:sd_parent/session/session_controller.dart';

import 'fakes.dart';

/// Pumps the signed-in app against [be]. Returns after the first frame settles.
Future<void> pumpSignedIn(WidgetTester tester, FakeBackend be, {bool recharge = true}) async {
  final store = MemoryTokenStore('tok');
  await store.writePhone('9876543210');
  final api = be.api(tokens: store);
  final session = SessionController(api, store);
  await session.restore();
  await tester.pumpWidget(ParentApp(session: session, api: api, recharge: recharge));
  await tester.pumpAndSettle();
}

