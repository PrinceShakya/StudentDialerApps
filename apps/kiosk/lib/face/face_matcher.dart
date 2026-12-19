import 'dart:typed_data';

class StoredFace {
  const StoredFace({
    required this.studentId,
    required this.studentCode,
    required this.modelVersion,
    required this.embedding,
  });
  final int studentId;
  final String studentCode;
  final String modelVersion;
  final Float32List embedding;
}

class FaceMatch {
  const FaceMatch(this.studentCode, this.score);
  final String studentCode;
  final double score;
}

/// Cosine match of a unit-length [probe]. Null when nobody reaches [threshold], or when the
/// runner-up is within [margin] of the best (siblings, twins): those students use their PIN.
FaceMatch? bestMatch(Float32List probe, List<StoredFace> faces, {required double threshold, double margin = 0.05}) {
  FaceMatch? best;
  var second = -1.0;
  for (final f in faces) {
    if (f.embedding.length != probe.length) continue;
    var dot = 0.0;
    for (var i = 0; i < probe.length; i++) {
      dot += probe[i] * f.embedding[i];
    }
    if (best == null || dot > best.score) {
      if (best != null) second = best.score;
      best = FaceMatch(f.studentCode, dot);
    } else if (dot > second) {
      second = dot;
    }
  }
  if (best == null || best.score < threshold || best.score - second < margin) return null;
  return best;
}
