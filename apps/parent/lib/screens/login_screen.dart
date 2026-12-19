import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sd_core/sd_core.dart';

import '../session/session_controller.dart';
import 'auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});
  final SessionController session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phone.text = widget.session.phone ?? '';
    _phone.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.requestOtp(_phone.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorCopy(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AuthLayout(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Welcome, parent', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text("Enter the mobile number registered with your child's school."),
        const SizedBox(height: 20),
        TextField(
          key: const Key('phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
        ),
        ErrorLine(_error),
        const SizedBox(height: 20),
        ElevatedButton(onPressed: _phone.text.length == 10 && !_busy ? _send : null, child: const Text('Send OTP')),
        const SizedBox(height: 16),
        const Text('Need help? Contact your school office.', textAlign: TextAlign.center),
      ]),
    );
  }
}
