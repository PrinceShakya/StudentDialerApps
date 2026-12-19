import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/call_item.dart';
import '../models/child.dart';

const statusLabels = {
  'ended': 'Answered',
  'ended_no_balance': 'Cut off (balance)',
  'missed': 'Missed',
  'declined': 'Declined',
  'failed': 'Failed',
  'ringing': 'In progress',
  'answered': 'In progress',
};

final _when = DateFormat('d MMM, h:mm a');

class CallsTab extends StatefulWidget {
  const CallsTab({super.key, required this.api, required this.children});
  final ParentApi api;
  final List<Child> children;

  @override
  State<CallsTab> createState() => _CallsTabState();
}

class _CallsTabState extends State<CallsTab> {
  final _scroll = ScrollController();
  final _items = <CallItem>[];
  int? _studentId;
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
    _reset();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    _items.clear();
    _page = 0;
    _lastPage = 1;
    await _next(force: true);
  }

  Future<void> _next({bool force = false}) async {
    if ((_loading && !force) || _page >= _lastPage) return;
    final student = _studentId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.api.calls(studentId: student, page: _page + 1);
      if (!mounted || student != _studentId) return;
      setState(() {
        _items.addAll(p.items);
        _page = p.currentPage;
        _lastPage = p.lastPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted && student == _studentId) setState(() => _loading = false);
    }
  }

  void _filter(int? id) {
    setState(() => _studentId = id);
    _reset();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Call history', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('All'), selected: _studentId == null, onSelected: (_) => _filter(null)),
        for (final c in widget.children)
          ChoiceChip(label: Text(c.name), selected: _studentId == c.id, onSelected: (_) => _filter(c.id)),
      ]),
      const SizedBox(height: 12),
    ]);

    final tail = <Widget>[
      if (_error != null) ...[
        Text(errorCopy(_error!)),
        OutlinedButton(onPressed: () => _next(force: true), child: const Text('Retry')),
      ] else if (_loading)
        const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
      else if (_items.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Text('No calls yet', textAlign: TextAlign.center)),
    ];

    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 110),
        itemCount: _items.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) return header;
          if (i == _items.length + 1) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: tail);
          return _CallRow(_items[i - 1]);
        },
      ),
    );
  }
}

class _CallRow extends StatelessWidget {
  const _CallRow(this.c);
  final CallItem c;

  @override
  Widget build(BuildContext context) {
    final missed = c.status == 'missed';
    final detail = [
      statusLabels[c.status] ?? c.status,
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
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(c.kind == 'video' ? Icons.videocam_outlined : Icons.call_outlined,
                color: missed ? SdColors.signalText : SdColors.teal, semanticLabel: c.kind == 'video' ? 'Video' : 'Audio'),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(detail, style: TextStyle(color: missed ? SdColors.signalText : SdColors.muted)),
              ]),
            ),
            Text(_when.format(c.rungAt.toLocal()), style: const TextStyle(fontSize: 12, color: SdColors.muted)),
          ]),
        ),
      ),
    );
  }
}
