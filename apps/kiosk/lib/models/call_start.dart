class CallStart {
  const CallStart({required this.callId, required this.room, required this.url, required this.token, required this.maxSeconds});
  final int callId;
  final String room;
  final String url;
  final String token;
  final int maxSeconds;

  factory CallStart.fromJson(Map<String, dynamic> j) => CallStart(
        callId: (j['call_id'] as num).toInt(),
        room: j['room'] as String,
        url: j['livekit_url'] as String,
        token: j['token'] as String,
        maxSeconds: (j['max_seconds'] as num).toInt(),
      );
}

class CallStatus {
  const CallStatus({required this.status, required this.billedSeconds, required this.cost});
  final String status;
  final int billedSeconds;
  final double cost;

  factory CallStatus.fromJson(Map<String, dynamic> j) => CallStatus(
        status: j['status'] as String,
        billedSeconds: (j['billed_seconds'] as num?)?.toInt() ?? 0,
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
      );
}

class DeviceRegistration {
  const DeviceRegistration({required this.token, required this.schoolId, required this.schoolName});
  final String token;
  final int schoolId;
  final String schoolName;
}

class StudentLogin {
  const StudentLogin({
    required this.token,
    required this.expiresAt,
    required this.id,
    required this.name,
    required this.className,
    required this.faceLoginEnabled,
  });
  final String token;
  final DateTime expiresAt;
  final int id;
  final String name;
  final String className;
  final bool faceLoginEnabled;

  factory StudentLogin.fromJson(Map<String, dynamic> j) {
    final s = j['student'] as Map<String, dynamic>;
    return StudentLogin(
      token: j['student_token'] as String,
      expiresAt: DateTime.parse(j['expires_at'] as String),
      id: (s['id'] as num).toInt(),
      name: s['name'] as String,
      className: (s['class'] as String?) ?? '',
      faceLoginEnabled: s['face_login_enabled'] as bool? ?? false,
    );
  }
}

class RemoteFace {
  const RemoteFace({required this.studentId, required this.studentCode, required this.embedding, required this.modelVersion});
  final int studentId;
  final String studentCode;
  final String embedding; // base64 little-endian float32
  final String modelVersion;
}

class FaceSync {
  const FaceSync({required this.faces, required this.deleted, required this.serverTime, required this.threshold});
  final List<RemoteFace> faces;
  final List<int> deleted;
  final String serverTime;
  final double threshold;

  factory FaceSync.fromJson(Map<String, dynamic> j) => FaceSync(
        faces: [
          for (final f in j['embeddings'] as List)
            RemoteFace(
              studentId: ((f as Map)['student_id'] as num).toInt(),
              studentCode: f['student_code'] as String,
              embedding: f['embedding'] as String,
              modelVersion: f['model_version'] as String,
            ),
        ],
        deleted: [for (final d in j['deleted'] as List) (d as num).toInt()],
        serverTime: j['server_time'] as String,
        threshold: (j['match_threshold'] as num?)?.toDouble() ?? 0.80,
      );
}
