import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/child.dart';

enum RefillPhase { idle, starting, inCheckout, polling, success, failed, notConfirmed, error }

/// Hosted-checkout recharge. Success comes only from the server's order status.
class RefillController extends ChangeNotifier {
  RefillController(
    this.api,
    this.openCheckout, {
    this.pollEvery = const Duration(seconds: 3),
    this.pollFor = const Duration(minutes: 2),
    this.checkoutFor = const Duration(minutes: 15),
  });

  final ParentApi api;
  final Future<bool> Function(Uri) openCheckout;
  final Duration pollEvery;
  final Duration pollFor;

  /// How long to keep checking while the payment page may still be open.
  final Duration checkoutFor;

  RefillPhase phase = RefillPhase.idle;
  double amount = 0;
  int creditedMinutes = 0;
  String? errorText;
  int? _orderId;
  bool _disposed = false;
  Duration _waited = Duration.zero;
  Duration _limit = Duration.zero;
  Timer? _timer;
  Completer<void>? _sleep;

  void _set(RefillPhase p) {
    phase = p;
    if (!_disposed) notifyListeners();
  }

  Future<void> start(Child c, double amount) async {
    this.amount = amount;
    errorText = null;
    _set(RefillPhase.starting);
    try {
      final s = await api.startRefill(c.id, amount);
      _orderId = s.orderId;
      _set(RefillPhase.inCheckout);
      if (!await openCheckout(s.checkoutUrl)) {
        errorText = 'Could not open the payment page. Please try again.';
        return _set(RefillPhase.error);
      }
      // Poll from now: on iOS, closing the in-app Safari sheet sends no resume event.
      _waited = Duration.zero;
      _limit = checkoutFor;
      _poll();
    } catch (e) {
      errorText = errorCopy(e);
      _set(RefillPhase.error);
    }
  }

  /// The parent is back from checkout (app resumed, or "I've finished paying"):
  /// give the server [pollFor] more to confirm.
  void onAppResumed() {
    if (phase != RefillPhase.inCheckout || _orderId == null) return;
    _limit = _waited + pollFor;
    _set(RefillPhase.polling);
  }

  Future<void> _poll() async {
    while (!_disposed && (phase == RefillPhase.inCheckout || phase == RefillPhase.polling)) {
      try {
        final s = await api.refillStatus(_orderId!);
        if (s.status == 'success') {
          amount = s.amount;
          creditedMinutes = s.creditedMinutes;
          return _set(RefillPhase.success);
        }
        if (s.status == 'failed') return _set(RefillPhase.failed);
      } catch (_) {
        // Network blips: keep polling until the window closes.
      }
      if (_waited >= _limit) return _set(RefillPhase.notConfirmed);
      final sleep = _sleep = Completer<void>();
      _timer = Timer(pollEvery, sleep.complete);
      await sleep.future;
      _waited += pollEvery;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    if (_sleep?.isCompleted == false) _sleep!.complete();
    super.dispose();
  }
}
