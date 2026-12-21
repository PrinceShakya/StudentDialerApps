import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';

Float32List v(List<double> xs) => Float32List.fromList(xs);

void main() {
  test('codec round-trips little-endian float32', () {
    final x = v([1.5, -2.25, 0]);
    final b64 = encodeEmbedding(x);
    final bytes = base64Decode(b64);
    expect(bytes.length, 12);
    expect(ByteData.sublistView(bytes).getFloat32(0, Endian.little), 1.5);
    expect(decodeEmbedding(b64), x);
  });

  test('l2normalize gives unit length', () {
    final n = l2normalize(v([3, 4]));
    expect(n[0], closeTo(0.6, 1e-6));
    expect(n[1], closeTo(0.8, 1e-6));
    expect(l2normalize(v([0, 0])), v([0, 0]));
  });

  test('average of identical vectors is that vector normalized', () {
    final a = average([
      v([3, 4]),
      v([3, 4]),
    ]);
    expect(a[0], closeTo(0.6, 1e-6));
    final b = average([
      v([1, 0]),
      v([0, 1]),
    ]);
    expect(b[0], closeTo(1 / sqrt2, 1e-6));
  });
}
