import 'package:flutter_test/flutter_test.dart';
import 'package:sd_kiosk/face/blink_detector.dart';

import 'fake_face.dart';

void main() {
  late BlinkDetector d;
  setUp(() => d = BlinkDetector());

  test('open closed open passes', () {
    expect(d.add(sample(0)), BlinkState.faceFound);
    expect(d.add(sample(100, eyes: 0.5)), BlinkState.faceFound);
    expect(d.add(sample(200, eyes: 0.1)), BlinkState.eyesClosed);
    expect(d.add(sample(300, eyes: 0.5)), BlinkState.eyesClosed);
    expect(d.add(sample(400)), BlinkState.passed);
  });

  test('closed without prior open does not pass', () {
    expect(d.add(sample(0, eyes: 0.1)), BlinkState.searching);
    expect(d.add(sample(100)), BlinkState.faceFound);
    expect(d.add(sample(200)), BlinkState.faceFound);
  });

  test('face change resets', () {
    d.add(sample(0));
    d.add(sample(100, eyes: 0.1));
    expect(d.add(sample(200, id: 2)), BlinkState.faceFound); // a new face starts over, open
    expect(d.add(sample(300)), BlinkState.faceFound);
  });

  test('two faces resets', () {
    d.add(sample(0));
    d.add(sample(100, eyes: 0.1));
    expect(d.add(sample(200, faces: 2)), BlinkState.searching);
    expect(d.add(sample(300)), BlinkState.faceFound);
  });

  test('out of circle resets', () {
    d.add(sample(0));
    d.add(sample(100, eyes: 0.1));
    expect(d.add(sample(200, inCircle: false)), BlinkState.searching);
  });

  test('timeout fails after 6 s', () {
    d.add(sample(0));
    d.add(sample(3000, eyes: 0.1));
    expect(d.add(sample(6001)), BlinkState.failed);
    expect(d.add(sample(6100)), BlinkState.failed);
    d.reset();
    expect(d.add(sample(7000)), BlinkState.faceFound);
  });

  test('missing eye probabilities are ignored', () {
    d.add(sample(0));
    expect(d.add(sample(100, eyes: double.nan)), BlinkState.faceFound);
  });
}
