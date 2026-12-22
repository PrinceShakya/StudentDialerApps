import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import 'call/call_controller.dart';
import 'face/face_store.dart';
import 'face/face_types.dart';
import 'models/dashboard.dart';
import 'screens/call_screen.dart';
import 'screens/face_enroll_screen.dart';
import 'screens/face_login_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/setup_screen.dart';
import 'session/idle_timer.dart';
import 'session/kiosk_session.dart';

class KioskApp extends StatefulWidget {
  const KioskApp({
    super.key,
    required this.session,
    this.newMediaSession = LiveKitMediaSession.new,
    this.callPermissions,
    this.kioskLocked = true,
    this.faces,
    this.newSampler,
    this.embedder,
  });
  final KioskSession session;
  final MediaSession Function() newMediaSession;
  final Future<bool> Function(bool video)? callPermissions;
  final bool kioskLocked;

  /// Face login is offered only when all three are present (the model file may be missing).
  final FaceStore? faces;
  final FaceSampler Function()? newSampler;
  final FaceEmbedder? embedder;

  @override
  State<KioskApp> createState() => _KioskAppState();
}

class _KioskAppState extends State<KioskApp> {
  late final _idle = IdleTimer(onIdle: widget.session.logout);
  CallController? _call;
  FaceSampler? _sampler; // non-null while face login is open
  String? _notice;

  bool get _faceReady =>
      widget.faces != null && widget.newSampler != null && widget.embedder != null && !widget.faces!.isEmpty;

  KioskSession get session => widget.session;

  @override
  void dispose() {
    _idle.dispose();
    _call?.dispose();
    super.dispose();
  }

  void _startCall(Contact c, String kind) {
    _idle.paused = true;
    setState(() {
      _call = CallController(session.studentApi, widget.newMediaSession, permissions: widget.callPermissions)
        ..place(c, kind);
    });
  }

  /// Every call that rang ends the student's session (spec §5.2) unless they chose "Make another
  /// call"; a refused one goes back to the dashboard so the student can try another contact.
  void _endCall({bool another = false}) {
    final c = _call;
    final refused = another || c?.phase == CallPhase.refused;
    setState(() => _call = null);
    c?.dispose();
    _idle.paused = false;
    if (!refused) session.logout();
  }

  Widget _login() {
    final sampler = _sampler;
    if (sampler != null) {
      return FaceLoginScreen(
        sampler: sampler,
        embedder: widget.embedder!,
        login: session.loginWithFace,
        usePin: (notice) => setState(() {
          _sampler = null;
          _notice = notice;
        }),
      );
    }
    final notice = _notice;
    _notice = null; // shown once
    return LoginScreen(
      session: session,
      faceAvailable: _faceReady,
      onFaceLogin: () => setState(() => _sampler = widget.newSampler!()),
      notice: notice,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Smart Student Dialer',
    debugShowCheckedModeBanner: false,
    theme: sdTheme(),
    // Back never leaves the kiosk (matters on tablets without Device Owner lock).
    home: PopScope(
      canPop: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([session, widget.faces]),
        builder: (context, _) {
          final call = _call;
          // The outcome card stays up even if the student's token lapsed mid-call.
          if (call != null) {
            return CallScreen(controller: call, onDone: _endCall, onAnotherCall: () => _endCall(another: true));
          }
          if (session.stage != KioskStage.login) _sampler = null;
          return switch (session.stage) {
            KioskStage.starting => const Scaffold(body: GlassBackdrop(child: SizedBox.expand())),
            KioskStage.setup => SetupScreen(session: session, kioskLocked: widget.kioskLocked),
            KioskStage.login => _login(),
            KioskStage.home => HomeShell(
              session: session,
              api: session.studentApi,
              idle: _idle,
              onCall: _startCall,
              enroll: widget.newSampler == null || widget.embedder == null
                  ? null
                  : (done) => FaceEnrollScreen(
                      sampler: widget.newSampler!(),
                      embedder: widget.embedder!,
                      api: session.studentApi,
                      onDone: done,
                    ),
            ),
          };
        },
      ),
    ),
  );
}
