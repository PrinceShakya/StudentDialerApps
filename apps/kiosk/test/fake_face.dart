import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:sd_kiosk/face/face_types.dart';

FaceSample sample(int ms, {double eyes = 1, int faces = 1, int? id = 1, bool inCircle = true}) => FaceSample(
  faceCount: faces,
  trackingId: id,
  leftEyeOpen: eyes,
  rightEyeOpen: eyes,
  inCircle: inCircle,
  at: Duration(milliseconds: ms),
);

class FakeSampler implements FaceSampler {
  final _c = StreamController<FaceFrame>.broadcast(sync: true);
  int starts = 0;
  int stops = 0;

  void send(FaceSample s, [Object image = 'img']) => _c.add(FaceFrame(s, image));

  /// open → closed → open, 100 ms apart from [t0].
  void blink({int t0 = 0, int id = 1}) {
    send(sample(t0, id: id));
    send(sample(t0 + 100, eyes: 0.1, id: id));
    send(sample(t0 + 200, id: id), 'probe');
  }

  @override
  Stream<FaceFrame> start() {
    starts++;
    return _c.stream;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Widget preview() => const SizedBox.expand();
}

class FakeEmbedder implements FaceEmbedder {
  FakeEmbedder(this.out);
  List<double> out;
  final seen = <Object>[];

  /// Per-call outputs, used before falling back to [out].
  final queue = <List<double>>[];

  @override
  Future<Float32List> embed(FaceFrame frame) async {
    seen.add(frame.image);
    return Float32List.fromList(queue.isNotEmpty ? queue.removeAt(0) : out);
  }
}
