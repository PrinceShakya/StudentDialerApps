import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'face_types.dart';

/// One NV21 camera frame and where the face is in it (upright coordinates).
/// Lives only in memory for the frame's few milliseconds; never written anywhere.
class CameraShot {
  const CameraShot(this.nv21, this.width, this.height, this.stride, this.rotation, this.face);
  final Uint8List nv21;
  final int width; // sensor orientation
  final int height;
  final int stride; // bytes per Y row
  final int rotation; // clockwise degrees from sensor to upright
  final Rect face;
}

/// Face centre within 25% of the frame centre and face width ≥ 30% of the frame.
bool faceInCircle(Rect face, Size frame) =>
    (face.center.dx - frame.width / 2).abs() <= frame.width * 0.25 &&
    (face.center.dy - frame.height / 2).abs() <= frame.height * 0.25 &&
    face.width >= frame.width * 0.3;

/// Clockwise degrees that turn a camera frame upright for the way the device is held.
int uprightRotation(CameraDescription cam, DeviceOrientation device) {
  final turn = switch (device) {
    DeviceOrientation.portraitUp => 0,
    DeviceOrientation.landscapeLeft => 90,
    DeviceOrientation.portraitDown => 180,
    DeviceOrientation.landscapeRight => 270,
  };
  return cam.lensDirection == CameraLensDirection.front
      ? (cam.sensorOrientation + turn) % 360
      : (cam.sensorOrientation - turn + 360) % 360;
}

/// Front camera → ML Kit face detection (eyes-open classification + tracking).
class CameraFaceSampler implements FaceSampler {
  CameraController? _camera;
  FaceDetector? _detector;
  StreamController<FaceFrame>? _out;
  final _clock = Stopwatch();
  bool _busy = false;
  final _ready = ValueNotifier(false);

  @override
  Stream<FaceFrame> start() {
    final out = _out = StreamController<FaceFrame>.broadcast();
    _open(out);
    return out.stream;
  }

  /// Opens camera and detector. [stop] may run during any await here (a quick "Cancel"), so
  /// the sampler only adopts them once fully started; otherwise it releases them itself.
  Future<void> _open(StreamController<FaceFrame> out) async {
    CameraController? cam;
    FaceDetector? detector;
    try {
      final cams = await availableCameras();
      if (out.isClosed) return;
      final front = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      cam = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      detector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableTracking: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      await cam.initialize();
      if (out.isClosed) throw StateError('stopped while starting');
      _clock.start();
      final d = detector;
      final c = cam;
      // Rotation from sensor to upright changes as the tablet turns (portrait or landscape).
      await cam.startImageStream((img) => _onImage(img, uprightRotation(front, c.value.deviceOrientation), out, d));
      if (out.isClosed) throw StateError('stopped while starting');
      _camera = cam;
      _detector = detector;
      _ready.value = true;
    } catch (e) {
      if (!out.isClosed) debugPrint('camera failed: $e');
      try {
        await cam?.dispose();
        await detector?.close();
      } catch (_) {}
    }
  }

  Future<void> _onImage(CameraImage img, int rotation, StreamController<FaceFrame> out, FaceDetector detector) async {
    if (_busy || out.isClosed || img.planes.length != 1) return; // nv21 arrives as one plane
    _busy = true;
    try {
      final plane = img.planes.first;
      final input = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(img.width.toDouble(), img.height.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(rotation) ?? InputImageRotation.rotation0deg,
          format: InputImageFormat.nv21,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
      final faces = await detector.processImage(input);
      final upright = rotation % 180 == 0
          ? Size(img.width.toDouble(), img.height.toDouble())
          : Size(img.height.toDouble(), img.width.toDouble());
      final f = faces.length == 1 ? faces.first : null;
      final sample = FaceSample(
        faceCount: faces.length,
        trackingId: f?.trackingId,
        leftEyeOpen: f?.leftEyeOpenProbability,
        rightEyeOpen: f?.rightEyeOpenProbability,
        inCircle: f != null && faceInCircle(f.boundingBox, upright),
        at: _clock.elapsed,
      );
      if (!out.isClosed) {
        out.add(
          FaceFrame(
            sample,
            f == null
                ? 'no-face'
                : CameraShot(plane.bytes, img.width, img.height, plane.bytesPerRow, rotation, f.boundingBox),
          ),
        );
      }
    } catch (e) {
      debugPrint('face detection failed: $e');
    } finally {
      _busy = false;
    }
  }

  @override
  Future<void> stop() async {
    final cam = _camera;
    final detector = _detector;
    _camera = null;
    _detector = null;
    _ready.value = false;
    await _out?.close(); // tells a still-starting _open to release what it opened
    try {
      if (cam != null && cam.value.isStreamingImages) await cam.stopImageStream();
      await cam?.dispose();
      await detector?.close();
    } catch (_) {}
  }

  @override
  Widget preview() => ValueListenableBuilder(
    valueListenable: _ready,
    builder: (context, ready, _) {
      final cam = _camera;
      if (!ready || cam == null) return const SizedBox.expand();
      final size = cam.value.previewSize!; // sensor orientation: long side is width
      final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: portrait ? size.height : size.width,
          height: portrait ? size.width : size.height,
          child: CameraPreview(cam),
        ),
      );
    },
  );
}
