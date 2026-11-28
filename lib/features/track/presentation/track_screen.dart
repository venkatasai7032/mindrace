import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/phase_chip.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/auth_actions.dart';
import '../../auth/presentation/session_provider.dart';

/// Track (Home) — Phase 1 version.
///
/// It reads real data (child, level, XP, streak) and shows the lap rail at 0/3.
/// The lap engine itself arrives in Phase 2, so the start button is deliberately
/// disabled rather than pretending to work.
class TrackScreen extends ConsumerWidget {
  const TrackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ChildProfile? child = ref.watch(activeChildProvider);

    if (child == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final int level = AppConfig.levelForXp(child.xp);
    final double progress = AppConfig.levelProgress(child.xp);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Row(
              children: <Widget>[
                AppAvatar(avatarId: child.avatarId, level: level, size: 48),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.trackGreeting(child.nickname),
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        l10n.meClassMedium(
                          child.classLevel,
                          _mediumLabel(l10n, child.medium),
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _StatPill(
                  icon: Icons.local_fire_department,
                  value: '${child.streakCurrent}',
                  color: AppColors.secondary,
                ),
                const SizedBox(width: AppSpacing.xs),
                _StatPill(
                  icon: Icons.monetization_on_outlined,
                  value: '${child.coins}',
                  color: AppColors.gold,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        AppConfig.levelName(level),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.levelColor(level),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${child.xp} XP',
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: theme.dividerColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.levelColor(level),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    AppConfig.xpToNextLevel(child.xp) == 0
                        ? l10n.trackMaxLevel
                        : l10n.trackXpToNext(AppConfig.xpToNextLevel(child.xp)),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Text(l10n.trackLapTitle, style: theme.textTheme.titleMedium),
                const SizedBox(width: AppSpacing.xs),
                const PhaseChip(phase: 2),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: <Widget>[
                  _LapRow(
                    icon: Icons.checklist_rtl,
                    label: l10n.lapTasks,
                    trailing: '0/3',
                  ),
                  const Divider(height: AppSpacing.lg),
                  _LapRow(
                    icon: Icons.bolt,
                    label: l10n.lapQuiz,
                    trailing: l10n.lapNotStarted,
                  ),
                  const Divider(height: AppSpacing.lg),
                  _LapRow(
                    icon: Icons.sports_esports,
                    label: l10n.lapGame,
                    trailing: l10n.lapNotStarted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.lapStart,
                    onPressed: null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Row(
                children: <Widget>[
                  const Text('🐯', style: TextStyle(fontSize: 26)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.coachFresh,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            if ((ref.watch(childrenProvider).value?.length ?? 0) > 1) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                children: <Widget>[
                  for (final ChildProfile other
                      in ref.watch(childrenProvider).value ?? const <ChildProfile>[])
                    ChoiceChip(
                      label: Text(other.nickname),
                      selected: other.childId == child.childId,
                      onSelected: (_) => _selectChild(ref, other.childId),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _mediumLabel(AppLocalizations l10n, String medium) {
    switch (medium) {
      case 'te':
        return l10n.mediumTe;
      case 'en':
        return l10n.mediumEn;
      default:
        return l10n.mediumBi;
    }
  }

  static void _selectChild(WidgetRef ref, String childId) {
    unawaited(ref.read(authActionsProvider).selectChild(childId));
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.value, required this.color});

  final IconData icon;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 2),
          Text(value, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _LapRow extends StatelessWidget {
  const _LapRow({required this.icon, required this.label, required this.trailing});

  final IconData icon;
  final String label;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
        Text(trailing, style: theme.textTheme.labelMedium),
      ],
    );
  }
}
