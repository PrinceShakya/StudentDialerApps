import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../call/call_coordinator.dart';

class InCallScreen extends StatefulWidget {
  const InCallScreen({super.key, required this.coordinator});
  final CallCoordinator coordinator;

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
          return Scaffold(
            body: Stack(fit: StackFit.expand, children: [
              if (remote != null) remote else const GlassBackdrop(child: SizedBox()),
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
                  const SizedBox(height: 48),
                  Text(a.studentName,
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${a.schoolName} · ${video ? 'Video' : 'Audio'} call',
                      style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text(formatDuration(_seconds),
                      style: const TextStyle(color: SdColors.sidecar, fontFamily: sdMono, fontSize: 20)),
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
            ]),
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
