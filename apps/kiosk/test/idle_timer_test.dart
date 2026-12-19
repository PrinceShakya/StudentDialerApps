import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_kiosk/session/idle_timer.dart';

void main() {
  test('counts down and fires once at 30 s', () {
    fakeAsync((a) {
      var fired = 0;
      final t = IdleTimer(onIdle: () => fired++)..start();
      expect(t.secondsLeft, 30);
      a.elapse(const Duration(seconds: 29));
      expect((t.secondsLeft, fired), (1, 0));
      a.elapse(const Duration(seconds: 1));
      expect((t.secondsLeft, fired), (0, 1));
      a.elapse(const Duration(seconds: 60));
      expect(fired, 1);
    });
  });

  test('touch resets to 30', () {
    fakeAsync((a) {
      var fired = 0;
      final t = IdleTimer(onIdle: () => fired++)..start();
      a.elapse(const Duration(seconds: 20));
      t.touch();
      expect(t.secondsLeft, 30);
      a.elapse(const Duration(seconds: 29));
      expect(fired, 0);
    });
  });

  test('idle is paused while paused flag set', () {
    fakeAsync((a) {
      var fired = 0;
      final t = IdleTimer(onIdle: () => fired++)..start();
      a.elapse(const Duration(seconds: 10));
      t.paused = true;
      a.elapse(const Duration(seconds: 60));
      expect((t.secondsLeft, fired), (20, 0));
      t.touch();
      t.paused = false;
      expect(t.secondsLeft, 30);
      a.elapse(const Duration(seconds: 30));
      expect(fired, 1);
    });
  });

  test('stop cancels', () {
    fakeAsync((a) {
      var fired = 0;
      final t = IdleTimer(onIdle: () => fired++)..start();
      t.stop();
      a.elapse(const Duration(seconds: 60));
      expect(fired, 0);
    });
  });

  testWidgets('IdleScope touch resets the timer', (tester) async {
    final t = IdleTimer(onIdle: () {})..start();
    addTearDown(t.stop);
    await tester.pumpWidget(IdleScope(timer: t, child: const SizedBox.expand()));
    await tester.pump(const Duration(seconds: 10));
    expect(t.secondsLeft, 20);
    await tester.tapAt(const Offset(10, 10));
    expect(t.secondsLeft, 30);
  });
}
