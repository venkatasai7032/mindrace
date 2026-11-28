import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/language_toggle.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';

/// S04 — the DPDP consent notice.
///
/// Rules this screen must keep (docs/05-compliance-and-safety.md §8):
///  * itemised, plain language, before any checkbox
///  * Telugu or English, switchable *before* consent
///  * one required checkbox + three separate, never pre-ticked optionals
///  * grievance officer contact visible on the same screen
///  * refusing an optional purpose does not block the app
/// Nothing about the child is written until this screen is submitted.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _core = false;
  bool _leaderboard = false;
  bool _notifications = false;
  bool _crashReports = false;
  bool _loading = false;
  String? _banner;

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String languageCode = Localizations.localeOf(context).languageCode;

    if (!_core) {
      setState(() => _banner = l10n.consentMustAgree);
      return;
    }
    setState(() {
      _loading = true;
      _banner = null;
    });
    try {
      await ref.read(authActionsProvider).acceptConsent(
            noticeLanguage: languageCode == 'te' ? 'te' : 'en',
            leaderboard: _leaderboard,
            notifications: _notifications,
            crashReports: _crashReports,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _banner = l10n.failureText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    final List<({IconData icon, String title, String body})> sections =
        <({IconData icon, String title, String body})>[
      (icon: Icons.badge_outlined, title: l10n.consentDataTitle, body: l10n.consentDataBody),
      (icon: Icons.block, title: l10n.consentNotCollectTitle, body: l10n.consentNotCollectBody),
      (icon: Icons.tune, title: l10n.consentPurposeTitle, body: l10n.consentPurposeBody),
      (icon: Icons.visibility_outlined, title: l10n.consentWhoTitle, body: l10n.consentWhoBody),
      (icon: Icons.timer_outlined, title: l10n.consentRetentionTitle, body: l10n.consentRetentionBody),
      (icon: Icons.gavel_outlined, title: l10n.consentRightsTitle, body: l10n.consentRightsBody),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.consentTitle),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.md),
            child: Center(child: LanguageToggle()),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.consentIntro, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: AppSpacing.lg),
                    for (final section in sections) ...<Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(section.icon, size: 20, color: theme.colorScheme.primary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(section.title, style: theme.textTheme.titleSmall),
                                const SizedBox(height: 2),
                                Text(section.body, style: theme.textTheme.bodyMedium),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    const Divider(),
                    const SizedBox(height: AppSpacing.sm),
                    Text(l10n.consentChoicesTitle, style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    _ConsentCheckbox(
                      value: _core,
                      onChanged: (bool? value) => setState(() => _core = value ?? false),
                      label: l10n.consentCoreLabel,
                      emphasised: true,
                    ),
                    _ConsentCheckbox(
                      value: _leaderboard,
                      onChanged: (bool? value) =>
                          setState(() => _leaderboard = value ?? false),
                      label: l10n.consentLeaderboardLabel,
                    ),
                    _ConsentCheckbox(
                      value: _notifications,
                      onChanged: (bool? value) =>
                          setState(() => _notifications = value ?? false),
                      label: l10n.consentNotificationsLabel,
                    ),
                    _ConsentCheckbox(
                      value: _crashReports,
                      onChanged: (bool? value) =>
                          setState(() => _crashReports = value ?? false),
                      label: l10n.consentCrashLabel,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '${l10n.consentOfficer}: ${AppConfig.grievanceEmail}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      '${l10n.settingsConsentVersion}: ${AppConfig.consentVersion}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Column(
                children: <Widget>[
                  if (_banner != null) ...<Widget>[
                    ErrorBanner(message: _banner!),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppButton(
                    label: l10n.consentAccept,
                    isLoading: _loading,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsentCheckbox extends StatelessWidget {
  const _ConsentCheckbox({
    required this.value,
    required this.onChanged,
    required this.label,
    this.emphasised = false,
  });

  final bool value;
  final ValueChanged<bool?> onChanged;
  final String label;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: theme.colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  label,
                  style: emphasised
                      ? theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
                      : theme.textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
