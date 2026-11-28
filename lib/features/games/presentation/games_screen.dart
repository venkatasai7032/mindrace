import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../lap/domain/lap_state.dart';
import '../../lap/presentation/lap_providers.dart';
import '../domain/game_kind.dart';
import 'game_providers.dart';

/// Routes for the three games (nested under `/play`, so the bottom bar stays).
const String routePlayMemory = '/play/memory';
const String routePlaySequence = '/play/sequence';
const String routePlayMaths = '/play/quick-maths';

/// The Play tab: three single-player brain games, no leaderboard pressure
/// (spec §7.4). Two paid sessions a day; after that it is honest practice.
class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final LapState? lap = ref.watch(todayLapProvider).value;
    final int left = ref.watch(paidSessionsLeftProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.gamesTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            AppCard(
              child: Row(
                children: <Widget>[
                  Icon(
                    left > 0 ? Icons.bolt : Icons.self_improvement,
                    color: left > 0 ? AppColors.secondary : AppColors.steel,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      left > 0
                          ? l10n.gameSessionsLeft(left)
                          : l10n.gamePracticeOnly,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _GameTile(
              emoji: '🧠',
              title: l10n.gameMemoryTitle,
              subtitle: l10n.gameMemorySubtitle,
              paidAlready: lap?.gamePaidKinds.contains(GameKind.memory.id) ?? false,
              onTap: () => context.push(routePlayMemory),
            ),
            _GameTile(
              emoji: '🎵',
              title: l10n.gameSequenceTitle,
              subtitle: l10n.gameSequenceSubtitle,
              paidAlready: lap?.gamePaidKinds.contains(GameKind.sequence.id) ?? false,
              onTap: () => context.push(routePlaySequence),
            ),
            _GameTile(
              emoji: '⚡',
              title: l10n.gameQuickMathsTitle,
              subtitle: l10n.gameQuickMathsSubtitle,
              paidAlready:
                  lap?.gamePaidKinds.contains(GameKind.quickMaths.id) ?? false,
              onTap: () => context.push(routePlayMaths),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.paidAlready,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final bool paidAlready;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Text(emoji, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleMedium),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (paidAlready)
            const Icon(Icons.check_circle, size: 18, color: AppColors.success)
          else
            const Icon(Icons.play_circle_outline, color: AppColors.secondary),
        ],
      ),
    );
  }
}
