import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:sd_core/sd_core.dart';

import 'app_harness.dart';
import 'fakes.dart';

Map<String, dynamic> call(String status, {String label = 'Mother', String kind = 'audio', int secs = 0, double cost = 0, int student = 7}) => {
      'label': label,
      'kind': kind,
      'status': status,
      'rung_at': '2026-12-19T04:30:00.000000Z',
      'billed_seconds': secs,
      'cost': cost,
      'student_id': student,
    };

void main() {
  late FakeBackend be;
  setUp(() {
    be = FakeBackend();
    be.on('GET mobile/parent/children', {'children': [childJson(), childJson(id: 8, name: 'Diya Sharma')]});
  });

  Future<void> open(WidgetTester t) async {
    await pumpSignedIn(t, be);
    await t.tap(find.text('Calls'));
    await t.pumpAndSettle();
  }

  testWidgets('status labels map per table', (t) async {
    be.on('GET mobile/parent/calls', {
      'data': [
        call('ended', label: 'A', secs: 125, cost: 3.75),
        call('ended_no_balance', label: 'B', secs: 60),
        call('missed', label: 'C'),
        call('declined', label: 'D'),
        call('failed', label: 'E'),
        call('ringing', label: 'F'),
      ],
      'current_page': 1,
      'last_page': 1,
    });
    await open(t);
    for (final l in ['Answered', 'Cut off (balance)', 'Missed', 'Declined', 'Failed', 'In progress']) {
      expect(find.textContaining(l), findsOneWidget, reason: l);
    }
    expect(find.textContaining('2:05'), findsOneWidget);
    expect(find.textContaining('₹ 3.75'), findsOneWidget);
    final when = DateFormat('d MMM, h:mm a').format(DateTime.parse('2026-12-19T04:30:00Z').toLocal());
    expect(find.textContaining(when), findsNWidgets(6));
  });

  testWidgets('missed row highlighted', (t) async {
    be.on('GET mobile/parent/calls', {'data': [call('missed', label: 'C'), call('ended', label: 'A', secs: 5)], 'current_page': 1, 'last_page': 1});
    await open(t);
    final missed = t.widget<Text>(find.textContaining('Missed'));
    expect(missed.style?.color, SdColors.signalText);
    final ok = t.widget<Text>(find.textContaining('Answered'));
    expect(ok.style?.color, isNot(SdColors.signalText));
  });

  testWidgets('loads next page on scroll and stops at last page', (t) async {
    var served = <String>[];
    be.routes['GET mobile/parent/calls'] = (r) {
      final p = int.parse(r.url.queryParameters['page']!);
      served.add('$p');
      return jsonResponse({
        'data': List.generate(20, (i) => call('ended', label: 'P$p-$i', secs: 1)),
        'current_page': p,
        'last_page': 2,
      });
    };
    await open(t);
    expect(served, ['1']);
    await t.drag(find.byType(Scrollable).last, const Offset(0, -6000));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).last, const Offset(0, -6000));
    await t.pumpAndSettle();
    expect(served, ['1', '2']);
    expect(find.text('P2-19'), findsOneWidget);
  });

  testWidgets('child filter passes student_id', (t) async {
    be.on('GET mobile/parent/calls', {'data': [], 'current_page': 1, 'last_page': 1});
    await open(t);
    expect(find.text('No calls yet'), findsOneWidget);
    expect(be.last.url.queryParameters.containsKey('student_id'), isFalse);
    await t.tap(find.widgetWithText(ChoiceChip, 'Diya Sharma'));
    await t.pumpAndSettle();
    expect(be.last.url.queryParameters['student_id'], '8');
  });
}
