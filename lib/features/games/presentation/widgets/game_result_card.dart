import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// The one result card every game shows, so "what did I earn?" is answered in
/// the same shape three times.
///
/// When the day's paid sessions are used up (or the game kind already paid),
/// the card says **practice** instead of showing a fake +0 XP row.
class GameResultCard extends StatelessWidget {
  const GameResultCard({
    super.key,
    required this.l10n,
    required this.emoji,
    required this.title,
    required this.scoreLine,
    required this.xp,
    required this.coins,
    required this.practiceOnly,
    required this.saving,
    required this.error,
    required this.onAgain,
    required this.onDone,
  });

  final AppLocalizations l10n;
  final String emoji;
  final String title;
  final String scoreLine;
  final int xp;
  final int coins;
  final bool practiceOnly;
  final bool saving;
  final String? error;
  final VoidCallback onAgain;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(emoji, style: const TextStyle(fontSize: 36)),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xxs),
          Text(scoreLine, style: theme.textTheme.bodyMedium),
          const Divider(height: AppSpacing.lg),
          if (practiceOnly)
            Text(
              l10n.gamePracticeOnly,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.slate),
            )
          else
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.quizResultXp(xp),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Text(
                  l10n.quizResultCoins(coins),
                  style: theme.textTheme.titleSmall?.copyWith(color: AppColors.gold),
                ),
              ],
            ),
          if (saving) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(l10n.quizSettling, style: theme.textTheme.bodySmall),
              ],
            ),
          ],
          if (error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              error ?? '',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(label: l10n.gamePlayAgain, onPressed: saving ? null : onAgain),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.gameDone,
            variant: AppButtonVariant.secondary,
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}
