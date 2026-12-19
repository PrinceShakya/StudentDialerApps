import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sd_core/sd_core.dart';

import '../models/child.dart';
import '../session/refill_controller.dart';

String rupeesShort(double v) => v == v.roundToDouble() ? '₹ ${v.toInt()}' : formatRupees(v);

class RechargeSheet extends StatefulWidget {
  const RechargeSheet({super.key, required this.child, required this.controller});
  final Child child;
  final RefillController controller;

  @override
  State<RechargeSheet> createState() => _RechargeSheetState();
}

class _RechargeSheetState extends State<RechargeSheet> {
  final _custom = TextEditingController();
  late final AppLifecycleListener _life;
  double? _pack;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () => widget.controller.onAppResumed());
    _custom.addListener(() => setState(() => _pack = null));
  }

  @override
  void dispose() {
    _life.dispose();
    _custom.dispose();
    super.dispose();
  }

  double? get _customAmount => double.tryParse(_custom.text);
  bool get _customInvalid => _custom.text.isNotEmpty && !(_customAmount! >= 1 && _customAmount! <= 10000);
  double? get _amount => _pack ?? (_custom.text.isEmpty || _customInvalid ? null : _customAmount);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Recharge for ${widget.child.name}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            ..._content(context),
          ]),
        ),
      );

  List<Widget> _content(BuildContext context) {
    final c = widget.controller;
    switch (c.phase) {
      case RefillPhase.success:
        return [
          Text('${formatRupees(c.amount)} added.', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          if (c.creditedMinutes > 0) Text('+${c.creditedMinutes} min'),
          _close(context),
        ];
      case RefillPhase.failed:
        return [const Text('Payment failed. No money was taken, or it will be refunded by your bank.'), _close(context)];
      case RefillPhase.notConfirmed:
        return [
          const Text('Payment not confirmed yet. If you paid, your balance will update shortly.'),
          _close(context),
        ];
      case RefillPhase.inCheckout:
        return [
          const Text('Complete the payment on the payment page.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: c.onAppResumed, child: const Text("I've finished paying")),
        ];
      case RefillPhase.polling:
      case RefillPhase.starting:
        return [
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 12),
          const Text('Checking your payment…', textAlign: TextAlign.center),
        ];
      case RefillPhase.idle:
      case RefillPhase.error:
        final opts = widget.child.refill;
        final amount = _amount;
        return [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in opts.packs)
              ChoiceChip(
                selected: _pack == p.amount,
                onSelected: (_) => setState(() {
                  _custom.clear();
                  _pack = p.amount;
                }),
                label: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(rupeesShort(p.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (p.label.isNotEmpty || p.totalMinutes > 0)
                    Text([if (p.label.isNotEmpty) p.label, if (p.totalMinutes > 0) '${p.totalMinutes} min'].join(' · '),
                        style: const TextStyle(fontSize: 12)),
                ]),
              ),
          ]),
          if (opts.allowCustomAmount) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('custom_amount'),
              controller: _custom,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              decoration: InputDecoration(
                labelText: 'Other amount',
                prefixText: '₹ ',
                errorText: _customInvalid ? 'Enter an amount from ₹ 1 to ₹ 10,000.' : null,
              ),
            ),
          ],
          if (c.errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(c.errorText!, style: const TextStyle(color: SdColors.signalText)),
            ),
          const SizedBox(height: 16),
          if (amount != null)
            ElevatedButton(onPressed: () => c.start(widget.child, amount), child: Text('Pay ${rupeesShort(amount)}')),
        ];
    }
  }

  Widget _close(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Done')),
      );
}
