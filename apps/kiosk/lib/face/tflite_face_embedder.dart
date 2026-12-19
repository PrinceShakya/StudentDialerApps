import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_litert/flutter_litert.dart';

import 'camera_face_sampler.dart';
import 'face_types.dart';

/// Square crop around the face (+10% margin), upright, resized to the model's input and
/// normalized, read straight from the NV21 frame. Returns [inputSize]² × 3 RGB floats.
Float32List faceInput(CameraShot s) {
  const n = FaceModelSpec.inputSize;
  final side = max(s.face.width, s.face.height) * 1.2;
  final left = s.face.center.dx - side / 2;
  final top = s.face.center.dy - side / 2;
  final upW = s.rotation % 180 == 0 ? s.width : s.height;
  final upH = s.rotation % 180 == 0 ? s.height : s.width;
  final uv = s.stride * s.height;
  final out = Float32List(n * n * 3);
  var i = 0;
  for (var oy = 0; oy < n; oy++) {
    for (var ox = 0; ox < n; ox++) {
      final x = (left + (ox + 0.5) * side / n).floor().clamp(0, upW - 1);
      final y = (top + (oy + 0.5) * side / n).floor().clamp(0, upH - 1);
      final (sx, sy) = switch (s.rotation) {
        90 => (y, s.height - 1 - x),
        180 => (s.width - 1 - x, s.height - 1 - y),
        270 => (s.width - 1 - y, x),
        _ => (x, y),
      };
      final yy = s.nv21[sy * s.stride + sx];
      final p = uv + (sy >> 1) * s.stride + (sx & ~1);
      final v = s.nv21[p] - 128;
      final u = s.nv21[p + 1] - 128;
      for (final c in [yy + 1.402 * v, yy - 0.344 * u - 0.714 * v, yy + 1.772 * u]) {
        out[i++] = (c.clamp(0, 255) - FaceModelSpec.mean) / FaceModelSpec.std;
      }
    }
  }
  return out;
}

/// Runs the face-embedding model bundled at [asset].
class TfliteFaceEmbedder implements FaceEmbedder {
  TfliteFaceEmbedder._(this._interpreter);
  final Interpreter _interpreter;

  static const asset = 'assets/models/face_embedding.tflite';

  /// Null when the model file isn't bundled: face login is then hidden.
  static Future<TfliteFaceEmbedder?> load() async {
    try {
      return TfliteFaceEmbedder._(await Interpreter.fromAsset(asset));
    } catch (e) {
      debugPrint('face model unavailable ($asset): $e');
      return null;
    }
  }

  @override
  Future<Float32List> embed(FaceFrame frame) async {
    final shot = frame.image;
    if (shot is! CameraShot) throw StateError('no face in frame');
    const n = FaceModelSpec.inputSize;
    final input = faceInput(shot).reshape([1, n, n, 3]);
    final output = [List<double>.filled(FaceModelSpec.dims, 0)];
    _interpreter.run(input, output);
    return Float32List.fromList(output.first);
  }
}
