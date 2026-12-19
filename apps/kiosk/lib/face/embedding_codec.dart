import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// base64 of little-endian float32, the wire format the backend stores.
String encodeEmbedding(Float32List v) {
  final b = ByteData(v.length * 4);
  for (var i = 0; i < v.length; i++) {
    b.setFloat32(i * 4, v[i], Endian.little);
  }
  return base64Encode(b.buffer.asUint8List());
}

Float32List decodeEmbedding(String b64) {
  final b = ByteData.sublistView(base64Decode(b64));
  return Float32List.fromList([for (var i = 0; i + 4 <= b.lengthInBytes; i += 4) b.getFloat32(i, Endian.little)]);
}

Float32List l2normalize(Float32List v) {
  var sum = 0.0;
  for (final x in v) {
    sum += x * x;
  }
  final n = sqrt(sum);
  return n == 0 ? Float32List.fromList(v) : Float32List.fromList([for (final x in v) x / n]);
}

/// Element-wise mean of [vs], L2-normalized.
Float32List average(List<Float32List> vs) {
  final out = Float32List(vs.first.length);
  for (final v in vs) {
    for (var i = 0; i < out.length; i++) {
      out[i] += v[i] / vs.length;
    }
  }
  return l2normalize(out);
}
