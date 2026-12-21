import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../copy/kiosk_copy.dart';
import '../session/kiosk_session.dart';
import 'kiosk_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session, this.faceAvailable = false, this.onFaceLogin, this.notice});
  final KioskSession session;

  /// True when the tablet holds at least one face to match against.
  final bool faceAvailable;
  final VoidCallback? onFaceLogin;

  /// Message to show on arrival (e.g. why face login fell back to PIN).
  final String? notice;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _code = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  late String? _error = widget.notice;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
    _pin.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    _pin.dispose();
    super.dispose();
  }

  bool get _ready => !_busy && _code.text.trim().isNotEmpty && _pin.text.length >= 4;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.loginWithPin(_code.text.trim(), _pin.text);
    } catch (e) {
      if (mounted) {
        _pin.clear();
        setState(() => _error = kioskCopy(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return KioskLayout(
      title: widget.session.schoolName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Student login', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('Enter your Student ID and PIN to call home.'),
          const SizedBox(height: 20),
          TextField(
            key: const Key('student_id'),
            controller: _code,
            autocorrect: false,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly], // Student IDs are numbers
            decoration: const InputDecoration(labelText: 'Student ID'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pin'),
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            decoration: const InputDecoration(labelText: 'PIN'),
            onSubmitted: (_) => _ready ? _login() : null,
          ),
          ErrorLine(_error),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _ready ? _login : null, child: const Text('Log in')),
          const SizedBox(height: 12),
          const Text('or', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.faceAvailable && !_busy ? widget.onFaceLogin : null,
            icon: const Icon(Icons.face_outlined),
            label: const Text('Log in with face'),
          ),
          const SizedBox(height: 8),
          const Text('Face login works after you turn it on from your home screen.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          const Text('Need help? Contact your school office.', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
