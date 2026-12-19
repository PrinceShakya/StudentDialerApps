import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sd_core/sd_core.dart';

import '../session/session_controller.dart';
import 'auth_layout.dart';

const resendAfter = 30;

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.session});
  final SessionController session;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otp = TextEditingController();
  Timer? _timer;
  int _left = resendAfter;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _otp.addListener(() => setState(() {}));
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    _left = resendAfter;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  Future<void> _resend() => _run(() async {
        await widget.session.requestOtp(widget.session.phone!);
        _startCountdown();
      });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AuthLayout(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Verify your number', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('Enter the 6-digit code sent to ${maskOwnPhone(widget.session.phone!)}'),
        const SizedBox(height: 20),
        TextField(
          key: const Key('otp'),
          controller: _otp,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: sdMono, fontSize: 24, letterSpacing: 8),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          autofillHints: const [AutofillHints.oneTimeCode],
        ),
        ErrorLine(_error),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _otp.text.length == 6 && !_busy ? () => _run(() => widget.session.verify(_otp.text)) : null,
          child: const Text('Verify and continue'),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          if (_left > 0)
            Text('Resend code in 00:${_left.toString().padLeft(2, '0')}')
          else
            TextButton(onPressed: _busy ? null : _resend, child: const Text('Resend code')),
          TextButton(onPressed: widget.session.changeNumber, child: const Text('Change number')),
        ]),
        const SizedBox(height: 8),
        const Text('Codes expire after 10 minutes.', textAlign: TextAlign.center),
      ]),
    );
  }
}
