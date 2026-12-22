import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sd_core/sd_core.dart';

/// Shared sign-in layout: logo on the backdrop, then a glass panel.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GlassBackdrop(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                SvgPicture.asset('assets/logo.svg', width: 96, height: 96, semanticsLabel: 'Smart Student Dialer'),
                const SizedBox(height: 24),
                GlassPanel(child: child),
              ]),
            ),
          ),
        ),
      );
}

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});
  final String? text;

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(text!, style: const TextStyle(color: SdColors.signalText, fontWeight: FontWeight.w500)),
        );
}
