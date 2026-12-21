import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../api/kiosk_api.dart';
import 'face_types.dart';

/// A student who turned face login on. The face itself stays on the server, which does the matching.
class StoredFace {
  const StoredFace({required this.studentId, required this.studentCode, required this.modelVersion});
  final int studentId;
  final String studentCode;
  final String modelVersion;
}

/// Which students of the school have face login on, cached in [file] and kept in step with the
/// server by [sync]. Only decides whether "Log in with face" is offered; holds no faces.
class FaceStore extends ChangeNotifier {
  FaceStore(this.file, this.api);
  final File file;
  final DeviceApi api;

  final Map<int, StoredFace> _all = {};
  String? _since;
  /// Faces from the current model only.
  List<StoredFace> get faces => [
    for (final f in _all.values)
      if (f.modelVersion == FaceModelSpec.version) f,
  ];

  bool get isEmpty => faces.isEmpty;

  Future<void> load() async {
    _all.clear();
    _since = null;
    try {
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      _since = j['since'] as String?;
      for (final f in j['faces'] as List) {
        final m = f as Map<String, dynamic>;
        final id = (m['student_id'] as num).toInt();
        _all[id] = StoredFace(
          studentId: id,
          studentCode: m['student_code'] as String,
          modelVersion: m['model_version'] as String,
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
      );
    }
    s.deleted.forEach(_all.remove);
    _since = s.serverTime;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'since': _since,
        'faces': [
          for (final f in _all.values)
            {
              'student_id': f.studentId,
              'student_code': f.studentCode,
              'model_version': f.modelVersion,
            },
        ],
      }),
      flush: true,
    );
    await tmp.rename(file.path);
  }
}
