import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';
import 'package:sd_kiosk/screens/history_screen.dart';

import 'fakes.dart';

Map<String, dynamic> call(String status, {String label = 'Mother', int secs = 0, double cost = 0}) => {
  'label': label,
  'kind': 'audio',
  'status': status,
  'rung_at': '2026-12-19T04:30:00.000000Z',
  'billed_seconds': secs,
  'cost': cost,
};

void main() {
  late FakeBackend b;
  setUp(() => b = FakeBackend());

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: sdTheme(),
        home: Scaffold(body: HistoryScreen(api: b.student())),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('status labels and missed accent', (t) async {
    b.on('GET mobile/student/calls', {
      'data': [call('ended', secs: 125, cost: 3), call('missed', label: 'Father')],
      'current_page': 1,
      'last_page': 1,
    });
    await pump(t);
    expect(find.text('Call history'), findsOneWidget);
    expect(find.text('Answered · 2:05 · ₹ 3.00'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
    final missed = t.widget<Text>(find.text('Missed'));
    expect(missed.style?.color, SdColors.signalText);
  });

  testWidgets('loads next page and stops at last', (t) async {
    b.routes['GET mobile/student/calls'] = (r) {
      final page = int.parse(r.url.queryParameters['page']!);
      return jsonResponse({
        'data': [for (var i = 0; i < 20; i++) call('ended', label: 'P$page-$i', secs: 60)],
        'current_page': page,
        'last_page': 2,
      });
    };
    await pump(t);
    await t.drag(find.byType(ListView), const Offset(0, -6000));
    await t.pump();
    await t.pump();
    await t.drag(find.byType(ListView), const Offset(0, -6000));
    await t.pump();
    await t.pump();
    expect(b.requests.map((r) => r.url.queryParameters['page']), ['1', '2']);
    expect(find.text('P2-19'), findsOneWidget);
  });

  testWidgets('empty state', (t) async {
    b.on('GET mobile/student/calls', {'data': [], 'current_page': 1, 'last_page': 1});
    await pump(t);
    expect(find.text('No calls yet'), findsOneWidget);
  });

  testWidgets('error shows copy and retry', (t) async {
    b.on('GET mobile/student/calls', {'message': 'x'}, status: 500);
    await pump(t);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    b.on('GET mobile/student/calls', {
      'data': [call('ended')],
      'current_page': 1,
      'last_page': 1,
    });
    await t.tap(find.text('Retry'));
    await t.pump();
    await t.pump();
    expect(find.text('Mother'), findsOneWidget);
  });
}
