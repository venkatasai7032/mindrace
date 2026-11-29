import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/auth_actions.dart';
import '../../auth/presentation/parent_gate.dart';
import 'weekly_report_screen.dart';
import '../../auth/presentation/session_provider.dart';
import '../../progress/presentation/progress_providers.dart';
import 'widgets/badge_grid.dart';
import 'widgets/pit_stop_pass_card.dart';
import 'widgets/rank_card.dart';

/// Me tab: identity + the two adult-protected destinations that exist today.
/// Parent zone (report), badges and leaderboard arrive in Phase 6 — they are not
/// listed here yet, so no tile is ever a dead end.
class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ChildProfile? child = ref.watch(activeChildProvider);

    if (child == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final int level = AppConfig.levelForXp(child.xp);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMe)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            AppCard(
              child: Row(
                children: <Widget>[
                  AppAvatar(avatarId: child.avatarId, level: level, size: 64),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          child.nickname,
                          style: theme.textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.meClassMedium(
                            child.classLevel,
                            _mediumLabel(l10n, child.medium),
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.levelColor(level).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          ),
                          child: Text(
                            '${l10n.meLevel} ${AppConfig.levelName(level)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.levelColor(level),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            RankCard(l10n: l10n, xp: child.xp, level: level),
            const SizedBox(height: AppSpacing.sm),
            BadgeGrid(
              l10n: l10n,
              snapshot: ref.watch(badgeSnapshotProvider),
            ),
            const SizedBox(height: AppSpacing.sm),
            PitStopPassCard(
              l10n: l10n,
              held: child.passes,
              coins: child.coins,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  // V2: the goal flow. Shown only when the build has goal packs,
                  // so the school flavor keeps a four-row card with no dead entry.
                  if (AppConfig.goalPacksEnabled) ...<Widget>[
                    ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: Text(l10n.goalPickerTitle),
                      subtitle: Text(l10n.goalPickerSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(routeGoal),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.speed_outlined),
                      title: Text(l10n.readinessTitle),
                      subtitle: Text(l10n.readinessNotMeasured),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go('/me/readiness'),
                    ),
                    const Divider(height: 1),
                  ],
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: Text(l10n.meSettings),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/me/settings'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.insights_outlined),
                    title: Text(l10n.meReport),
                    subtitle: Text(l10n.meReportSubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openWeeklyReport(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(l10n.mePrivacy),
                    subtitle: Text(l10n.mePrivacySubtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final bool ok = await showParentGate(context);
                      if (!context.mounted || !ok) return;
                      context.go('/me/privacy');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.meSignOut,
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                final bool ok = await showParentGate(context);
                if (!ok) return;
                await ref.read(authActionsProvider).signOut();
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${AppConfig.appName} ${AppConfig.appVersion} · ${AppConfig.buildTarget}',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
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
}
