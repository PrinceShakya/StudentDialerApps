import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sd_core/sd_core.dart';

import '../api/kiosk_api.dart';
import '../copy/kiosk_copy.dart';

final _when = DateFormat('d MMM, h:mm a');

/// The student's own calls, newest first, paged as they scroll.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.api});
  final StudentApi api;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _scroll = ScrollController();
  final _items = <CallItem>[];
  int _page = 0;
  int _lastPage = 1;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _next();
    });
    _next();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_loading || _page >= _lastPage) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.api.calls(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(p.items);
        _page = p.currentPage;
        _lastPage = p.lastPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tail = <Widget>[
      if (_error != null) ...[
        Text(kioskCopy(_error!), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _next, child: const Text('Retry')),
      ] else if (_loading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_items.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('No calls yet', textAlign: TextAlign.center),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: ListView.builder(
          controller: _scroll,
          itemCount: _items.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Call history', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              );
            }
            if (i == _items.length + 1) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tail);
            }
            return _CallRow(_items[i - 1]);
          },
        ),
      ),
    );
  }
}

// Same row as the parent app's Calls tab.
class _CallRow extends StatelessWidget {
  const _CallRow(this.c);
  final CallItem c;

  @override
  Widget build(BuildContext context) {
    final missed = c.status == 'missed';
    final detail = [
      statusLabel(c.status),
      if (c.billedSeconds > 0) formatDuration(c.billedSeconds),
      if (c.cost > 0) formatRupees(c.cost),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: missed ? SdColors.signal.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(18),
          border: missed ? const Border(left: BorderSide(color: SdColors.signal, width: 4)) : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                c.kind == 'video' ? Icons.videocam_outlined : Icons.call_outlined,
                color: missed ? SdColors.signalText : SdColors.teal,
                semanticLabel: c.kind == 'video' ? 'Video' : 'Audio',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(detail, style: TextStyle(color: missed ? SdColors.signalText : SdColors.muted)),
                  ],
                ),
              ),
              Text(_when.format(c.rungAt.toLocal()), style: const TextStyle(fontSize: 12, color: SdColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
