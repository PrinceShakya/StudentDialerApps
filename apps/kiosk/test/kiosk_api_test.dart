import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sd_core/sd_core.dart';

import 'fakes.dart';

void main() {
  late FakeBackend b;
  setUp(() => b = FakeBackend());

  test('register posts credentials and parses school', () async {
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'Saraswati', 'code': 'SPS'},
    });
    final r = await b
        .device(MemoryTokenStore())
        .register(email: 'a@s.in', password: 'pw', deviceName: 'Tab 1', schoolId: 3);
    expect(b.lastBody, {'email': 'a@s.in', 'password': 'pw', 'device_name': 'Tab 1', 'school_id': 3});
    expect((r.token, r.schoolId, r.schoolName), ('dt', 3, 'Saraswati'));
  });

  test('register omits school id when not given', () async {
    b.on('POST device/register', {
      'device_token': 'dt',
      'school': {'id': 3, 'name': 'S', 'code': 'S'},
    });
    await b.device(MemoryTokenStore()).register(email: 'a', password: 'p', deviceName: 'T');
    expect(b.lastBody.containsKey('school_id'), isFalse);
  });

  test('pin login sends code and pin with the device token', () async {
    b.on('POST device/student-login', loginJson(face: true));
    final l = await b.device().loginWithPin('1239', '4321');
    expect(b.lastBody, {'student_id': '1239', 'pin': '4321'});
    expect(b.last.headers['Authorization'], 'Bearer dev');
    expect((l.token, l.id, l.name, l.className, l.faceLoginEnabled), ('stu-1', 9, 'Aarav Sharma', 'IX-A', true));
    expect(l.expiresAt, DateTime.utc(2026, 12, 21, 11, 10));
  });

  test('face login sends face true and no pin', () async {
    b.on('POST device/student-login', loginJson());
    await b.device().loginWithFace('1239');
    expect(b.lastBody, {'student_id': '1239', 'face': true});
  });

  test('face embeddings sync passes since and parses faces', () async {
    final emb = base64Encode(Float32List.fromList([1, 0]).buffer.asUint8List());
    b.on('GET device/face-embeddings', {
      'embeddings': [
        {'student_id': 9, 'student_code': '1239', 'embedding': emb, 'model_version': 'm', 'updated_at': 'x'},
      ],
      'deleted': [4, 5],
      'server_time': '2026-12-21T11:00:00+00:00',
      'match_threshold': 0.85,
    });
    final s = await b.device().faceEmbeddings(since: '2026-12-20T00:00:00+00:00');
    expect(b.last.url.queryParameters, {'since': '2026-12-20T00:00:00+00:00'});
    expect(s.faces.single.studentCode, '1239');
    expect(s.faces.single.embedding, emb);
    expect(s.deleted, [4, 5]);
    expect(s.serverTime, '2026-12-21T11:00:00+00:00');
    expect(s.threshold, 0.85);
  });

  test('face sync without since and threshold defaults to 0.80', () async {
    b.on('GET device/face-embeddings', {'embeddings': [], 'deleted': [], 'server_time': 't'});
    final s = await b.device().faceEmbeddings();
    expect(b.last.url.queryParameters, isEmpty);
    expect(s.threshold, 0.80);
  });

  test('dashboard parses everything', () async {
    b.on(
      'GET mobile/student/dashboard',
      dashboardJson(
        face: true,
        lastCall: {'label': 'Father', 'kind': 'video', 'at': '2026-12-18T10:08:00Z', 'billed_seconds': 137},
      ),
    );
    final d = await b.student().dashboard();
    expect(b.last.headers['Authorization'], 'Bearer stu');
    expect(
      (d.name, d.className, d.studentCode, d.faceLoginEnabled, d.schoolName),
      ('Aarav Sharma', 'IX-A', '1239', true, 'Saraswati Public School'),
    );
    expect((d.minutesBalance, d.balance, d.talkMinutes, d.videoMultiplier), (30, 125.5, 42, 2));
    expect(d.contacts, hasLength(5));
    expect(
      (
        d.contacts.first.id,
        d.contacts.first.order,
        d.contacts.first.label,
        d.contacts.first.isPrimary,
        d.contacts.first.hasApp,
      ),
      (1, 1, 'Mother', true, true),
    );
    expect(d.contacts.last.hasApp, isFalse);
    expect((d.lastCall!.label, d.lastCall!.kind, d.lastCall!.billedSeconds), ('Father', 'video', 137));
    expect(d.lastCall!.at, DateTime.utc(2026, 12, 18, 10, 8));
    expect((d.hours.single.start, d.hours.single.end), ('16:00', '19:00'));
  });

  test('dashboard without last call', () async {
    b.on('GET mobile/student/dashboard', dashboardJson());
    expect((await b.student().dashboard()).lastCall, isNull);
  });

  test('calls pages', () async {
    b.on('GET mobile/student/calls', {'data': [], 'current_page': 2, 'last_page': 2});
    final p = await b.student().calls(page: 2);
    expect(b.last.url.queryParameters, {'page': '2'});
    expect(p.currentPage, 2);
  });

  test('place call posts contact and kind', () async {
    b.on('POST mobile/calls', {
      'call_id': 77,
      'room': 'r',
      'livekit_url': 'wss://lk',
      'token': 'lt',
      'max_seconds': 600,
    }, status: 201);
    final c = await b.student().placeCall(4, 'video');
    expect(b.lastBody, {'allowed_number_id': 4, 'kind': 'video'});
    expect((c.callId, c.room, c.url, c.token, c.maxSeconds), (77, 'r', 'wss://lk', 'lt', 600));
  });

  test('place call refusal surfaces the error code', () async {
    b.on('POST mobile/calls', {'error': 'contact_busy'}, status: 409);
    expect(
      () => b.student().placeCall(4, 'audio'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'contact_busy')),
    );
  });

  test('hangup, status, logout, enroll and disable face', () async {
    b.on('POST mobile/calls/77/hangup', null, status: 204);
    b.on('GET mobile/calls/77', {
      'id': 77,
      'status': 'ended',
      'kind': 'audio',
      'answered_at': 'x',
      'ended_at': 'y',
      'billed_seconds': 125,
      'cost': 3.0,
    });
    b.on('POST device/student-logout', null, status: 204);
    b.on('POST device/student-face', {'ok': true}, status: 201);
    b.on('DELETE device/student-face', null, status: 204);
    final s = b.student();
    await s.hangup(77);
    final st = await s.callStatus(77);
    expect((st.status, st.billedSeconds, st.cost), ('ended', 125, 3.0));
    await s.logout();
    await s.enrollFace('ZW1i', 'mobilefacenet-192-v1');
    expect(b.lastBody, {'embedding': 'ZW1i', 'model_version': 'mobilefacenet-192-v1'});
    await s.disableFace();
    expect(b.requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/mobile/calls/77/hangup',
      'GET /api/mobile/calls/77',
      'POST /api/device/student-logout',
      'POST /api/device/student-face',
      'DELETE /api/device/student-face',
    ]);
  });
}
