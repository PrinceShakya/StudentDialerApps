import 'face_types.dart';

enum BlinkState { searching, faceFound, eyesClosed, passed, failed }

/// Liveness: the same tracked face, alone and inside the circle, goes eyes open → closed → open
/// within [window] of being found. A printed photo can't blink.
class BlinkDetector {
  BlinkDetector({this.window = const Duration(seconds: 6)});
  final Duration window;

  static const open = 0.8;
  static const closed = 0.2;

  BlinkState state = BlinkState.searching;
  int? _face;
  Duration? _foundAt;

  void reset() {
    state = BlinkState.searching;
    _face = null;
    _foundAt = null;
  }

  BlinkState add(FaceSample s) {
    if (state == BlinkState.passed || state == BlinkState.failed) return state;
    if (s.faceCount != 1 || !s.inCircle || s.trackingId == null) {
      reset();
      return state;
    }
    if (s.trackingId != _face) reset();
    final l = s.leftEyeOpen, r = s.rightEyeOpen;
    if (l == null || r == null || l.isNaN || r.isNaN) return state;

    if (_foundAt != null && s.at - _foundAt! > window) return state = BlinkState.failed;
    final isOpen = l >= open && r >= open;
    final isClosed = l <= closed && r <= closed;
    switch (state) {
      case BlinkState.searching when isOpen:
        _face = s.trackingId;
        _foundAt = s.at;
        state = BlinkState.faceFound;
      case BlinkState.faceFound when isClosed:
        state = BlinkState.eyesClosed;
      case BlinkState.eyesClosed when isOpen:
        state = BlinkState.passed;
      default:
    }
    return state;
  }
}
