import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Rank card (Phase 6): the level the child is in, how far to the next one, and
/// the reassurance that levels are never lost (spec §7.1).
class RankCard extends StatelessWidget {
  const RankCard({
    super.key,
    required this.l10n,
    required this.xp,
    required this.level,
  });

  final AppLocalizations l10n;
  final int xp;
  final int level;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool top = level >= AppConfig.levelThresholds.length;
    final int toNext = AppConfig.xpToNextLevel(xp);
    final Color accent = AppColors.levelColor(level);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.workspace_premium_outlined, color: accent),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.meRank, style: theme.textTheme.titleMedium),
              ),
              Text(
                AppConfig.levelName(level),
                style: theme.textTheme.titleSmall?.copyWith(color: accent),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: LinearProgressIndicator(
              value: AppConfig.levelProgress(xp),
              minHeight: 8,
              backgroundColor: theme.dividerColor,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            top
                ? l10n.meRankTop
                : l10n.meRankToNext(
                    toNext,
                    AppConfig.levelName(level + 1),
                  ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
