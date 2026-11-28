import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Flat card: 1 dp border, no shadow (shadows look muddy on cheap LCD panels and
/// cost GPU on old Adreno chips). Optional tap target keeps the ink ripple.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.backgroundColor,
    this.borderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusLg);
    final Color bg = backgroundColor ?? theme.colorScheme.surface;

    return Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: borderColor ?? theme.dividerColor),
          ),
          child: child,
        ),
      ),
    );
  }
}
