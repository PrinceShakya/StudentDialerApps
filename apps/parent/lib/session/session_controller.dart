import 'package:flutter/foundation.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../push/push_registrar.dart';

class SessionController extends ChangeNotifier {
  SessionController(this.api, this.tokens, {this.push}) {
    api.api.onUnauthorized = onUnauthorized;
  }

  final ParentApi api;
  final TokenStore tokens;
  final PushRegistrar? push;

  bool restoring = true;
  bool signedIn = false;
  bool awaitingOtp = false;
  String? phone;

  Future<void> restore() async {
    String? token;
    try {
      token = await tokens.read();
      phone = await tokens.readPhone();
    } catch (_) {
      // Unreadable storage must not block startup; the parent can sign in again.
    }
    signedIn = token != null;
    restoring = false;
    notifyListeners();
    if (signedIn) _startPush();
  }

  /// Throws [ApiException] so the screen can show [errorCopy].
  Future<void> requestOtp(String phone) async {
    await api.requestOtp(phone);
    this.phone = phone;
    awaitingOtp = true;
    notifyListeners();
  }

  Future<void> verify(String otp) async {
    final token = await api.verifyOtp(phone!, otp);
    await tokens.write(token);
    await tokens.writePhone(phone!);
    awaitingOtp = false;
    signedIn = true;
    notifyListeners();
    _startPush();
  }

  void _startPush() {
    push?.register();
    push?.listen();
  }

  void changeNumber() {
    awaitingOtp = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } catch (_) {
      // Best effort: the token is wiped locally either way.
    }
    await tokens.clear();
    _signedOut();
  }

  /// Unlike signOut, a failed request throws and keeps the session: the account must really be gone.
  Future<void> deleteAccount() async {
    await api.deleteAccount();
    await tokens.clear();
    _signedOut();
  }

  /// Token rejected by the server (expired or revoked). ApiClient already cleared it.
  void onUnauthorized() => _signedOut();

  void _signedOut() {
    push?.dispose();
    signedIn = false;
    awaitingOtp = false;
    notifyListeners();
  }
}
