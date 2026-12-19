import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../api/kiosk_api.dart';
import 'embedding_codec.dart';
import 'face_matcher.dart';
import 'face_types.dart';

/// The school's opted-in face embeddings, cached on the tablet in [file] and kept in step
/// with the server by [sync]. Never holds a photo.
class FaceStore extends ChangeNotifier {
  FaceStore(this.file, this.api);
  final File file;
  final DeviceApi api;

  final Map<int, StoredFace> _all = {};
  String? _since;
  double threshold = 0.80;

  /// Faces from the current model only.
  List<StoredFace> get faces => [
    for (final f in _all.values)
      if (f.modelVersion == FaceModelSpec.version) f,
  ];

  bool get isEmpty => faces.isEmpty;

  Future<void> load() async {
    _all.clear();
    _since = null;
    threshold = 0.80;
    try {
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      _since = j['since'] as String?;
      threshold = (j['threshold'] as num?)?.toDouble() ?? 0.80;
      for (final f in j['faces'] as List) {
        final m = f as Map<String, dynamic>;
        final id = (m['student_id'] as num).toInt();
        _all[id] = StoredFace(
          studentId: id,
          studentCode: m['student_code'] as String,
          modelVersion: m['model_version'] as String,
          embedding: decodeEmbedding(m['embedding'] as String),
        );
      }
    } catch (_) {
      // Missing or corrupt cache: start empty; the next sync refills it from scratch.
      _all.clear();
      _since = null;
    }
    notifyListeners();
  }

  /// Forgets everything, on disk too; the next [sync] refetches from scratch.
  Future<void> clear() async {
    _all.clear();
    _since = null;
    threshold = 0.80;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
    notifyListeners();
  }

  Future<void>? _syncing;

  /// Throws [ApiException]; the cache is unchanged on failure. Overlapping calls share one request.
  Future<void> sync() => _syncing ??= _sync().whenComplete(() => _syncing = null);

  Future<void> _sync() async {
    final s = await api.faceEmbeddings(since: _since);
    for (final f in s.faces) {
      _all[f.studentId] = StoredFace(
        studentId: f.studentId,
        studentCode: f.studentCode,
        modelVersion: f.modelVersion,
        embedding: decodeEmbedding(f.embedding),
      );
    }
    s.deleted.forEach(_all.remove);
    _since = s.serverTime;
    threshold = s.threshold;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'since': _since,
        'threshold': threshold,
        'faces': [
          for (final f in _all.values)
            {
              'student_id': f.studentId,
              'student_code': f.studentCode,
              'model_version': f.modelVersion,
              'embedding': encodeEmbedding(f.embedding),
            },
        ],
      }),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}
