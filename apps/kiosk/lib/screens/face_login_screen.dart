import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../copy/kiosk_copy.dart';
import '../face/blink_detector.dart';
import '../face/embedding_codec.dart';
import '../face/face_matcher.dart';
import '../face/face_store.dart';
import '../face/face_types.dart';
import 'kiosk_layout.dart';

const _notRecognised = "We couldn't recognise you. Use your Student ID and PIN.";

/// Camera login: find one face, see it blink, then match it against the school's cached faces.
class FaceLoginScreen extends StatefulWidget {
  const FaceLoginScreen({
    super.key,
    required this.sampler,
    required this.embedder,
    required this.store,
    required this.login,
    required this.usePin,
  });
  final FaceSampler sampler;
  final FaceEmbedder embedder;
  final FaceStore store;

  /// Face login with the matched student code; throws [ApiException] when the server refuses.
  final Future<void> Function(String code) login;

  /// Back to the PIN form, with a message for why (null when the student chose it).
  final void Function(String? notice) usePin;

  @override
  State<FaceLoginScreen> createState() => _FaceLoginScreenState();
}

class _FaceLoginScreenState extends State<FaceLoginScreen> {
  final _blink = BlinkDetector();
  StreamSubscription<FaceFrame>? _sub;
  BlinkState _state = BlinkState.searching;
  bool _checking = false;
  bool _left = false;
  int _failures = 0;
  Timer? _giveUp;

  @override
  void initState() {
    super.initState();
    _sub = widget.sampler.start().listen(_onFrame);
    // Nobody blinked (walked away, camera failed): don't leave the camera running for the next student.
    _giveUp = Timer(const Duration(seconds: 30), () => _leave(null));
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    _stopCamera();
    super.dispose();
  }

  void _stopCamera() {
    if (_sub == null) return;
    _sub!.cancel();
    _sub = null;
    widget.sampler.stop();
  }

  void _leave(String? notice) {
    if (_left) return;
    _left = true;
    _giveUp?.cancel();
    _stopCamera();
    widget.usePin(notice);
  }

  Future<void> _onFrame(FaceFrame f) async {
    if (_checking || _left) return;
    final s = _blink.add(f.sample);
    if (s == BlinkState.failed) {
      if (++_failures >= 3) return _leave(_notRecognised);
      _blink.reset();
    }
    if (s != _state) setState(() => _state = s);
    if (s == BlinkState.passed) await _check(f);
  }

  Future<void> _check(FaceFrame f) async {
    _giveUp?.cancel();
    setState(() => _checking = true);
    final FaceMatch? match;
    try {
      final probe = l2normalize(await widget.embedder.embed(f));
      match = bestMatch(probe, widget.store.faces, threshold: widget.store.threshold);
    } catch (_) {
      return _leave(_notRecognised);
    }
    if (match == null) return _leave(_notRecognised);
    _stopCamera();
    try {
      await widget.login(match.studentCode);
    } on ApiException catch (e) {
      _leave(e.network || e.status == 429 ? kioskCopy(e) : _notRecognised);
    } catch (_) {
      _leave(_notRecognised);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final found = _state == BlinkState.faceFound || _state == BlinkState.eyesClosed;
    return KioskLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Look at the camera',
            textAlign: TextAlign.center,
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text('Keep your face inside the circle, then blink slowly.', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: found || _checking ? SdColors.teal : Colors.white, width: 6),
              ),
              child: ClipOval(child: widget.sampler.preview()),
            ),
          ),
          const SizedBox(height: 16),
          if (_checking)
            const Text(
              "Checking it's really you…",
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600),
            )
          else if (found) ...[
            const Text(
              'Face found',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600, color: SdColors.teal),
            ),
            const Text(
              'Step 2 of 2 · Blink',
              textAlign: TextAlign.center,
              style: TextStyle(color: SdColors.muted),
            ),
          ] else
            const Text(
              'Step 1 of 2 · Find your face',
              textAlign: TextAlign.center,
              style: TextStyle(color: SdColors.muted),
            ),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: () => _leave(null), child: const Text('Use Student ID and PIN instead')),
          const SizedBox(height: 12),
          const Text(
            'Your face is checked on this tablet only. No photo is saved.',
            textAlign: TextAlign.center,
            style: TextStyle(color: SdColors.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
