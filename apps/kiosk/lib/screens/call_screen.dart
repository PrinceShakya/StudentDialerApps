import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../call/call_controller.dart';

/// Full-screen call: ringing, connected with timer, then the outcome card.
/// [onDone] fires once, 5 s after the outcome shows or on "Done".
class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.controller, required this.onDone, this.onAnotherCall});
  final CallController controller;
  final VoidCallback onDone;

  /// "Make another call" after a call that rang: back to the contacts instead of logging out.
  final VoidCallback? onAnotherCall;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _close;
  bool _done = false;

  CallController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    _close?.cancel();
    super.dispose();
  }

  void _changed() {
    if ((c.phase == CallPhase.outcome || c.phase == CallPhase.refused) && _close == null) {
      _close = Timer(const Duration(seconds: 5), _finish);
    }
    setState(() {});
  }

  void _finish() => _leave(widget.onDone);

  void _leave(VoidCallback then) {
    if (_done) return;
    _done = true;
    _close?.cancel();
    then();
  }

  @override
  Widget build(BuildContext context) {
    final label = c.contact?.label ?? '';
    final ended = c.phase == CallPhase.outcome || c.phase == CallPhase.refused;
    final remote = c.session?.remoteVideo();
    final local = c.kind == 'video' ? c.session?.localVideo() : null;
    const light = TextStyle(color: Colors.white);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    // Connected video: the face fills the screen, so name and timer move to a corner.
    final videoLive = remote != null && c.kind == 'video' && c.phase == CallPhase.connected;
    return Scaffold(
      backgroundColor: SdColors.carbon,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (remote != null && c.phase == CallPhase.connected) remote,
          if (videoLive) ...[
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 200,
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
            Positioned(
              top: 32,
              left: 32,
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: light.copyWith(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Connected · ${formatDuration(c.elapsed)}',
                      style: light.copyWith(fontFamily: sdMono, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (local != null && !ended)
            Positioned(
              top: 32,
              right: 32,
              width: landscape ? 240 : 180,
              height: landscape ? 180 : 240,
              child: ClipRRect(borderRadius: BorderRadius.circular(20), child: local),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  if (c.oneMinuteLeft)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(color: SdColors.signal, borderRadius: BorderRadius.circular(20)),
                      child: const Text(
                        '1 minute left',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                  const Spacer(),
                  if (ended)
                    GlassPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            c.message ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 20),
                          if (c.phase == CallPhase.outcome && widget.onAnotherCall != null)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _leave(widget.onAnotherCall!),
                                    child: const Text('Make another call'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(onPressed: _finish, child: const Text('Done')),
                                ),
                              ],
                            )
                          else
                            ElevatedButton(onPressed: _finish, child: const Text('Done')),
                        ],
                      ),
                    )
                  else if (!videoLive) ...[
                    CircleAvatar(
                      radius: 56,
                      backgroundColor: SdColors.teal,
                      child: Icon(c.kind == 'video' ? Icons.videocam : Icons.call, color: Colors.white, size: 48),
                    ),
                    const SizedBox(height: 24),
                    if (c.phase == CallPhase.ending)
                      Text('Ending call…', style: light.copyWith(fontSize: 28, fontWeight: FontWeight.w700))
                    else if (c.phase == CallPhase.connected) ...[
                      Text(label, style: light.copyWith(fontSize: 28, fontWeight: FontWeight.w700)),
                      const Text('Connected', style: light),
                      Text(formatDuration(c.elapsed), style: light.copyWith(fontFamily: sdMono, fontSize: 40)),
                    ] else ...[
                      Text('Calling $label…', style: light.copyWith(fontSize: 28, fontWeight: FontWeight.w700)),
                      if (c.phase == CallPhase.ringing) const Text('Ringing…', style: light),
                    ],
                  ],
                  const Spacer(),
                  if (!ended && c.phase != CallPhase.placing)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Round(
                          icon: c.muted ? Icons.mic_off : Icons.mic,
                          label: c.muted ? 'Unmute' : 'Mute',
                          color: Colors.white24,
                          onTap: c.toggleMute,
                        ),
                        _Round(
                          icon: Icons.volume_down,
                          label: 'Quieter',
                          color: Colors.white24,
                          onTap: () => c.volume(false),
                        ),
                        _Round(
                          icon: Icons.volume_up,
                          label: 'Louder',
                          color: Colors.white24,
                          onTap: () => c.volume(true),
                        ),
                        _Round(
                          icon: Icons.call_end,
                          label: 'Hang up',
                          color: SdColors.signal,
                          onTap: c.phase == CallPhase.ending ? null : c.hangUp,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: color,
            child: Icon(icon, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    ),
  );
}
