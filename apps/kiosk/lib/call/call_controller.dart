import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../copy/kiosk_copy.dart';
import '../models/call_start.dart';
import '../models/dashboard.dart';

enum CallPhase { placing, ringing, connected, ending, outcome, refused }

Future<bool> _askPermissions(bool video) async {
  final mic = await Permission.microphone.request();
  if (!mic.isGranted) return false;
  return !video || (await Permission.camera.request()).isGranted;
}

/// One outgoing call from the tablet. The server decides who may call and bills it;
/// the tablet only joins the room and reports nothing but a hang-up.
class CallController extends ChangeNotifier {
  CallController(
    this.api,
    this.newSession, {
    Future<bool> Function(bool video)? permissions,
    this.ringGuard = const Duration(seconds: 40),
    this.statusRetry = const Duration(seconds: 2),
    this.statusTries = 3,
    this.requestTimeout = const Duration(seconds: 4),
  }) : permissions = permissions ?? _askPermissions;

  final StudentApi api;
  final MediaSession Function() newSession;
  final Future<bool> Function(bool video) permissions;

  /// Backend rings for 30 s; this only catches a call the server never ended.
  final Duration ringGuard;
  final Duration statusRetry;
  final int statusTries;

  /// Per request while ending, so a dead network still reaches the outcome in about 20 s.
  final Duration requestTimeout;

  CallPhase phase = CallPhase.placing;
  Contact? contact;
  String kind = 'audio';
  int elapsed = 0;
  int? maxSeconds;
  bool muted = false;
  String? message;

  MediaSession? session;
  int? _callId;
  StreamSubscription<MediaEvent>? _sub;
  Timer? _ticker;
  Timer? _guard;
  bool _finishing = false;

  bool get oneMinuteLeft => phase == CallPhase.connected && maxSeconds != null && maxSeconds! - elapsed <= 60;

  Future<void> place(Contact c, String kind) async {
    contact = c;
    this.kind = kind;
    phase = CallPhase.placing;
    message = null;
    notifyListeners();

    bool allowed;
    try {
      allowed = await permissions(kind == 'video');
    } catch (_) {
      allowed = false; // e.g. a request already in flight: treat as a denial, never hang
    }
    if (!allowed) {
      return _refuse(
        kind == 'video'
            ? 'Allow the microphone and camera to make video calls.'
            : 'Allow the microphone to make calls.',
      );
    }
    final CallStart start;
    try {
      start = await api.placeCall(c.id, kind);
    } catch (e) {
      return _refuse(kioskCopy(e, label: c.label));
    }
    _callId = start.callId;
    maxSeconds = start.maxSeconds;
    final s = session = newSession();
    _sub = s.events.listen(_onEvent);
    phase = CallPhase.ringing;
    notifyListeners();
    _guard = Timer(ringGuard, () {
      if (phase == CallPhase.ringing) hangUp();
    });
    try {
      await s.connect(start.url, start.token, video: kind == 'video');
    } catch (_) {
      await _finish();
    }
  }

  void _refuse(String copy) {
    message = copy;
    phase = CallPhase.refused;
    notifyListeners();
  }

  void _onEvent(MediaEvent e) {
    switch (e) {
      case MediaEvent.remoteJoined:
        if (phase != CallPhase.ringing) return;
        phase = CallPhase.connected;
        _guard?.cancel();
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
          elapsed++;
          notifyListeners();
        });
        notifyListeners();
      case MediaEvent.remoteLeft || MediaEvent.disconnected:
        _finish();
      case MediaEvent.tracksChanged:
        notifyListeners();
    }
  }

  Future<void> hangUp() => _finish();

  Future<void> toggleMute() async {
    muted = !muted;
    notifyListeners();
    await session?.setMic(!muted);
  }

  Future<void> switchCamera() async => session?.switchCamera();

  /// Runs once: tell the server, leave the room, fetch the final status, show the outcome.
  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    phase = CallPhase.ending;
    _stopTimers();
    notifyListeners();
    final id = _callId!;
    unawaited(_sub?.cancel());
    // Leave the room and tell the server together: the mic must not wait on the network.
    await Future.wait([
      api.hangup(id).timeout(requestTimeout).catchError((_) {}), // server ends calls and empty rooms itself
      _leaveRoom(),
    ]);
    CallStatus? last;
    for (var i = 0; i < statusTries; i++) {
      try {
        final s = await api.callStatus(id).timeout(requestTimeout);
        if (s.status != 'ringing' && s.status != 'answered') {
          last = s;
          break;
        }
      } catch (_) {}
      if (i < statusTries - 1) await Future<void>.delayed(statusRetry);
    }
    message = outcomeCopy(last?.status, label: contact!.label, billedSeconds: last?.billedSeconds ?? 0);
    phase = CallPhase.outcome;
    notifyListeners();
  }

  Future<void> _leaveRoom() async {
    try {
      await session?.disconnect();
    } catch (_) {}
  }

  void _stopTimers() {
    _ticker?.cancel();
    _guard?.cancel();
  }

  @override
  void dispose() {
    _stopTimers();
    _sub?.cancel();
    super.dispose();
  }
}
