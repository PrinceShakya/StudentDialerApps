import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../copy/kiosk_copy.dart';
import '../face/blink_detector.dart';
import '../face/embedding_codec.dart';
import '../face/face_types.dart';

/// Turns face login on: 5 open-eyed single-face frames, averaged on the tablet; only the
/// embedding is uploaded.
class FaceEnrollScreen extends StatefulWidget {
  const FaceEnrollScreen({
    super.key,
    required this.sampler,
    required this.embedder,
    required this.api,
    required this.onDone,
  });
  final FaceSampler sampler;
  final FaceEmbedder embedder;
  final StudentApi api;
  final VoidCallback onDone;

  @override
  State<FaceEnrollScreen> createState() => _FaceEnrollScreenState();
}

class _FaceEnrollScreenState extends State<FaceEnrollScreen> {
  static const _needed = 5;
  static const _spacing = Duration(milliseconds: 300);

  final _shots = <Float32List>[];
  StreamSubscription<FaceFrame>? _sub;
  Duration? _lastAt;
  bool _busy = false;
  bool _saved = false;
  String? _error;
  Timer? _close;
  String? _problem = 'Move your face into the circle'; // null = face is good

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _stop();
    _close?.cancel();
    super.dispose();
  }

  void _begin() {
    _shots.clear();
    _lastAt = null;
    _error = null;
    _sub = widget.sampler.start().listen(_onFrame);
  }

  void _stop() {
    if (_sub == null) return;
    _sub!.cancel();
    _sub = null;
    widget.sampler.stop();
  }

  bool _usable(FaceSample s) =>
      s.faceCount == 1 &&
      s.inCircle &&
      (s.leftEyeOpen ?? 0) >= BlinkDetector.open &&
      (s.rightEyeOpen ?? 0) >= BlinkDetector.open &&
      (_lastAt == null || s.at - _lastAt! >= _spacing);

  static String? _problemOf(FaceSample s) {
    if (s.faceCount == 0 || !s.inCircle) return 'Move your face into the circle';
    if (s.faceCount > 1) return 'Only one face, please';
    if ((s.leftEyeOpen ?? 0) < BlinkDetector.open || (s.rightEyeOpen ?? 0) < BlinkDetector.open) {
      return 'Keep your eyes open';
    }
    return null;
  }

  Future<void> _onFrame(FaceFrame f) async {
    final problem = _problemOf(f.sample);
    if (problem != _problem && mounted) setState(() => _problem = problem);
    if (_busy || _shots.length >= _needed || !_usable(f.sample)) return;
    _busy = true;
    _lastAt = f.sample.at;
    try {
      _shots.add(await widget.embedder.embed(f));
    } catch (_) {
      // Skip a frame the model couldn't read; the next one is a few ms away.
    }
    _busy = false;
    if (!mounted) return;
    setState(() {});
    if (_shots.length == _needed) await _upload();
  }

  Future<void> _upload() async {
    _stop();
    try {
      await widget.api.enrollFace(encodeEmbedding(average(_shots)), FaceModelSpec.version);
      if (!mounted) return;
      setState(() => _saved = true);
      _close = Timer(const Duration(seconds: 2), widget.onDone);
    } catch (e) {
      if (mounted) setState(() => _error = kioskCopy(e));
    }
  }

  void _retry() => setState(_begin);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: GlassBackdrop(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: GlassPanel(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Turn on face login',
                      textAlign: TextAlign.center,
                      style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Look at the camera. We'll take 5 quick pictures to learn your face.",
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        width: 300,
                        height: 300,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _saved || _problem == null ? faceRingOk : faceRingBad, width: 6),
                        ),
                        child: _saved
                            ? const Icon(Icons.check_circle, color: SdColors.teal, size: 120)
                            : ClipOval(child: widget.sampler.preview()),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_saved)
                      const Text(
                        'Face login is on. Next time, just look at the camera.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w600),
                      )
                    else if (_error != null) ...[
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: SdColors.signalText),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _retry, child: const Text('Try again')),
                    ] else
                      Text(
                        '${_shots.length} of $_needed',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: sdMono, fontSize: 20),
                      ),
                    const SizedBox(height: 12),
                    if (!_saved) OutlinedButton(onPressed: widget.onDone, child: const Text('Cancel')),
                    const SizedBox(height: 12),
                    const Text(
                      'No photo is saved, only a face code your school checks.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SdColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
