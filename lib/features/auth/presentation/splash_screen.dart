import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/app_session.dart';
import 'session_provider.dart';

/// First frame. Also the only place the user sees a session error (no network,
/// Firebase misconfigured) instead of an endless spinner.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<AppSession> session = ref.watch(sessionProvider);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  height: 96,
                  width: 96,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🐯', style: TextStyle(fontSize: 48)),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(AppConfig.appName, style: theme.textTheme.headlineLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.splashTagline,
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (session.hasError) ...<Widget>[
                  const Icon(Icons.cloud_off, color: AppColors.danger, size: 28),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.errNetwork,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(sessionProvider),
                    child: Text(l10n.actionRetry),
                  ),
                ] else
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
