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
  });

  final ParentApi api;
  final Future<bool> Function(Uri) openCheckout;
  final Duration pollEvery;
  final Duration pollFor;

  RefillPhase phase = RefillPhase.idle;
  double amount = 0;
  int creditedMinutes = 0;
  String? errorText;
  int? _orderId;
  bool _disposed = false;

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
        _set(RefillPhase.error);
      }
    } catch (e) {
      errorText = errorCopy(e);
      _set(RefillPhase.error);
    }
  }

  /// Called when the app returns from the checkout tab.
  Future<void> onAppResumed() async {
    if (phase != RefillPhase.inCheckout || _orderId == null) return;
    _set(RefillPhase.polling);
    var waited = Duration.zero;
    while (!_disposed) {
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
      if (waited >= pollFor) return _set(RefillPhase.notConfirmed);
      await Future<void>.delayed(pollEvery);
      waited += pollEvery;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
