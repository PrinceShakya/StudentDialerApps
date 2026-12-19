import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/join_info.dart';
import 'call_ui.dart';
import 'incoming_call.dart';

class ActiveCall {
  ActiveCall(this.call, this.connectedAt) : cameraOn = call.isVideo;
  final IncomingCall call;
  final DateTime connectedAt;
  bool muted = false;
  bool speaker = false;
  bool cameraOn;

  String get callId => call.callId;
  String get kind => call.kind;
  String get studentName => call.studentName;
  String get schoolName => call.schoolName;
}

Future<bool> requestCallPermissions(bool video) async {
  final statuses = await [Permission.microphone, if (video) Permission.camera].request();
  return statuses[Permission.microphone]?.isGranted ?? false;
}

/// Turns native call-UI events into backend calls and a LiveKit session.
/// The backend owns call state and billing; this only accepts, declines and hangs up.
class CallCoordinator extends ChangeNotifier {
  CallCoordinator(this.api, this.ui, this.newSession, {Future<bool> Function(bool video)? permissions})
      : permissions = permissions ?? requestCallPermissions;

  final ParentApi api;
  final CallUi ui;
  final MediaSession Function() newSession;
  final Future<bool> Function(bool video) permissions;

  ActiveCall? active;
  String? lastError;
  MediaSession? session;
  StreamSubscription<CallUiEvent>? _uiSub;
  StreamSubscription<MediaEvent>? _mediaSub;
  String? _accepting;

  String? get activeCallId => active?.callId;

  void start() {
    _uiSub ??= ui.events.listen((e) => switch (e) {
          CallAccepted(:final call) => accept(call),
          CallDeclined(:final callId) => _decline(callId),
          CallEnded(:final callId) => callId == activeCallId ? hangup() : Future<void>.value(),
        });
  }

  void _fail(String callId, String message) {
    ui.end(callId);
    lastError = message;
    notifyListeners();
  }

  Future<void> accept(IncomingCall call) async {
    // One join per call, even if the plugin event and a cold-start replay both arrive.
    if (active != null || _accepting != null) return;
    _accepting = call.callId;
    try {
      await _accept(call);
    } finally {
      _accepting = null;
    }
  }

  Future<void> _accept(IncomingCall call) async {
    lastError = null;
    final id = int.parse(call.callId);
    final JoinInfo join;
    try {
      join = await api.acceptCall(id);
    } catch (e) {
      return _fail(call.callId, errorCopy(e));
    }
    bool granted;
    try {
      granted = await permissions(call.isVideo);
    } catch (_) {
      granted = false; // e.g. another permission request already running
    }
    if (!granted) {
      await _quietly(() => api.hangupCall(id));
      return _fail(call.callId, 'Allow microphone access to take calls.');
    }
    final s = session = newSession();
    active = ActiveCall(call, DateTime.now());
    _mediaSub = s.events.listen((e) {
      if (e == MediaEvent.remoteLeft || e == MediaEvent.disconnected) {
        hangup();
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
    try {
      await s.connect(join.url, join.token, video: call.isVideo);
    } catch (e) {
      await hangup();
      lastError = errorCopy(e);
      notifyListeners();
    }
  }

  Future<void> _decline(String callId) => _quietly(() => api.declineCall(int.parse(callId)));

  /// Ends the active call once, however many end signals arrive.
  Future<void> hangup() async {
    final a = active;
    if (a == null) return;
    active = null;
    final s = session;
    session = null;
    await _mediaSub?.cancel();
    _mediaSub = null;
    notifyListeners();
    await _quietly(() => api.hangupCall(int.parse(a.callId)));
    await _quietly(() async => s?.disconnect());
    await ui.end(a.callId);
  }

  Future<void> toggleMute() async {
    final a = active;
    if (a == null) return;
    a.muted = !a.muted;
    await session?.setMic(!a.muted);
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    final a = active;
    if (a == null) return;
    a.speaker = !a.speaker;
    await session?.setSpeaker(a.speaker);
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    final a = active;
    if (a == null) return;
    a.cameraOn = !a.cameraOn;
    await session?.setCamera(a.cameraOn);
    notifyListeners();
  }

  Future<void> switchCamera() async => session?.switchCamera();

  void clearError() => lastError = null;

  static Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }

  @override
  void dispose() {
    _uiSub?.cancel();
    _mediaSub?.cancel();
    super.dispose();
  }
}
