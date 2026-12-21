import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// The on-device face model's contract. Swapping the model file means changing only this.
abstract final class FaceModelSpec {
  static const version = 'auraface-v1-512'; // fal AuraFace-v1, Apache-2.0 (int8 TFLite by Kinglord1090)
  static const inputSize = 112;
  static const dims = 512;
  static const mean = 127.5;
  static const std = 127.5;
}

/// Ring around the camera circle: green when the face is good to use, red when not.
const faceRingOk = Color(0xFF2E9E5B);
const faceRingBad = Color(0xFFD64545);

/// What the face detector saw in one camera frame.
class FaceSample {
  const FaceSample({
    required this.faceCount,
    required this.trackingId,
    required this.leftEyeOpen,
    required this.rightEyeOpen,
    required this.inCircle,
    required this.at,
  });
  final int faceCount;
  final int? trackingId;
  final double? leftEyeOpen;
  final double? rightEyeOpen;
  final bool inCircle;

  /// Frame time since the camera started.
  final Duration at;
}

/// A sample plus the camera image it came from; only the embedder looks at [image].
class FaceFrame {
  const FaceFrame(this.sample, this.image);
  final FaceSample sample;
  final Object image;
}

abstract class FaceSampler {
  Stream<FaceFrame> start();
  Future<void> stop();
  Widget preview();
}

abstract class FaceEmbedder {
  /// Raw (not normalized) embedding of the single face in [frame].
  Future<Float32List> embed(FaceFrame frame);
}
