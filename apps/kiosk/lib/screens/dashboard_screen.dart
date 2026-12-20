import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../copy/kiosk_copy.dart';
import '../models/dashboard.dart';

final _when = DateFormat('d MMM, h:mm a');

/// The theme's buttons are full-width; buttons inside rows need a finite size.
const _inRow = Size(112, 52);

/// "16:00–19:00" → "4:00 – 7:00 PM"; the start gets its own AM/PM only when it differs.
String formatWindows(List<CallingWindow> ws) => ws
    .map((w) {
      final s = DateFormat('HH:mm').parse(w.start);
      final e = DateFormat('HH:mm').parse(w.end);
      final same = (s.hour < 12) == (e.hour < 12);
      return '${DateFormat(same ? 'h:mm' : 'h:mm a').format(s)} – ${DateFormat('h:mm a').format(e)}';
    })
    .join(', ');

String _initials(String name) =>
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.api, required this.onCall, this.onEnrollFace});
  final StudentApi api;
  final void Function(Contact contact, String kind) onCall;

  /// Null hides the face login card (no face model on this tablet).
  final VoidCallback? onEnrollFace;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Dashboard? _d;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await widget.api.dashboard();
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _faceOff() async {
    setState(() => _busy = true);
    try {
      await widget.api.disableFace();
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(kioskCopy(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : GlassPanel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(kioskCopy(_error!)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
      );
    }
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        GlassPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: SdColors.teal,
                    foregroundColor: Colors.white,
                    child: Text(_initials(d.name), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Std. ${d.className} · ID ${d.studentCode}',
                          style: const TextStyle(color: SdColors.muted),
                        ),
                        Text(
                          'Hi, ${d.name.split(' ').first}',
                          style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          d.hours.isEmpty ? 'No calling hours today' : 'Calling hours ${formatWindows(d.hours)}',
                          style: const TextStyle(color: SdColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _Balance(d)),
                  const SizedBox(width: 16),
                  Expanded(child: _LastCall(d.lastCall)),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Flexible(
                    child: Text('Who do you want to call?', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  CountBadge(d.contacts.length),
                ],
              ),
              const SizedBox(height: 12),
              for (final c in d.contacts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ContactRow(contact: c, onCall: (kind) => widget.onCall(c, kind)),
                ),
              const SizedBox(height: 8),
              if (widget.onEnrollFace != null)
                RecessedWell(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.face_outlined, color: SdColors.teal, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: d.faceLoginEnabled
                            ? const Text('Face login is on', style: TextStyle(fontWeight: FontWeight.w600))
                            : const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Log in faster next time', style: TextStyle(fontWeight: FontWeight.w600)),
                                  Text('Turn on face login and skip the PIN.', style: TextStyle(color: SdColors.muted)),
                                ],
                              ),
                      ),
                      d.faceLoginEnabled
                          ? OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: _inRow),
                              onPressed: _busy ? null : _faceOff,
                              child: const Text('Turn off'),
                            )
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(minimumSize: _inRow),
                              onPressed: widget.onEnrollFace,
                              child: const Text('Turn on'),
                            ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) => RaisedTile(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Talk time left', style: TextStyle(color: SdColors.muted)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${d.talkMinutes}',
              style: const TextStyle(fontFamily: sdMono, fontSize: 44, fontWeight: FontWeight.w300),
            ),
            const SizedBox(width: 6),
            const Text('min'),
          ],
        ),
        Text(formatRupees(d.balance), style: const TextStyle(fontFamily: sdMono)),
        const SizedBox(height: 4),
        Text(
          'Video uses ${d.videoMultiplier % 1 == 0 ? d.videoMultiplier.toInt() : d.videoMultiplier} minutes per minute',
          style: const TextStyle(color: SdColors.muted, fontSize: 13),
        ),
      ],
    ),
  );
}

class _LastCall extends StatelessWidget {
  const _LastCall(this.c);
  final LastCall? c;

  @override
  Widget build(BuildContext context) {
    final c = this.c;
    return RaisedTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Last call', style: TextStyle(color: SdColors.muted)),
          const SizedBox(height: 4),
          if (c == null)
            const Text('No calls yet')
          else ...[
            Text(c.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            Text('${c.kind == 'video' ? 'Video' : 'Audio'} · ${_when.format(c.at.toLocal())}'),
            Text(
              '${c.billedSeconds ~/ 60} min ${c.billedSeconds % 60} sec',
              style: const TextStyle(fontFamily: sdMono),
            ),
          ],
        ],
      ),
    );
  }
}

class ContactRow extends StatelessWidget {
  const ContactRow({super.key, required this.contact, required this.onCall});
  final Contact contact;
  final void Function(String kind) onCall;

  @override
  Widget build(BuildContext context) {
    final c = contact;
    return Opacity(
      opacity: c.hasApp ? 1 : 0.5,
      child: RaisedTile(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(c.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      if (c.isPrimary) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: SdColors.sidecar, borderRadius: BorderRadius.circular(10)),
                          child: const Text('Primary', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ],
                  ),
                  if (!c.hasApp) const Text('Not on the app yet', style: TextStyle(color: SdColors.muted)),
                ],
              ),
            ),
            if (c.hasApp) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: _inRow),
                onPressed: () => onCall('audio'),
                icon: const Icon(Icons.call),
                label: const Text('Call'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: _inRow,
                  backgroundColor: SdColors.sidecar,
                  foregroundColor: SdColors.carbon,
                ),
                onPressed: () => onCall('video'),
                icon: const Icon(Icons.videocam),
                label: const Text('Video'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
