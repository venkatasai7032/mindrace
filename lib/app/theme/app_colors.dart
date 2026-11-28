import 'package:flutter/material.dart';

/// Brand palette — mirrors docs/design-tokens.json. Never hardcode a hex in a
/// widget; add it here (and in the tokens file) if something is missing.
class AppColors {
  const AppColors._();

  // Core
  static const Color primary = Color(0xFF2C2BE8); // Turbo Indigo
  static const Color primaryDark = Color(0xFF1B1AA8);
  static const Color primaryLight = Color(0xFFE8E7FF);
  static const Color primaryOnDark = Color(0xFF7C74FF);

  static const Color secondary = Color(0xFFFF6A2B); // Sprint Orange
  static const Color secondaryOnDark = Color(0xFFFF8A55);

  static const Color gold = Color(0xFFFFC53D); // Podium Gold
  static const Color success = Color(0xFF16A34A);
  static const Color successText = Color(0xFF0F7B3D);
  static const Color danger = Color(0xFFDC2626);
  static const Color warning = Color(0xFFF59E0B);

  // Neutrals (light)
  static const Color ink = Color(0xFF0B1020);
  static const Color slate = Color(0xFF4A5468);
  static const Color steel = Color(0xFF8A93A6);
  static const Color mist = Color(0xFFE6E9F0);
  static const Color cloud = Color(0xFFF5F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);

  // Neutrals (dark)
  static const Color bgDark = Color(0xFF0B1020);
  static const Color surfaceDark = Color(0xFF151C33);
  static const Color surfaceAltDark = Color(0xFF1E2745);
  static const Color mistDark = Color(0xFF2A3350);
  static const Color inkDark = Color(0xFFF2F4FA);
  static const Color slateDark = Color(0xFFA8B0C4);

  // Semantic
  static const Color streakStart = secondary;
  static const Color streakEnd = Color(0xFFFFB020);
  static const Color coin = gold;
  static const Color locked = steel;

  static const List<Color> streakGradient = <Color>[streakStart, streakEnd];

  /// Level frame colours (index 0 == Rookie).
  static const List<Color> levelColors = <Color>[
    Color(0xFF8A93A6),
    Color(0xFF2C2BE8),
    Color(0xFF00A3FF),
    Color(0xFFFFB020),
    Color(0xFFFF3D8B),
  ];

  static Color levelColor(int level) {
    if (level < 1) return levelColors.first;
    if (level > levelColors.length) return levelColors.last;
    return levelColors[level - 1];
  }
}
