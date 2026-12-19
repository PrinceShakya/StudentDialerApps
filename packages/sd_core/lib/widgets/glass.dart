import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/sd_colors.dart';

/// Blurred teal backdrop with a warm glow and soft tree shapes. No building (spec §3).
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0B6B69), SdColors.teal, Color(0xFF0E3B3A)],
            ),
          ),
        ),
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: const CustomPaint(painter: _BackdropPainter()),
        ),
        SafeArea(child: child),
      ]);
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas c, Size s) {
    c.drawCircle(Offset(s.width * 0.8, s.height * 0.12), s.width * 0.45,
        Paint()..color = SdColors.sidecar.withValues(alpha: 0.35));
    final tree = Paint()..color = const Color(0xFF0A2E2D).withValues(alpha: 0.55);
    for (final (x, r) in [(0.1, 0.28), (0.4, 0.22), (0.75, 0.3), (1.0, 0.2)]) {
      c.drawCircle(Offset(s.width * x, s.height * 0.95), s.width * r, tree);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Frosted panel: Porcelain at 78% over the blurred backdrop, radius 32.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(24)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: SdColors.porcelain.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// Raised white tile inside a panel (cards, rows).
class RaisedTile extends StatelessWidget {
  const RaisedTile({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

/// Recessed well (inputs, quiet groups): white at 42%.
class RecessedWell extends StatelessWidget {
  const RecessedWell({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(padding: padding, child: child),
      );
}

class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: SdColors.teal, borderRadius: BorderRadius.circular(12)),
        child: Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
