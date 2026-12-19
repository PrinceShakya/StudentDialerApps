import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_parent/api/parent_api.dart';
import 'package:sd_parent/models/child.dart';
import 'package:sd_parent/session/refill_controller.dart';

import 'fakes.dart';

void main() {
  late FakeBackend be;
  late List<Uri> opened;
  final child = Child.fromJson(childJson());

  RefillController make(ParentApi api) => RefillController(api, (u) async {
        opened.add(u);
        return true;
      });

  setUp(() {
    be = FakeBackend();
    opened = [];
    be.on('POST mobile/parent/children/7/refill', {'order_id': 55, 'checkout_url': 'https://portal.test/pay/55'}, status: 201);
  });

  void statuses(List<String> seq) {
    var i = 0;
    be.on('GET mobile/parent/refill-orders/55', null);
    be.routes['GET mobile/parent/refill-orders/55'] = (_) {
      final s = seq[i < seq.length ? i : seq.length - 1];
      i++;
      return jsonResponse({'status': s, 'amount': 100.0, 'credited_minutes': s == 'success' ? 60 : 0});
    };
  }

  test('start opens checkout and waits', () {
    fakeAsync((fa) {
      final c = make(be.api());
      c.start(child, 100);
      fa.flushMicrotasks();
      expect(opened, [Uri.parse('https://portal.test/pay/55')]);
      expect(c.phase, RefillPhase.inCheckout);
    });
  });

  test('success after two pending polls', () {
    fakeAsync((fa) {
      statuses(['pending', 'processing', 'success']);
      final c = make(be.api());
      c.start(child, 100);
      fa.flushMicrotasks();
      c.onAppResumed();
      fa.flushMicrotasks();
      expect(c.phase, RefillPhase.polling);
      fa.elapse(const Duration(seconds: 7));
      expect(c.phase, RefillPhase.success);
      expect(c.creditedMinutes, 60);
      expect(c.amount, 100.0);
      fa.elapse(const Duration(seconds: 30));
      expect(be.requests.where((r) => r.method == 'GET').length, 3);
    });
  });

  test('failed status shows failed', () {
    fakeAsync((fa) {
      statuses(['failed']);
      final c = make(be.api());
      c.start(child, 100);
      fa.flushMicrotasks();
      c.onAppResumed();
      fa.flushMicrotasks();
      expect(c.phase, RefillPhase.failed);
    });
  });

  test('pending after polling window shows not-confirmed copy', () {
    fakeAsync((fa) {
      statuses(['pending']);
      final c = make(be.api());
      c.start(child, 100);
      fa.flushMicrotasks();
      c.onAppResumed();
      fa.elapse(const Duration(minutes: 2, seconds: 5));
      expect(c.phase, RefillPhase.notConfirmed);
      final n = be.requests.length;
      fa.elapse(const Duration(minutes: 1));
      expect(be.requests.length, n);
    });
  });

  test('resume without checkout does nothing', () {
    fakeAsync((fa) {
      final c = make(be.api());
      c.onAppResumed();
      fa.flushMicrotasks();
      expect(c.phase, RefillPhase.idle);
      expect(be.requests, isEmpty);
    });
  });

  test('refill_disabled shows error copy and never opens checkout', () {
    fakeAsync((fa) {
      be.on('POST mobile/parent/children/7/refill', {'error': 'refill_disabled'}, status: 403);
      final c = make(be.api());
      c.start(child, 100);
      fa.flushMicrotasks();
      expect(c.phase, RefillPhase.error);
      expect(c.errorText, "Online recharge isn't available for this school.");
      expect(opened, isEmpty);
    });
  });

  test('polls while in checkout and succeeds without a resume (iOS sheet close)', () {
    fakeAsync((fa) {
      statuses(['pending', 'success']);
      final c = make(be.api());
      c.start(child, 100);
      fa.elapse(const Duration(seconds: 4));
      expect(c.phase, RefillPhase.success);
    });
  });

  test('checkout without a return ends as not confirmed after the checkout window', () {
    fakeAsync((fa) {
      statuses(['pending']);
      final c = make(be.api());
      c.start(child, 100);
      fa.elapse(const Duration(minutes: 14));
      expect(c.phase, RefillPhase.inCheckout);
      fa.elapse(const Duration(minutes: 2));
      expect(c.phase, RefillPhase.notConfirmed);
    });
  });
}
