import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import 'api/parent_api.dart';
import 'screens/login_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/shell_screen.dart';
import 'session/session_controller.dart';

class ParentApp extends StatelessWidget {
  const ParentApp({super.key, required this.session, required this.api});
  final SessionController session;
  final ParentApi api;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Student Dialer',
        debugShowCheckedModeBanner: false,
        theme: sdTheme(),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            if (session.restoring) return const Scaffold(body: GlassBackdrop(child: SizedBox()));
            if (session.signedIn) return ShellScreen(api: api, session: session);
            if (session.awaitingOtp) return OtpScreen(session: session);
            return LoginScreen(session: session);
          },
        ),
      );
}
