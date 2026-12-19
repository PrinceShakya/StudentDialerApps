import 'dart:async';

import 'package:flutter/widgets.dart';

/// Logs the student out after [limit] without a touch. Paused for the whole call.
class IdleTimer extends ChangeNotifier {
  IdleTimer({this.limit = const Duration(seconds: 30), required this.onIdle}) : secondsLeft = limit.inSeconds;

  final Duration limit;
  final VoidCallback onIdle;
  int secondsLeft;
  bool paused = false;
  Timer? _tick;
  bool _fired = false;

  void start() {
    _tick?.cancel();
    _fired = false;
    secondsLeft = limit.inSeconds;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    notifyListeners();
  }

  void touch() {
    if (_fired || secondsLeft == limit.inSeconds) return;
    secondsLeft = limit.inSeconds;
    notifyListeners();
  }

  void stop() {
    _tick?.cancel();
    _tick = null;
  }

  void _onTick() {
    if (paused || _fired) return;
    secondsLeft--;
    notifyListeners();
    if (secondsLeft <= 0) {
      _fired = true;
      stop();
      onIdle();
    }
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// Any pointer-down inside [child] counts as activity.
class IdleScope extends StatelessWidget {
  const IdleScope({super.key, required this.timer, required this.child});
  final IdleTimer timer;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => timer.touch(), child: child);
}
