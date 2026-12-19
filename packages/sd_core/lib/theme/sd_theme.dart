import 'package:flutter/material.dart';

import 'sd_colors.dart';

const sdFont = 'packages/sd_core/Figtree';
const sdMono = 'packages/sd_core/DMMono';

ThemeData sdTheme() {
  final radius = BorderRadius.circular(16);
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: sdFont,
    colorScheme: ColorScheme.fromSeed(
      seedColor: SdColors.teal,
      primary: SdColors.teal,
      onPrimary: Colors.white,
      surface: SdColors.porcelain,
      onSurface: SdColors.carbon,
      error: SdColors.signalText,
    ),
    scaffoldBackgroundColor: SdColors.teal,
  );
  return base.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: SdColors.teal,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontFamily: sdFont, fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: SdColors.teal,
        side: const BorderSide(color: SdColors.teal),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.6),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
    ),
  );
}
