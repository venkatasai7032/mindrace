import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Help / about, reachable AFTER signup.
///
/// Gap-list row 11: "How it works" existed only inside onboarding, so a parent who
/// wanted the rules again three weeks later had to sign out and pretend to be new.
/// No new claims live here — every line restates something the app already does,
/// and the honest limits (no AI grading, no guaranteed result) are stated where a
/// parent will actually read them.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  static const String routeName = '/me/help';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            SectionHeader(title: l10n.helpHowItWorks),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final String line in <String>[
                    l10n.helpDayLine,
                    l10n.helpXpLine,
                    l10n.helpStreakLine,
                    l10n.helpParentLine,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(Icons.check, size: 16),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(line, style: theme.textTheme.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            SectionHeader(title: l10n.helpFaq),
            const SizedBox(height: AppSpacing.sm),
            // Plain expansions, not a web view: this has to work offline.
            for (final ({String q, String a}) faq in <({String q, String a})>[
              (q: l10n.helpFaqOfflineQ, a: l10n.helpFaqOfflineA),
              (q: l10n.helpFaqXpQ, a: l10n.helpFaqXpA),
              (q: l10n.helpFaqDataQ, a: l10n.helpFaqDataA),
              (q: l10n.helpFaqGoalQ, a: l10n.helpFaqGoalA),
            ]) ...<Widget>[
              AppCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  title: Text(faq.q, style: theme.textTheme.titleSmall),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(faq.a, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],

            const SizedBox(height: AppSpacing.lg),
            SectionHeader(title: l10n.helpAbout),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(AppConfig.appName, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    l10n.helpAboutBody,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // The two honest limits, stated where a paying parent reads them.
                  Text(l10n.helpNoAiClaim,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.steel,
                      )),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(l10n.helpNoGuarantee,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.steel,
                      )),
                  const SizedBox(height: AppSpacing.sm),
                  Text('${l10n.settingsAppVersion}: ${AppConfig.appVersion}',
                      style: theme.textTheme.bodySmall),
                  Text('${l10n.settingsSupport}: ${AppConfig.supportEmail}',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
