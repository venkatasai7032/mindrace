import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/offline_notice.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/auth_actions.dart';
import '../../auth/presentation/session_provider.dart';
import '../../lap/data/daily_task_catalog.dart';
import '../../lap/domain/lap_day.dart';
import '../../lap/domain/lap_engine.dart';
import '../../lap/domain/lap_state.dart';
import '../../lap/presentation/lap_providers.dart';
import 'award_message.dart';
import 'tasks_screen.dart';
import 'widgets/lap_progress_ring.dart';
import 'widgets/task_tile.dart';

/// Track (Home) — Phase 2.
///
/// One document read (`laps/{childId}_{dateKey}`) renders the whole screen:
/// streak, XP, today's ring and the three habits. Ticking a habit here writes
/// the same transaction as the Tasks screen, so the two can never disagree.
class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key});

  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> {
  /// Task ids with a write in flight (prevents double taps paying twice).
  final Set<String> _busyTaskIds = <String>{};

  Future<void> _completeTask(String taskId) async {
    if (_busyTaskIds.contains(taskId)) return;

    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    setState(() => _busyTaskIds.add(taskId));
    try {
      final LapTransition transition =
          await ref.read(completeTaskProvider)(taskId);
      if (!mounted) return;
      _showSnack(messenger, awardMessage(l10n, transition));
    } catch (error) {
      if (!mounted) return;
      _showSnack(messenger, l10n.failureText(error));
    } finally {
      if (mounted) setState(() => _busyTaskIds.remove(taskId));
    }
  }

  void _showSnack(ScaffoldMessengerState messenger, String text) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ChildProfile? child = ref.watch(activeChildProvider);
    final LapState? lap = ref.watch(todayLapProvider).value;
    final List<DailyTask> tasks = ref.watch(todayTasksProvider);
    final String todayKey = ref.watch(todayKeyProvider).value ?? '';
    final String languageCode = Localizations.localeOf(context).languageCode;

    if (child == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final int level = AppConfig.levelForXp(child.xp);
    final bool lapComplete = lap?.isComplete ?? false;
    final int tasksDone = lap?.tasksDone ?? 0;
    final int tasksTotal = lap?.tasksTotal ?? AppConfig.dailyTaskCount;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Offline is a property of the DATA, not of the screen: the notice sits
            // above every child of this screen so it does not scroll away.
            const OfflineNotice(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                children: <Widget>[
            // ---------------------------------------------------------- header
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
            const SizedBox(height: AppSpacing.md),

            // --------------------------------------------------- level + XP bar
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        AppConfig.levelName(level),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.levelColor(level),
                        ),
                      ),
                      const Spacer(),
                      Text('${child.xp} XP', style: theme.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: LinearProgressIndicator(
                      value: AppConfig.levelProgress(child.xp),
                      minHeight: 8,
                      backgroundColor: theme.dividerColor,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.levelColor(level),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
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

            // ------------------------------------------------------ today's lap
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      LapProgressRing(
                        progress: lap?.progress ?? 0,
                        label: '$tasksDone/$tasksTotal',
                        color: AppColors.levelColor(level),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.trackLapTitle,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.trackTasksDone(tasksDone, tasksTotal),
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              child.streakCurrent > 0
                                  ? l10n.trackStreakLabel(child.streakCurrent)
                                  : l10n.trackStreakZero,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.secondary,
                              ),
                            ),
                            if ((lap?.xpEarned ?? 0) > 0) ...<Widget>[
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                l10n.trackXpEarnedToday(lap?.xpEarned ?? 0),
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.trackWeekTitle, style: theme.textTheme.labelMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  _WeekStrip(
                    todayKey: todayKey,
                    lastLapDateKey: child.streakLastLapDateKey,
                    streak: child.streakCurrent,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: lapComplete ? l10n.trackLapDoneCta : l10n.trackOpenTasks,
                    icon: lapComplete
                        ? Icons.check_circle_outline
                        : Icons.playlist_add_check,
                    onPressed: lapComplete
                        ? null
                        // `routeTasks` is nested under Track in router.dart.
                        : () => context.go(routeTasks),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ---------------------------------------------------------- habits
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.tasksTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  l10n.tasksProgress(tasksDone, tasksTotal),
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (tasks.isEmpty)
              AppCard(
                child: Row(
                  children: <Widget>[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.tasksLoading,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final DailyTask task in tasks) ...<Widget>[
                TaskTile(
                  task: task,
                  languageCode: languageCode,
                  done: lap?.isTaskDone(task.id) ?? false,
                  busy: _busyTaskIds.contains(task.id),
                  enabled: lap != null && lap.hasTask(task.id) && !lapComplete,
                  onTap: () => unawaited(_completeTask(task.id)),
                  awardLabel: l10n.awardXpCoins(
                    AppConfig.taskXp,
                    AppConfig.taskCoins,
                  ),
                  markLabel: l10n.tasksMarkDone,
                  doneLabel: l10n.tasksDone,
                  showWhy: false,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],

            // ------------------------------------------- quiz + game (phase 3/4)
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                children: <Widget>[
                  _LapRow(
                    icon: Icons.bolt,
                    label: l10n.lapQuiz,
                    trailing: l10n.trackLockedSoon(3),
                  ),
                  const Divider(height: AppSpacing.lg),
                  _LapRow(
                    icon: Icons.sports_esports,
                    label: l10n.lapGame,
                    trailing: l10n.trackLockedSoon(4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ------------------------------------------------------------ coach
            AppCard(
              child: Row(
                children: <Widget>[
                  const Text('🐯', style: TextStyle(fontSize: 26)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      _coachLine(l10n, lap, child),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),

            // ---------------------------------------------------- child switcher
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
          ],
        ),
      ),
    );
  }

  /// One sentence, chosen from real state. Never shaming, never FOMO.
  static String _coachLine(
    AppLocalizations l10n,
    LapState? lap,
    ChildProfile child,
  ) {
    if (lap == null) return l10n.coachFresh;
    if (lap.isComplete) return l10n.coachLapDone;

    final int left = lap.tasksTotal - lap.tasksDone;
    if (lap.tasksDone == 0 && child.streakCurrent == 0) return l10n.coachFresh;
    if (left == 1) return l10n.coachTasksLeftOne;
    if (child.streakCurrent > 0) return l10n.coachStreakWaiting(child.streakCurrent);
    return l10n.coachTasksLeft(left);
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

/// The last seven lap days, oldest on the left. Filled = part of the streak.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.todayKey,
    required this.lastLapDateKey,
    required this.streak,
  });

  final String todayKey;
  final String? lastLapDateKey;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (!LapDay.isValidKey(todayKey)) return const SizedBox.shrink();

    final List<String> week = LapDay.windowEndingAt(todayKey, 7);
    final String? lastKey = lastLapDateKey;
    final Set<String> streakDays =
        (lastKey != null && LapDay.isValidKey(lastKey) && streak > 0)
            ? LapDay.windowEndingAt(lastKey, streak > 7 ? 7 : streak).toSet()
            : <String>{};

    return Row(
      children: <Widget>[
        for (final String key in week)
          Container(
            width: 16,
            height: 16,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: streakDays.contains(key)
                  ? AppColors.secondary
                  : theme.dividerColor,
              border: key == todayKey
                  ? Border.all(color: theme.colorScheme.primary, width: 2)
                  : null,
            ),
          ),
      ],
    );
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
