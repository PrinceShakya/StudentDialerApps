import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/models/child.dart';
import 'package:sd_parent/screens/recharge_sheet.dart';
import 'package:sd_parent/session/refill_controller.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  late List<Uri> opened;
  setUp(() {
    be = FakeBackend();
    opened = [];
    be.on('POST mobile/parent/children/7/refill', {'order_id': 55, 'checkout_url': 'https://portal.test/pay/55'}, status: 201);
  });

  Future<RefillController> pump(WidgetTester t, Map<String, dynamic> json) async {
    final c = RefillController(be.api(), (u) async {
      opened.add(u);
      return true;
    });
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RechargeSheet(child: Child.fromJson(json), controller: c))));
    return c;
  }

  testWidgets('pack chip selects amount and pays', (t) async {
    final c = await pump(t, childJson());
    addTearDown(c.dispose);
    expect(find.text('₹ 100'), findsOneWidget);
    expect(find.text('Starter · 60 min'), findsOneWidget);
    await t.tap(find.text('₹ 100'));
    await t.pump();
    await t.tap(find.text('Pay ₹ 100'));
    await t.pump();
    expect(jsonDecode(be.requests.firstWhere((r) => r.method == 'POST').body), {'amount': 100.0});
    expect(opened.single.path, '/pay/55');
  });

  testWidgets('custom amount field only when allowed and validates 1..10000', (t) async {
    await pump(t, childJson());
    expect(find.byKey(const Key('custom_amount')), findsNothing);

    await pump(t, childJson(custom: true, packs: []));
    expect(find.byKey(const Key('custom_amount')), findsOneWidget);
    await t.enterText(find.byKey(const Key('custom_amount')), '20000');
    await t.pump();
    expect(find.text('Enter an amount from ₹ 1 to ₹ 10,000.'), findsOneWidget);
    expect(find.textContaining('Pay'), findsNothing);
    await t.enterText(find.byKey(const Key('custom_amount')), '250');
    await t.pump();
    expect(find.text('Pay ₹ 250'), findsOneWidget);
  });

  Future<void> payAndReturn(WidgetTester t, RefillController c, String status) async {
    be.on('GET mobile/parent/refill-orders/55', {'status': status, 'amount': 100.0, 'credited_minutes': status == 'success' ? 60 : 0});
    await t.tap(find.text('₹ 100'));
    await t.pump();
    await t.tap(find.text('Pay ₹ 100'));
    await t.pump();
    c.onAppResumed();
    await t.pump();
    await t.pump();
  }

  testWidgets('success copy', (t) async {
    final c = await pump(t, childJson());
    await payAndReturn(t, c, 'success');
    expect(find.text('₹ 100.00 added.'), findsOneWidget);
    expect(find.text('+60 min'), findsOneWidget);
  });

  testWidgets('failed copy', (t) async {
    final c = await pump(t, childJson());
    await payAndReturn(t, c, 'failed');
    expect(find.text('Payment failed. No money was taken, or it will be refunded by your bank.'), findsOneWidget);
  });

  testWidgets('not confirmed copy after polling window', (t) async {
    final c = await pump(t, childJson());
    await payAndReturn(t, c, 'pending');
    await t.pump(const Duration(minutes: 2, seconds: 5));
    expect(find.text('Payment not confirmed yet. If you paid, your balance will update shortly.'), findsOneWidget);
  });

  testWidgets('finished paying button starts the confirmation window', (t) async {
    await pump(t, childJson());
    be.on('GET mobile/parent/refill-orders/55', {'status': 'pending', 'amount': 100.0, 'credited_minutes': 0});
    await t.tap(find.text('₹ 100'));
    await t.pump();
    await t.tap(find.text('Pay ₹ 100'));
    await t.pump();
    await t.pump();
    await t.tap(find.text("I've finished paying"));
    await t.pump(const Duration(minutes: 2, seconds: 5));
    expect(find.text('Payment not confirmed yet. If you paid, your balance will update shortly.'), findsOneWidget);
  });
}
