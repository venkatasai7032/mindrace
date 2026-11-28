import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/language_toggle.dart';
import '../../../l10n/generated/app_localizations.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Align(alignment: Alignment.centerRight, child: LanguageToggle()),
              const Spacer(),
              Center(
                child: Container(
                  height: 120,
                  width: 120,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[AppColors.primary, Color(0xFF4B3BFF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(32),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🐯', style: TextStyle(fontSize: 64)),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                AppConfig.appName,
                style: theme.textTheme.displayLarge?.copyWith(letterSpacing: -1),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.welcomeTitle,
                style: theme.textTheme.titleMedium?.copyWith(color: AppColors.slate),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              Text(
                l10n.welcomeParentNote,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.steel),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: l10n.welcomeGetStarted,
                onPressed: () => context.go('/audience'),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: l10n.welcomeHaveAccount,
                variant: AppButtonVariant.text,
                onPressed: () => context.go('/sign-in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
