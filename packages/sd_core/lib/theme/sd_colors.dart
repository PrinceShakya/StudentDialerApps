import 'package:flutter/painting.dart';

/// Spec §3 palette. Orange is for alerts only; orange text uses [signalText] for contrast.
abstract final class SdColors {
  static const teal = Color(0xFF035352);
  static const carbon = Color(0xFF172626);
  static const porcelain = Color(0xFFF0F2ED);
  static const sidecar = Color(0xFFF3E8BC);
  static const signal = Color(0xFFE47748);
  static const signalText = Color(0xFF8F3A16);
  static const muted = Color(0xFF4A5B5A);
}
