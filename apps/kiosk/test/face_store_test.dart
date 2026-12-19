import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sd_kiosk/face/embedding_codec.dart';
import 'package:sd_kiosk/face/face_store.dart';
import 'package:sd_kiosk/face/face_types.dart';

import 'fakes.dart';

Map<String, dynamic> remote(int id, String code, {String version = FaceModelSpec.version, double x = 1}) => {
  'student_id': id,
  'student_code': code,
  'embedding': encodeEmbedding(Float32List.fromList([x, 0])),
  'model_version': version,
  'updated_at': 'x',
};

void main() {
  late Directory dir;
  late FakeBackend b;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('faces');
    b = FakeBackend();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  File file() => File('${dir.path}/faces.json');

  test('store sync upserts, deleted ids are removed on sync, cursor advances', () async {
    b.on('GET device/face-embeddings', {
      'embeddings': [remote(1, 'A'), remote(2, 'B'), remote(3, 'C')],
      'deleted': [],
      'server_time': 't1',
      'match_threshold': 0.85,
    });
    final s = FaceStore(file(), b.device());
    await s.load();
    expect(s.isEmpty, isTrue);
    expect(s.threshold, 0.80);
    await s.sync();
    expect(b.last.url.queryParameters, isEmpty);
    expect(s.faces.map((f) => f.studentCode), ['A', 'B', 'C']);
    expect(s.threshold, 0.85);

    b.on('GET device/face-embeddings', {
      'embeddings': [remote(2, 'B', x: 2)],
      'deleted': [3],
      'server_time': 't2',
    });
    await s.sync();
    expect(b.last.url.queryParameters, {'since': 't1'});
    expect(s.faces.map((f) => f.studentCode), ['A', 'B']);
    expect(s.faces.last.embedding[0], 2);

    // A fresh store reads what the last sync wrote.
    final again = FaceStore(file(), b.device());
    await again.load();
    expect(again.faces.map((f) => f.studentCode), ['A', 'B']);
    expect(again.threshold, 0.80);
    await again.sync();
    expect(b.last.url.queryParameters, {'since': 't2'});
  });

  test('clear forgets faces, cursor and file', () async {
    b.on('GET device/face-embeddings', {
      'embeddings': [remote(1, 'A')],
      'deleted': [],
      'server_time': 't1',
    });
    final s = FaceStore(file(), b.device());
    await s.sync();
    await s.clear();
    expect(s.isEmpty, isTrue);
    expect(file().existsSync(), isFalse);
    await s.sync();
    expect(b.last.url.queryParameters, isEmpty); // full refetch for the new school
  });

  test('overlapping syncs share one request', () async {
    b.on('GET device/face-embeddings', {'embeddings': [remote(1, 'A')], 'deleted': [], 'server_time': 't'});
    final s = FaceStore(file(), b.device());
    await Future.wait([s.sync(), s.sync(), s.sync()]);
    expect(b.requests, hasLength(1));
    await s.sync();
    expect(b.requests, hasLength(2));
  });

  test('other model versions are ignored', () async {
    b.on('GET device/face-embeddings', {
      'embeddings': [remote(1, 'A'), remote(2, 'B', version: 'old-model')],
      'deleted': [],
      'server_time': 't',
    });
    final s = FaceStore(file(), b.device());
    await s.sync();
    expect(s.faces.map((f) => f.studentCode), ['A']);
  });

  test('load survives a missing or corrupt file (empty store)', () async {
    final s = FaceStore(file(), b.device());
    await s.load();
    expect(s.isEmpty, isTrue);
    file().writeAsStringSync('{not json');
    await s.load();
    expect(s.isEmpty, isTrue);
  });

  test('a failed sync keeps the cache', () async {
    b.on('GET device/face-embeddings', {
      'embeddings': [remote(1, 'A')],
      'deleted': [],
      'server_time': 't',
    });
    final s = FaceStore(file(), b.device());
    await s.sync();
    b.on('GET device/face-embeddings', {'message': 'x'}, status: 500);
    await expectLater(s.sync(), throwsA(anything));
    expect(s.faces, hasLength(1));
  });
}
