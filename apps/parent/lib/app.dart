import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import 'api/parent_api.dart';
import 'call/call_coordinator.dart';
import 'models/child.dart';
import 'session/children_model.dart';
import 'screens/login_screen.dart';
import 'screens/in_call_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/recharge_sheet.dart';
import 'screens/shell_screen.dart';
import 'session/refill_controller.dart';
import 'session/session_controller.dart';

class ParentApp extends StatelessWidget {
  const ParentApp({super.key, required this.session, required this.api, this.openCheckout, this.coordinator, this.recharge = true});
  final SessionController session;
  final ParentApi api;

  /// Opens the hosted checkout in an in-app browser tab; main.dart wires url_launcher.
  final Future<bool> Function(Uri)? openCheckout;

  /// False on iOS: App Store rules (3.1.1) forbid selling call minutes outside in-app purchase,
  /// so iPhone parents don't see Recharge at all; they recharge on Android or with the school.
  final bool recharge;

  /// Answers calls; null in tests that don't exercise calling.
  final CallCoordinator? coordinator;
  static final _messenger = GlobalKey<ScaffoldMessengerState>();

  Future<void> _recharge(BuildContext context, Child child, ChildrenModel model) async {
    final controller = RefillController(api, openCheckout ?? (_) async => false);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SdColors.porcelain,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (_) => SafeArea(child: RechargeSheet(child: child, controller: controller)),
    );
    controller.dispose();
    await model.load();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Smart Student Dialer',
        debugShowCheckedModeBanner: false,
        theme: sdTheme(),
        scaffoldMessengerKey: _messenger,
        home: ListenableBuilder(
          listenable: Listenable.merge([session, ?coordinator]),
          builder: (context, _) {
            final co = coordinator;
            final error = co?.lastError;
            if (co != null && error != null) {
              co.clearError();
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _messenger.currentState?.showSnackBar(SnackBar(content: Text(error))));
            }
            if (co?.active != null) {
              return InCallScreen(coordinator: co!, onMinimize: Platform.isAndroid ? minimizeCall : null);
            }
            if (session.restoring) return const Scaffold(body: GlassBackdrop(child: SizedBox()));
            if (session.signedIn) return ShellScreen(api: api, session: session, onRecharge: recharge ? _recharge : null);
            if (session.awaitingOtp) return OtpScreen(session: session);
            return LoginScreen(session: session);
          },
        ),
      );
}
