import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../models/dashboard.dart';
import '../session/idle_timer.dart';
import '../session/kiosk_session.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';

/// Logged-in frame: Carbon rail on the left, idle countdown, Home / Calls pages.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.session,
    required this.api,
    required this.idle,
    required this.onCall,
    required this.onEnrollFace,
  });
  final KioskSession session;
  final StudentApi api;
  final IdleTimer idle;
  final void Function(Contact contact, String kind) onCall;
  final VoidCallback onEnrollFace;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    widget.idle.start();
  }

  @override
  void dispose() {
    widget.idle.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IdleScope(
    timer: widget.idle,
    child: Scaffold(
      body: GlassBackdrop(
        child: Row(
          children: [
            _Rail(
              selected: _tab,
              onSelect: (i) => setState(() => _tab = i),
              onLogout: widget.session.logout,
              idle: widget.idle,
            ),
            Expanded(
              child: _tab == 0
                  ? DashboardScreen(api: widget.api, onCall: widget.onCall, onEnrollFace: widget.onEnrollFace)
                  : HistoryScreen(api: widget.api),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Rail extends StatelessWidget {
  const _Rail({required this.selected, required this.onSelect, required this.onLogout, required this.idle});
  final int selected;
  final void Function(int) onSelect;
  final VoidCallback onLogout;
  final IdleTimer idle;

  Widget _item(IconData icon, String label, bool on, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      width: 88,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: on ? SdColors.teal : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: on ? Colors.white : SdColors.porcelain.withValues(alpha: 0.7)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: on ? Colors.white : SdColors.porcelain.withValues(alpha: 0.7))),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    width: 112,
    margin: const EdgeInsets.all(16),
    padding: const EdgeInsets.symmetric(vertical: 20),
    decoration: BoxDecoration(color: SdColors.carbon, borderRadius: BorderRadius.circular(28)),
    child: Column(
      children: [
        _item(Icons.home_outlined, 'Home', selected == 0, () => onSelect(0)),
        const SizedBox(height: 8),
        _item(Icons.history, 'Calls', selected == 1, () => onSelect(1)),
        const Spacer(),
        ListenableBuilder(
          listenable: idle,
          builder: (_, _) => Column(
            children: [
              Text(
                "Logging out if you're idle",
                textAlign: TextAlign.center,
                style: TextStyle(color: SdColors.porcelain.withValues(alpha: 0.7), fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                '00:${idle.secondsLeft.toString().padLeft(2, '0')}',
                style: const TextStyle(fontFamily: sdMono, color: SdColors.signal, fontSize: 22),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _item(Icons.logout, 'Log out', false, onLogout),
      ],
    ),
  );
}
