import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';
import 'fakes.dart';

Map<String, dynamic> slot(int order, String label, String phone, {bool editable = true, bool hasApp = true}) => {
      'order': order,
      'label': label,
      'phone': phone,
      'is_primary': order <= 2,
      'has_app': hasApp,
      'editable': order > 2 && editable,
    };

void main() {
  late FakeBackend be;

  setUp(() {
    be = FakeBackend();
    be.on('GET mobile/parent/children', {'children': [childJson()]});
  });

  void numbers(List<Map<String, dynamic>> list) =>
      be.on('GET mobile/parent/children/7/numbers', {'numbers': list, 'can_manage': true});

  Future<void> open(WidgetTester t) async {
    await pumpSignedIn(t, be);
    await t.tap(find.text('Numbers'));
    await t.pumpAndSettle();
  }

  testWidgets('primary slots read-only with school badge', (t) async {
    numbers([slot(1, 'Mother', '9876543210'), slot(2, 'Father', '9876500000'), slot(3, 'Uncle', '9123456789', hasApp: false)]);
    await open(t);
    expect(find.text('Calling numbers'), findsOneWidget);
    expect(find.text('Who your child can call from school'), findsOneWidget);
    expect(find.text('Primary contacts'), findsOneWidget);
    expect(find.text('School'), findsNWidgets(2));
    expect(find.text('Only the school office can change these.'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Not on app yet'), findsOneWidget);
    expect(find.text('Add a number · 2 slots left'), findsOneWidget);
    await t.tap(find.text('Mother'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('number_phone')), findsNothing);
  });

  testWidgets('add uses lowest free slot', (t) async {
    numbers([slot(1, 'Mother', '9876543210'), slot(3, 'Uncle', '9123456789'), slot(5, 'Aunt', '9000000005')]);
    be.on('POST mobile/parent/children/7/numbers/otp', null, status: 204);
    be.on('PUT mobile/parent/children/7/numbers/4', {'order': 4, 'label': 'Grandma', 'phone': '9111111111'});
    await open(t);
    expect(find.text('Add a number · 1 slot left'), findsOneWidget);
    await t.tap(find.text('Add a number · 1 slot left'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_label')), 'Grandma');
    await t.enterText(find.byKey(const Key('number_phone')), '9111111111');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_otp')), '123456');
    await t.pump();
    await t.tap(find.text('Verify and save'));
    await t.pumpAndSettle();
    final put = be.requests.firstWhere((r) => r.method == 'PUT');
    expect(put.url.path, '/api/mobile/parent/children/7/numbers/4');
  });

  testWidgets('new phone requires otp before save', (t) async {
    numbers([slot(1, 'Mother', '9876543210'), slot(3, 'Uncle', '9123456789')]);
    be.on('POST mobile/parent/children/7/numbers/otp', null, status: 204);
    be.on('PUT mobile/parent/children/7/numbers/3', {'order': 3, 'label': 'Uncle', 'phone': '9222222222'});
    await open(t);
    await t.tap(find.text('Uncle'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_phone')), '9222222222');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(be.requests.where((r) => r.method == 'PUT'), isEmpty);
    expect(be.lastBody, {'phone': '9222222222'});
    expect(find.text('Enter the code sent to +91 92222 22222'), findsOneWidget);
    await t.enterText(find.byKey(const Key('number_otp')), '654321');
    await t.pump();
    await t.tap(find.text('Verify and save'));
    await t.pumpAndSettle();
    expect(jsonDecode(be.requests.lastWhere((r) => r.method == 'PUT').body), {'label': 'Uncle', 'phone': '9222222222', 'otp': '654321'});
    expect(find.byKey(const Key('number_otp')), findsNothing);
  });

  testWidgets('label-only change saves without otp', (t) async {
    numbers([slot(3, 'Uncle', '9123456789')]);
    be.on('PUT mobile/parent/children/7/numbers/3', {'order': 3, 'label': 'Mama', 'phone': '9123456789'});
    await open(t);
    await t.tap(find.text('Uncle'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_label')), 'Mama');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(be.requests.where((r) => r.url.path.endsWith('/otp')), isEmpty);
    expect(jsonDecode(be.requests.lastWhere((r) => r.method == 'PUT').body), {'label': 'Mama', 'phone': '9123456789'});
  });

  testWidgets('number_already_saved shows copy', (t) async {
    numbers([slot(3, 'Uncle', '9123456789')]);
    be.on('POST mobile/parent/children/7/numbers/otp', null, status: 204);
    be.on('PUT mobile/parent/children/7/numbers/4', {'error': 'number_already_saved'}, status: 422);
    await open(t);
    await t.tap(find.textContaining('Add a number'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_label')), 'Dup');
    await t.enterText(find.byKey(const Key('number_phone')), '9876543210');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_otp')), '123456');
    await t.pump();
    await t.tap(find.text('Verify and save'));
    await t.pumpAndSettle();
    expect(find.text('This number is already saved for your child.'), findsOneWidget);
  });

  testWidgets('too_many_otps shows copy', (t) async {
    numbers([slot(3, 'Uncle', '9123456789')]);
    be.on('POST mobile/parent/children/7/numbers/otp', {'error': 'too_many_otps'}, status: 429);
    await open(t);
    await t.tap(find.text('Uncle'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('number_phone')), '9222222222');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(find.text('Too many codes requested. Try again later.'), findsOneWidget);
  });

  testWidgets('remove asks confirmation then deletes', (t) async {
    numbers([slot(3, 'Uncle', '9123456789')]);
    be.on('DELETE mobile/parent/children/7/numbers/3', null, status: 204);
    await open(t);
    await t.tap(find.text('Uncle'));
    await t.pumpAndSettle();
    await t.tap(find.text('Remove number'));
    await t.pumpAndSettle();
    expect(find.text('Remove this number?'), findsOneWidget);
    expect(be.requests.where((r) => r.method == 'DELETE'), isEmpty);
    await t.tap(find.widgetWithText(TextButton, 'Remove'));
    await t.pumpAndSettle();
    expect(be.requests.where((r) => r.method == 'DELETE').length, 1);
  });
}
