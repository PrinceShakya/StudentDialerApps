import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sd_core/sd_core.dart';

/// Tablet sign-in layout: logo and school name on the backdrop, then a centred glass panel.
class KioskLayout extends StatelessWidget {
  const KioskLayout({super.key, required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: GlassBackdrop(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                SvgPicture.asset('assets/logo.svg', width: 112, height: 112, semanticsLabel: 'Smart Student Dialer'),
                const SizedBox(height: 16),
                if (title != null)
                  Text(
                    title!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                Text('Smart Student Dialer', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                const SizedBox(height: 24),
                GlassPanel(padding: const EdgeInsets.all(32), child: child),
              ],
            ),
          ),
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
          child: Text(
            text!,
            style: const TextStyle(color: SdColors.signalText, fontWeight: FontWeight.w500),
          ),
        );
}
