import 'package:flutter/foundation.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../models/call_start.dart';

enum KioskStage { starting, setup, login, home }

/// Tablet state: linked to a school (device token) and, on top, one student's session.
class KioskSession extends ChangeNotifier {
  KioskSession({
    required DeviceApi device,
    required StudentApi student,
    required this.deviceTokens,
    required this.studentTokens,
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
    await deviceTokens.write(r.token);
    await deviceTokens.writePhone(r.schoolName);
    schoolName = r.schoolName;
    _go(KioskStage.login);
  }

  Future<void> loginWithPin(String code, String pin) async => _signIn(await deviceApi.loginWithPin(code, pin));

  Future<void> loginWithFace(String code) async => _signIn(await deviceApi.loginWithFace(code));

  Future<void> _signIn(StudentLogin l) async {
    await studentTokens.write(l.token);
    student = l;
    _go(KioskStage.home);
  }

  Future<void> logout() async {
    if (student == null) return;
    try {
      await studentApi.logout();
    } catch (_) {
      // Best effort: the server expires the token in 10 minutes anyway.
    }
    await studentTokens.clear();
    _endStudent();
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
    _go(KioskStage.setup);
  }

  void _go(KioskStage s) {
    stage = s;
    notifyListeners();
  }
}
