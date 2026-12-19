import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/contact_number.dart';

/// Add or change slot 3–5. A new or changed phone needs an OTP sent to that phone.
/// Pops `true` when something was saved or removed.
class NumberEditSheet extends StatefulWidget {
  const NumberEditSheet({super.key, required this.api, required this.childId, required this.order, this.existing});
  final ParentApi api;
  final int childId;
  final int order;
  final ContactNumber? existing;

  @override
  State<NumberEditSheet> createState() => _NumberEditSheetState();
}

class _NumberEditSheetState extends State<NumberEditSheet> {
  late final _label = TextEditingController(text: widget.existing?.label);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  final _otp = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = errorCopy(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({String? otp}) async {
    await widget.api.saveNumber(widget.childId, widget.order, label: _label.text.trim(), phone: _phone.text, otp: otp);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _continue() => _run(() async {
        if (widget.existing != null && _phone.text == widget.existing!.phone) return _save();
        await widget.api.sendNumberOtp(widget.childId, _phone.text);
        if (mounted) setState(() => _codeSent = true);
      });

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this number?'),
        content: const Text('Your child will no longer be able to call it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await widget.api.removeNumber(widget.childId, widget.order);
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = _label.text.trim().isNotEmpty && RegExp(r'^\d{10}$').hasMatch(_phone.text);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.existing == null ? 'Add a number' : 'Edit number',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        if (!_codeSent) ...[
          TextField(
            key: const Key('number_label'),
            controller: _label,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Name (e.g. Uncle)'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('number_phone'),
            controller: _phone,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
          ),
        ] else ...[
          Text('Enter the code sent to ${formatPhone(_phone.text)}'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('number_otp'),
            controller: _otp,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: sdMono, fontSize: 22, letterSpacing: 6),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_error!, style: const TextStyle(color: SdColors.signalText)),
          ),
        const SizedBox(height: 16),
        if (!_codeSent)
          ElevatedButton(onPressed: valid && !_busy ? _continue : null, child: const Text('Continue'))
        else
          ElevatedButton(
            onPressed: _otp.text.length == 6 && !_busy ? () => _run(() => _save(otp: _otp.text)) : null,
            child: const Text('Verify and save'),
          ),
        if (widget.existing != null && !_codeSent)
          TextButton(onPressed: _busy ? null : _remove, child: const Text('Remove number')),
      ]),
    );
  }
}
