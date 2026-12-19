import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../models/child.dart';
import '../session/children_model.dart';

class ChildrenTab extends StatelessWidget {
  const ChildrenTab({super.key, required this.model, required this.phone, required this.onSignOut, required this.onRecharge});
  final ChildrenModel model;
  final String? phone;
  final Future<void> Function() onSignOut;
  final void Function(Child) onRecharge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kids = model.children;
    return RefreshIndicator(
      onRefresh: model.load,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: [
        GlassPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text('Your children', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              if (kids != null) CountBadge(kids.length),
              const Spacer(),
              PopupMenuButton<String>(
                tooltip: 'Account',
                icon: const Icon(Icons.more_vert),
                onSelected: (_) => onSignOut(),
                itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Sign out'))],
              ),
            ]),
            if (phone != null) Text('Linked to ${maskOwnPhone(phone!)}', style: const TextStyle(color: SdColors.muted)),
            const SizedBox(height: 16),
            if (model.error != null) ...[
              Text(errorCopy(model.error!)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: model.load, child: const Text('Retry')),
            ] else if (kids == null)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else
              for (final c in kids) Padding(padding: const EdgeInsets.only(bottom: 12), child: _ChildCard(c, onRecharge)),
            const SizedBox(height: 4),
            const Text('Calls use pack minutes first, then the ₹ balance. Video uses 2×.',
                style: TextStyle(color: SdColors.muted, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }
}

String initials(String name) =>
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

class _ChildCard extends StatelessWidget {
  const _ChildCard(this.child, this.onRecharge);
  final Child child;
  final void Function(Child) onRecharge;

  @override
  Widget build(BuildContext context) {
    final c = child;
    return RaisedTile(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            backgroundColor: SdColors.teal,
            foregroundColor: Colors.white,
            child: Text(initials(c.name)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('Std. ${c.className} · ID ${c.studentCode}', style: const TextStyle(color: SdColors.muted)),
            ]),
          ),
          if (c.lowBalance)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: SdColors.signal.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('Low balance', style: TextStyle(color: SdColors.signalText, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Talk time left', style: TextStyle(color: SdColors.muted)),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${c.talkMinutes}',
                    style: const TextStyle(fontFamily: sdMono, fontSize: 40, fontWeight: FontWeight.w300)),
                const SizedBox(width: 6),
                Text('min · ${formatRupees(c.balance)}'),
              ]),
            ]),
          ),
          if (c.isPrimary)
            OutlinedButton(
              onPressed: c.refillEnabled ? () => onRecharge(c) : null,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Recharge'),
                if (!c.refillEnabled) const Text('unavailable', style: TextStyle(fontSize: 11)),
              ]),
            ),
        ]),
      ]),
    );
  }
}
