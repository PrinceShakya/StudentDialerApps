import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import 'screens/login_screen.dart';
import 'screens/setup_screen.dart';
import 'session/kiosk_session.dart';

class KioskApp extends StatelessWidget {
  const KioskApp({super.key, required this.session, this.kioskLocked = true});
  final KioskSession session;
  final bool kioskLocked;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Student Dialer',
        debugShowCheckedModeBanner: false,
        theme: sdTheme(),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => switch (session.stage) {
            KioskStage.starting => const Scaffold(body: GlassBackdrop(child: SizedBox.expand())),
            KioskStage.setup => SetupScreen(session: session, kioskLocked: kioskLocked),
            KioskStage.login => LoginScreen(session: session),
            KioskStage.home => Scaffold(body: Center(child: Text('Hi, ${session.student?.name}'))),
          },
        ),
      );
}
