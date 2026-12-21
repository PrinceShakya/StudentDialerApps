import 'package:sd_core/sd_core.dart';

import '../models/call_start.dart';
import '../models/dashboard.dart';

/// Endpoints called with the tablet's long-lived device token.
class DeviceApi {
  DeviceApi(this.api);
  final ApiClient api;

  Future<DeviceRegistration> register({
    required String email,
    required String password,
    required String deviceName,
    int? schoolId,
  }) async {
    final j = await api.post(
      'device/register',
      body: {'email': email, 'password': password, 'device_name': deviceName, 'school_id': ?schoolId},
    ) as Map<String, dynamic>;
    final school = j['school'] as Map<String, dynamic>;
    return DeviceRegistration(
      token: j['device_token'] as String,
      schoolId: (school['id'] as num).toInt(),
      schoolName: school['name'] as String,
    );
  }

  Future<StudentLogin> loginWithPin(String studentCode, String pin) async => StudentLogin.fromJson(
    await api.post('device/student-login', body: {'student_id': studentCode, 'pin': pin}) as Map<String, dynamic>,
  );

  /// The server finds the student whose enrolled face matches [embeddingB64].
  Future<StudentLogin> loginWithFace(String embeddingB64, String modelVersion) async => StudentLogin.fromJson(
    await api.post(
      'device/student-login',
      body: {'face': true, 'embedding': embeddingB64, 'model_version': modelVersion},
    ) as Map<String, dynamic>,
  );

  Future<FaceSync> faceEmbeddings({String? since}) async => FaceSync.fromJson(
    await api.get('device/face-embeddings', query: since == null ? null : {'since': since}) as Map<String, dynamic>,
  );
}

/// Endpoints called with the logged-in student's short-lived token.
class StudentApi {
  StudentApi(this.api);
  final ApiClient api;

  Future<void> logout() => api.post('device/student-logout');

  Future<Dashboard> dashboard() async =>
      Dashboard.fromJson(await api.get('mobile/student/dashboard') as Map<String, dynamic>);

  Future<CallPage> calls({int page = 1}) async =>
      CallPage.fromJson(await api.get('mobile/student/calls', query: {'page': '$page'}) as Map<String, dynamic>);

  Future<CallStart> placeCall(int contactId, String kind) async => CallStart.fromJson(
    await api.post('mobile/calls', body: {'allowed_number_id': contactId, 'kind': kind}) as Map<String, dynamic>,
  );

  Future<void> hangup(int callId) => api.post('mobile/calls/$callId/hangup');

  Future<CallStatus> callStatus(int callId) async =>
      CallStatus.fromJson(await api.get('mobile/calls/$callId') as Map<String, dynamic>);

  Future<void> enrollFace(String embeddingB64, String modelVersion) =>
      api.post('device/student-face', body: {'embedding': embeddingB64, 'model_version': modelVersion});

  Future<void> disableFace() => api.delete('device/student-face');
}
