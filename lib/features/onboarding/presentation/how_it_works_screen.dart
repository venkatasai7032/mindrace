import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    final List<({String emoji, String title, String body})> cards =
        <({String emoji, String title, String body})>[
      (emoji: '🏁', title: l10n.how1Title, body: l10n.how1Body),
      (emoji: '🔥', title: l10n.how2Title, body: l10n.how2Body),
      (emoji: '🎯', title: l10n.how3Title, body: l10n.how3Body),
    ];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.howTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.lg),
              for (final card in cards) ...<Widget>[
                AppCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(card.emoji, style: const TextStyle(fontSize: 30)),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(card.title, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Text(card.body, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const Spacer(),
              AppButton(
                label: l10n.howStart,
                onPressed: () => context.go('/add-child'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
