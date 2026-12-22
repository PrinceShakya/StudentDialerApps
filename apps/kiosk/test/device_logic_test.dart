import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sd_kiosk/face/camera_face_sampler.dart';
import 'package:sd_kiosk/face/face_types.dart';
import 'package:sd_kiosk/face/tflite_face_embedder.dart';
import 'package:sd_kiosk/kiosk/kiosk_lock.dart';

/// NV21 frame: Y plane then interleaved V/U at half resolution.
Uint8List nv21(int w, int h, int Function(int x, int y) luma) {
  final b = Uint8List(w * h + w * h ~/ 2)..fillRange(w * h, w * h + w * h ~/ 2, 128);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      b[y * w + x] = luma(x, y);
    }
  }
  return b;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('upright rotation follows how the tablet is held', () {
    const front = CameraDescription(name: 'f', lensDirection: CameraLensDirection.front, sensorOrientation: 270);
    const back = CameraDescription(name: 'b', lensDirection: CameraLensDirection.back, sensorOrientation: 90);
    expect(uprightRotation(front, DeviceOrientation.portraitUp), 270);
    expect(uprightRotation(front, DeviceOrientation.landscapeLeft), 0);
    expect(uprightRotation(front, DeviceOrientation.landscapeRight), 180);
    expect(uprightRotation(back, DeviceOrientation.portraitUp), 90);
    expect(uprightRotation(back, DeviceOrientation.landscapeLeft), 0);
  });

  group('faceInput', () {
    test('grey frame normalizes to (128 − mean) / std and has model shape', () {
      final shot = CameraShot(nv21(40, 30, (_, _) => 128), 40, 30, 40, 0, const Rect.fromLTWH(10, 5, 20, 20));
      final v = faceInput(shot);
      const s = FaceModelSpec.inputSize;
      expect(v.length, s * s * 3);
      expect(v.every((x) => (x - 0.5 / FaceModelSpec.std).abs() < 1e-6), isTrue);
    });

    test('white and black pixels hit the ends of the range', () {
      final white = faceInput(
        CameraShot(nv21(16, 16, (_, _) => 255), 16, 16, 16, 0, const Rect.fromLTWH(0, 0, 16, 16)),
      );
      expect(white.first, closeTo(1.0, 1e-6));
      final black = faceInput(CameraShot(nv21(16, 16, (_, _) => 0), 16, 16, 16, 0, const Rect.fromLTWH(0, 0, 16, 16)));
      expect(black.first, closeTo(-1.0, 1e-6));
    });

    test('rotation maps upright coordinates back to the sensor', () {
      // Sensor 40×20, bright left half. Rotated 90° the bright half is on top.
      final frame = nv21(40, 20, (x, _) => x < 20 ? 255 : 0);
      final up = faceInput(CameraShot(frame, 40, 20, 40, 90, const Rect.fromLTWH(0, 0, 20, 40)));
      const s = FaceModelSpec.inputSize;
      double at(int x, int y) => up[(y * s + x) * 3];
      expect(at(s ~/ 2, 5), greaterThan(0.9)); // top row: bright
      expect(at(s ~/ 2, s - 5), lessThan(-0.9)); // bottom row: dark
    });

    test('row stride padding is skipped', () {
      // width 8, stride 12: pad bytes are 0, real pixels 200
      final b = Uint8List(12 * 8 + 12 * 4)..fillRange(12 * 8, 12 * 8 + 12 * 4, 128);
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 12; x++) {
          b[y * 12 + x] = x < 8 ? 200 : 0;
        }
      }
      final v = faceInput(CameraShot(b, 8, 8, 12, 0, const Rect.fromLTWH(0, 0, 8, 8)));
      expect(v.every((x) => (x - (200 - FaceModelSpec.mean) / FaceModelSpec.std).abs() < 1e-6), isTrue);
    });
  });

  test('faceInCircle needs a centred face at least 30% of the frame wide', () {
    const frame = Size(480, 640);
    expect(faceInCircle(const Rect.fromLTWH(160, 220, 160, 200), frame), isTrue);
    expect(faceInCircle(const Rect.fromLTWH(200, 260, 80, 100), frame), isFalse); // too small/far
    expect(faceInCircle(const Rect.fromLTWH(0, 0, 160, 200), frame), isFalse); // off centre
  });

  group('KioskLock', () {
    const channel = MethodChannel('sd/kiosk');
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );

    test('enable returns what the platform says', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (c) async => c.method == 'enable',
      );
      expect(await KioskLock.enable(), isTrue);
    });

    test('enable is false when the platform side is missing or fails', () async {
      expect(await KioskLock.enable(), isFalse);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (c) async => throw PlatformException(code: 'x'),
      );
      expect(await KioskLock.enable(), isFalse);
    });
  });
}
