import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Light + dark themes built from the design tokens.
///
/// Component styling (buttons, inputs, cards) lives inside the widgets so that
/// this file only owns colour, type and global surfaces — fewer places for a
/// Flutter version bump to break us.
class AppTheme {
  const AppTheme._();

  static ThemeData light({required bool telugu}) =>
      _build(Brightness.light, telugu: telugu);

  static ThemeData dark({required bool telugu}) =>
      _build(Brightness.dark, telugu: telugu);

  static ThemeData _build(Brightness brightness, {required bool telugu}) {
    final bool isDark = brightness == Brightness.dark;

    final ColorScheme scheme =
        ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: brightness)
            .copyWith(
      primary: isDark ? AppColors.primaryOnDark : AppColors.primary,
      onPrimary: isDark ? AppColors.bgDark : Colors.white,
      secondary: isDark ? AppColors.secondaryOnDark : AppColors.secondary,
      onSecondary: Colors.white,
      surface: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      onSurface: isDark ? AppColors.inkDark : AppColors.ink,
      error: AppColors.danger,
      onError: Colors.white,
    );

    final TextTheme text = AppTypography.textTheme(telugu: telugu).apply(
      bodyColor: isDark ? AppColors.inkDark : AppColors.ink,
      displayColor: isDark ? AppColors.inkDark : AppColors.ink,
    );

    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    return base.copyWith(
      scaffoldBackgroundColor: isDark ? AppColors.bgDark : AppColors.cloud,
      canvasColor: isDark ? AppColors.bgDark : AppColors.cloud,
      textTheme: text,
      dividerColor: isDark ? AppColors.mistDark : AppColors.mist,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.bgDark : AppColors.cloud,
        foregroundColor: isDark ? AppColors.inkDark : AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        indicatorColor: isDark ? AppColors.surfaceAltDark : AppColors.primaryLight,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (Set<WidgetState> states) {
            final bool selected = states.contains(WidgetState.selected);
            return text.labelSmall?.copyWith(
              color: selected
                  ? (isDark ? AppColors.primaryOnDark : AppColors.primary)
                  : (isDark ? AppColors.slateDark : AppColors.slate),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            );
          },
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
          (Set<WidgetState> states) {
            final bool selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 24,
              color: selected
                  ? (isDark ? AppColors.primaryOnDark : AppColors.primary)
                  : (isDark ? AppColors.slateDark : AppColors.slate),
            );
          },
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.surfaceAltDark : AppColors.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusXl),
          ),
        ),
        showDragHandle: true,
      ),
    );
  }
}
