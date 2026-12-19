import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/child.dart';
import '../models/contact_number.dart';
import 'number_edit_sheet.dart';

const otherSlots = [3, 4, 5];

class NumbersTab extends StatefulWidget {
  const NumbersTab({super.key, required this.api, required this.children});
  final ParentApi api;

  /// Only children this parent is a primary contact for.
  final List<Child> children;

  @override
  State<NumbersTab> createState() => _NumbersTabState();
}

class _NumbersTabState extends State<NumbersTab> {
  late Child _child = widget.children.first;
  NumbersView? _view;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final v = await widget.api.numbers(_child.id);
      if (mounted) setState(() => _view = v);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _edit(int order, ContactNumber? existing) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SdColors.porcelain,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (_) => NumberEditSheet(api: widget.api, childId: _child.id, order: order, existing: existing),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final v = _view;
    final primaries = v?.numbers.where((n) => n.order <= 2).toList() ?? [];
    final others = v?.numbers.where((n) => n.order > 2).toList() ?? [];
    final free = otherSlots.where((o) => !others.any((n) => n.order == o)).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: [
        GlassPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Calling numbers', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const Text('Who your child can call from school', style: TextStyle(color: SdColors.muted)),
            if (widget.children.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final c in widget.children)
                  ChoiceChip(
                    label: Text(c.name),
                    selected: c.id == _child.id,
                    onSelected: (_) {
                      setState(() {
                        _child = c;
                        _view = null;
                      });
                      _load();
                    },
                  ),
              ]),
            ],
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(errorCopy(_error!)),
              OutlinedButton(onPressed: _load, child: const Text('Retry')),
            ] else if (v == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              _Section('Primary contacts', '${primaries.length}'),
              for (final n in primaries) _NumberRow(n, onTap: null),
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 16),
                child: Text('Only the school office can change these.', style: TextStyle(color: SdColors.muted, fontSize: 13)),
              ),
              _Section('Other contacts', '${others.length} / 3'),
              for (final n in others) _NumberRow(n, onTap: n.editable ? () => _edit(n.order, n) : null),
              if (v.canManage && free.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    icon: const Icon(Icons.add),
                    onPressed: () => _edit(free.first, null),
                    label: Text('Add a number · ${free.length} ${free.length == 1 ? 'slot' : 'slots'} left'),
                  ),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.count);
  final String title;
  final String count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(count, style: const TextStyle(fontFamily: sdMono, color: SdColors.muted)),
        ]),
      );
}

class _NumberRow extends StatelessWidget {
  const _NumberRow(this.n, {required this.onTap});
  final ContactNumber n;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: RaisedTile(
          onTap: onTap,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(formatPhone(n.phone), style: const TextStyle(fontFamily: sdMono)),
                if (!n.hasApp) const Text('Not on app yet', style: TextStyle(color: SdColors.muted, fontSize: 12)),
              ]),
            ),
            if (n.isPrimary)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: SdColors.sidecar, borderRadius: BorderRadius.circular(10)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_outline, size: 14),
                  SizedBox(width: 4),
                  Text('School'),
                ]),
              )
            else if (onTap != null)
              const Icon(Icons.chevron_right),
          ]),
        ),
      );
}
