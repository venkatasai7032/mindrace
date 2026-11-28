import 'package:flutter/material.dart';

/// Type scale from docs/design-tokens.json.
///
/// Telugu conjuncts need ~15% more line height than Latin, so the text theme is
/// built per-locale instead of hoping one line height fits both scripts.
class AppTypography {
  const AppTypography._();

  static TextTheme textTheme({required bool telugu}) {
    final double factor = telugu ? 1.15 : 1.0;

    TextStyle style({
      required double size,
      required FontWeight weight,
      required double height,
      double spacing = 0,
    }) {
      return TextStyle(
        fontSize: size,
        fontWeight: weight,
        height: height * factor,
        letterSpacing: spacing,
      );
    }

    return TextTheme(
      displayLarge: style(size: 40, weight: FontWeight.w800, height: 1.15, spacing: -0.5),
      displayMedium: style(size: 32, weight: FontWeight.w800, height: 1.18),
      headlineLarge: style(size: 28, weight: FontWeight.w700, height: 1.25, spacing: -0.2),
      headlineMedium: style(size: 22, weight: FontWeight.w700, height: 1.30),
      titleLarge: style(size: 20, weight: FontWeight.w700, height: 1.30),
      titleMedium: style(size: 18, weight: FontWeight.w600, height: 1.35),
      titleSmall: style(size: 16, weight: FontWeight.w600, height: 1.35),
      bodyLarge: style(size: 15, weight: FontWeight.w400, height: 1.45),
      bodyMedium: style(size: 14, weight: FontWeight.w400, height: 1.45),
      bodySmall: style(size: 12, weight: FontWeight.w500, height: 1.40),
      labelLarge: style(size: 16, weight: FontWeight.w700, height: 1.20),
      labelMedium: style(size: 13, weight: FontWeight.w600, height: 1.25),
      labelSmall: style(size: 11, weight: FontWeight.w600, height: 1.25),
    );
  }
}
