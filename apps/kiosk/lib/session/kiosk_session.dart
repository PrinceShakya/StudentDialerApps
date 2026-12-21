import 'package:flutter/foundation.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../models/call_start.dart';
import '../face/face_types.dart';

enum KioskStage { starting, setup, login, home }

/// Tablet state: linked to a school (device token) and, on top, one student's session.
class KioskSession extends ChangeNotifier {
  KioskSession({
    required DeviceApi device,
    required StudentApi student,
    required this.deviceTokens,
    required this.studentTokens,
    this.onUnlinked,
  }) : deviceApi = device,
       studentApi = student {
    device.api.onUnauthorized = _deviceRevoked;
    student.api.onUnauthorized = _studentExpired;
  }

  final DeviceApi deviceApi;
  final StudentApi studentApi;

  /// Device token; its phone slot holds the school name.
  final TokenStore deviceTokens;
  final TokenStore studentTokens;

  /// The tablet lost or is changing its school: forget school data (the face cache).
  final Future<void> Function()? onUnlinked;

  KioskStage stage = KioskStage.starting;
  String? schoolName;
  StudentLogin? student;

  Future<void> start() async {
    String? token;
    try {
      token = await deviceTokens.read();
      schoolName = await deviceTokens.readPhone();
    } catch (_) {
      // Unreadable storage: link the tablet again.
    }
    _go(token == null ? KioskStage.setup : KioskStage.login);
  }

  /// Throws [ApiException].
  Future<void> register({
    required String email,
    required String password,
    required String deviceName,
    int? schoolId,
  }) async {
    final r = await deviceApi.register(email: email, password: password, deviceName: deviceName, schoolId: schoolId);
    await onUnlinked?.call();
    await deviceTokens.write(r.token);
    await deviceTokens.writePhone(r.schoolName);
    schoolName = r.schoolName;
    _go(KioskStage.login);
  }

  Future<void> loginWithPin(String code, String pin) async => _signIn(await deviceApi.loginWithPin(code, pin));

  Future<void> loginWithFace(String embeddingB64) async =>
      _signIn(await deviceApi.loginWithFace(embeddingB64, FaceModelSpec.version));

  Future<void> _signIn(StudentLogin l) async {
    await studentTokens.write(l.token);
    student = l;
    _go(KioskStage.home);
  }

  Future<void> logout() async {
    if (student == null) return;
    // The request reads the token before its first await; the session ends locally right away
    // so a slow network can't leave a usable dashboard behind (spec: log off immediately).
    final server = studentApi.logout();
    await studentTokens.clear();
    _endStudent();
    try {
      await server;
    } catch (_) {
      // Best effort: the server expires the token in 10 minutes anyway.
    }
  }

  void _studentExpired() {
    if (student != null) _endStudent();
  }

  void _endStudent() {
    student = null;
    if (stage == KioskStage.home) _go(KioskStage.login);
  }

  void _deviceRevoked() {
    student = null;
    schoolName = null;
    studentTokens.clear();
    deviceTokens.clear();
    onUnlinked?.call();
    _go(KioskStage.setup);
  }

  void _go(KioskStage s) {
    stage = s;
    notifyListeners();
  }
}
