import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sd_core/sd_core.dart';

import '../call/call_coordinator.dart';

/// Android: sends the app to the background; the call keeps going (its foreground service
/// holds the mic and camera) and the ongoing-call notification brings it back.
Future<void> minimizeCall() async {
  try {
    await const MethodChannel('sd/lockscreen').invokeMethod<void>('minimize');
  } on MissingPluginException {
    // tests and platforms without the channel
  }
}

class InCallScreen extends StatefulWidget {
  const InCallScreen({super.key, required this.coordinator, this.onMinimize});
  final CallCoordinator coordinator;

  /// Null hides the minimise button and leaves Back alone (iOS has no programmatic minimise).
  final VoidCallback? onMinimize;

  @override
  State<InCallScreen> createState() => _InCallScreenState();
}

class _InCallScreenState extends State<InCallScreen> {
  Timer? _tick;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    final a = widget.coordinator.active;
    if (a != null) _seconds = DateTime.now().difference(a.connectedAt).inSeconds;
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _seconds++));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.coordinator,
        builder: (context, _) {
          final co = widget.coordinator;
          final a = co.active;
          if (a == null) return const Scaffold(body: GlassBackdrop(child: SizedBox()));
          final video = a.kind == 'video';
          final remote = video ? co.session?.remoteVideo() : null;
          final local = video && a.cameraOn ? co.session?.localVideo() : null;
          final minimize = widget.onMinimize;
          // Back would close the app and end the call: minimise instead.
          return PopScope(
           canPop: minimize == null,
           onPopInvokedWithResult: (didPop, _) {
             if (!didPop) minimize?.call();
           },
           child: Scaffold(
            body: Stack(fit: StackFit.expand, children: [
              if (remote != null) remote else const GlassBackdrop(child: SizedBox()),
              // Video: the face fills the screen, so name and timer sit top left (self-view is top right).
              if (remote != null)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 220,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x8C000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              if (local != null)
                Positioned(
                  right: 16,
                  top: 64,
                  width: 110,
                  height: 150,
                  child: ClipRRect(borderRadius: BorderRadius.circular(18), child: local),
                ),
              SafeArea(
                child: Column(children: [
                  if (remote != null)
                    Padding(
                      // right inset clears the 110 px self-view
                      padding: const EdgeInsets.fromLTRB(20, 16, 142, 0),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.studentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(a.schoolName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 4),
                          Text(formatDuration(_seconds),
                              style: const TextStyle(color: SdColors.sidecar, fontFamily: sdMono, fontSize: 16)),
                        ]),
                      ),
                    )
                  else ...[
                    const SizedBox(height: 48),
                    Text(a.studentName,
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('${a.schoolName} · ${video ? 'Video' : 'Audio'} call',
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 8),
                    Text(formatDuration(_seconds),
                        style: const TextStyle(color: SdColors.sidecar, fontFamily: sdMono, fontSize: 20)),
                  ],
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: GlassPanel(
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Btn(a.muted ? Icons.mic_off : Icons.mic, a.muted ? 'Unmute' : 'Mute', co.toggleMute),
                        _Btn(a.speaker ? Icons.volume_up : Icons.hearing, 'Speaker', co.toggleSpeaker),
                        if (video) _Btn(a.cameraOn ? Icons.videocam : Icons.videocam_off, 'Camera', co.toggleCamera),
                        if (video) _Btn(Icons.cameraswitch, 'Switch camera', co.switchCamera),
                        _Btn(Icons.call_end, 'Hang up', co.hangup, danger: true),
                      ]),
                    ),
                  ),
                ]),
              ),
              if (minimize != null)
                SafeArea(
                  child: Align(
                    // video: top right above the self-view; audio: top left, clear of the centred name
                    alignment: video ? Alignment.topRight : Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: IconButton(
                        onPressed: minimize,
                        tooltip: 'Minimise',
                        color: Colors.white,
                        icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                      ),
                    ),
                  ),
                ),
            ]),
           ),
          );
        },
      );
}

class _Btn extends StatelessWidget {
  const _Btn(this.icon, this.label, this.onTap, {this.danger = false});
  final IconData icon;
  final String label;
  final Future<void> Function() onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        tooltip: label,
        iconSize: 28,
        style: IconButton.styleFrom(
          backgroundColor: danger ? SdColors.signal : SdColors.carbon,
          foregroundColor: Colors.white,
          minimumSize: const Size(56, 56),
        ),
        onPressed: onTap,
        icon: Icon(icon),
      );
}
