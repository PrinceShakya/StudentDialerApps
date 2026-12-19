import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../copy/kiosk_copy.dart';
import '../session/kiosk_session.dart';
import 'kiosk_layout.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.session, this.kioskLocked = true});
  final KioskSession session;
  final bool kioskLocked;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _school = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_email, _password, _name]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_email, _password, _name, _school]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready => !_busy && [_email, _password, _name].every((c) => c.text.trim().isNotEmpty);

  Future<void> _link() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.register(
        email: _email.text.trim(),
        password: _password.text,
        deviceName: _name.text.trim(),
        schoolId: int.tryParse(_school.text.trim()),
      );
    } catch (e) {
      if (mounted) setState(() => _error = kioskCopy(e, device: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return KioskLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Set up this tablet', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('A school admin signs in once to link this tablet to the school.'),
          const SizedBox(height: 20),
          TextField(
            key: const Key('email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Admin email'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('password'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('device_name'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Tablet name'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('school_id'),
            controller: _school,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'School ID (super admin only)'),
          ),
          ErrorLine(_error),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _ready ? _link : null, child: const Text('Link tablet')),
          if (!widget.kioskLocked) ...[
            const SizedBox(height: 16),
            const Text('Kiosk lock is off on this tablet.', textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
