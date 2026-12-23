import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';
import 'fakes.dart';

void main() {
  late FakeBackend be;
  setUp(() => be = FakeBackend());

  testWidgets('renders talk minutes and balance', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(), childJson(id: 8, name: 'Diya Sharma')]});
    await pumpSignedIn(t, be);
    expect(find.text('Your children'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('+91 ••••• ••210'), findsOneWidget);
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Std. IX-A · ID 1239'), findsNWidgets(2));
    expect(find.text('42'), findsNWidgets(2));
    expect(find.text('min · ₹ 125.50'), findsNWidgets(2));
    expect(find.text('AS'), findsOneWidget);
    expect(find.text('Calls use pack minutes first, then the ₹ balance. Video uses 2×.'), findsOneWidget);
  });

  testWidgets('low balance badge only when lowBalance', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(low: true), childJson(id: 8, name: 'Diya')]});
    await pumpSignedIn(t, be);
    expect(find.text('Low balance'), findsOneWidget);
  });

  testWidgets('recharge hidden for non-primary', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(primary: false, refill: false)]});
    await pumpSignedIn(t, be);
    expect(find.text('Recharge'), findsNothing);
    expect(find.text('unavailable'), findsNothing);
  });

  testWidgets('recharge unavailable for primary without refill', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(refill: false)]});
    await pumpSignedIn(t, be);
    expect(find.text('Recharge'), findsOneWidget);
    expect(find.text('unavailable'), findsOneWidget);
    // Shown as a quiet label, not a tappable button.
    expect(find.ancestor(of: find.text('Recharge'), matching: find.byType(ButtonStyleButton)), findsNothing);
  });

  testWidgets('numbers tab hidden when no primary child', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(primary: false, refill: false)]});
    await pumpSignedIn(t, be);
    expect(find.text('Children'), findsOneWidget);
    expect(find.text('Calls'), findsOneWidget);
    expect(find.text('Numbers'), findsNothing);
  });

  testWidgets('numbers tab shown for primary child', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    await pumpSignedIn(t, be);
    expect(find.text('Numbers'), findsOneWidget);
  });

  testWidgets('load error shows retry with error copy', (t) async {
    be.on('GET mobile/parent/children', {'message': 'x'}, status: 500);
    await pumpSignedIn(t, be);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('Aarav Sharma'), findsOneWidget);
  });

  testWidgets('sign out returns to login', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    be.on('POST mobile/parent/logout', null, status: 204);
    await pumpSignedIn(t, be);
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    expect(find.text('Welcome, parent'), findsOneWidget);
  });

  testWidgets('recharge opens sheet and reloads balance on close', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    await pumpSignedIn(t, be);
    await t.tap(find.text('Recharge'));
    await t.pumpAndSettle();
    expect(find.text('Recharge for Aarav Sharma'), findsOneWidget);
    final loads = be.requests.where((r) => r.url.path.endsWith('/children')).length;
    Navigator.of(t.element(find.text('Recharge for Aarav Sharma'))).pop();
    await t.pumpAndSettle();
    expect(be.requests.where((r) => r.url.path.endsWith('/children')).length, loads + 1);
  });

  testWidgets('recharge off (iOS) hides button and unavailable label', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson(), childJson(id: 8, name: 'Diya', refill: false)]});
    await pumpSignedIn(t, be, recharge: false);
    expect(find.text('Recharge'), findsNothing);
    expect(find.text('unavailable'), findsNothing);
  });

  testWidgets('account menu lists privacy, delete and sign out', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    await pumpSignedIn(t, be);
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('delete account confirms, deletes and returns to login', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    be.on('DELETE mobile/parent/account', null, status: 204);
    await pumpSignedIn(t, be);
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete account'));
    await t.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(be.requests.where((r) => r.method == 'DELETE'), isEmpty);
    await t.tap(find.widgetWithText(TextButton, 'Delete account'));
    await t.pumpAndSettle();
    expect(be.requests.where((r) => r.method == 'DELETE' && r.url.path.endsWith('/account')), hasLength(1));
    expect(find.text('Welcome, parent'), findsOneWidget);
  });

  testWidgets('delete account failure keeps the parent signed in', (t) async {
    be.on('GET mobile/parent/children', {'children': [childJson()]});
    be.on('DELETE mobile/parent/account', {'message': 'x'}, status: 500);
    await pumpSignedIn(t, be);
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete account'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Delete account'));
    await t.pumpAndSettle();
    expect(find.text("Couldn't delete your account. Please try again."), findsOneWidget);
    expect(find.text('Your children'), findsOneWidget);
  });
}
