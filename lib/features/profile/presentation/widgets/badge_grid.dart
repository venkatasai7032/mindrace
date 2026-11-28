// `hide Badge`: Flutter 3.x ships a Material `Badge` widget that collides
// with our domain model of the same name.
import 'package:flutter/material.dart' hide Badge;

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../progress/domain/badge.dart';

/// The badge shelf. Badges are **derived** from the child's counters (no
/// `badges` collection), so this is a pure render of `Badges.earned()`.
class BadgeGrid extends StatelessWidget {
  const BadgeGrid({super.key, required this.l10n, required this.snapshot});

  final AppLocalizations l10n;
  final BadgeSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Set<BadgeId> earned = Badges.earned(snapshot);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.military_tech_outlined, color: AppColors.gold),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.meBadges, style: theme.textTheme.titleMedium),
              ),
              Text(
                l10n.meBadgesCount(earned.length, Badges.all.length),
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final Badge badge in Badges.all)
                _BadgeChip(
                  label: badgeLabel(l10n, badge.id),
                  earned: earned.contains(badge.id),
                  progress: Badges.progress(badge, snapshot),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One place that maps a badge id to its two-language title.
String badgeLabel(AppLocalizations l10n, BadgeId id) {
  switch (id) {
    case BadgeId.firstLap:
      return l10n.badgeTitleFirstLap;
    case BadgeId.lap7:
      return l10n.badgeTitleLap7;
    case BadgeId.lap30:
      return l10n.badgeTitleLap30;
    case BadgeId.streak3:
      return l10n.badgeTitleStreak3;
    case BadgeId.streak7:
      return l10n.badgeTitleStreak7;
    case BadgeId.streak30:
      return l10n.badgeTitleStreak30;
    case BadgeId.quiz10:
      return l10n.badgeTitleQuiz10;
    case BadgeId.quiz50:
      return l10n.badgeTitleQuiz50;
    case BadgeId.game10:
      return l10n.badgeTitleGame10;
    case BadgeId.xp1000:
      return l10n.badgeTitleXp1000;
    case BadgeId.xp5000:
      return l10n.badgeTitleXp5000;
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.earned,
    required this.progress,
  });

  final String label;
  final bool earned;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color tint = earned ? AppColors.gold : theme.dividerColor;

    return Container(
      width: 104,
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: earned
            ? AppColors.gold.withValues(alpha: 0.12)
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: tint),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            earned ? Icons.emoji_events : Icons.lock_outline,
            size: 18,
            color: earned ? AppColors.gold : AppColors.steel,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: theme.textTheme.labelSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (!earned) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: theme.dividerColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
