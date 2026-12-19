import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

void main() {
  final item = {'label': 'Mother', 'kind': 'video', 'status': 'ended', 'rung_at': '2026-12-18T10:08:00Z', 'billed_seconds': 137, 'cost': 4.5};

  test('call page parses top-level and meta pagination', () {
    final top = CallPage.fromJson({'data': [item], 'current_page': 1, 'last_page': 3});
    expect(top.items.single.label, 'Mother');
    expect(top.items.single.billedSeconds, 137);
    expect(top.lastPage, 3);
    final meta = CallPage.fromJson({'data': [], 'meta': {'current_page': 2, 'last_page': 2}});
    expect(meta.currentPage, 2);
  });

  test('statusLabel maps every status and passes unknown through', () {
    for (final s in ['ended', 'ended_no_balance', 'missed', 'declined', 'failed', 'ringing', 'answered']) {
      expect(statusLabels.containsKey(s), isTrue, reason: s);
    }
    expect(statusLabel('missed'), 'Missed');
    expect(statusLabel('weird'), 'weird');
  });
}
