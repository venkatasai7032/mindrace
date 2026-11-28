import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/session_provider.dart';
import '../../lap/data/daily_task_catalog.dart';
import '../../lap/domain/lap_engine.dart';
import '../../lap/domain/lap_state.dart';
import '../../lap/presentation/lap_providers.dart';
import 'award_message.dart';
import 'widgets/task_tile.dart';

/// `/track/tasks` — nested under the Track branch in `lib/app/router.dart`, so
/// the bottom bar stays visible. Defined here (not in router.dart) to keep the
/// import direction one-way: router → screens.
const String routeTasks = '/track/tasks';

/// Daily Tasks — the three habits of the day.
///
/// Same transaction as the Track screen: one tap = task + (maybe) lap bonus +
/// streak bonus, written atomically. The page updates itself from the Firestore
/// listener, so nothing here needs to keep local state in sync by hand.
class DailyTasksScreen extends ConsumerStatefulWidget {
  const DailyTasksScreen({super.key});

  @override
  ConsumerState<DailyTasksScreen> createState() => _DailyTasksScreenState();
}

class _DailyTasksScreenState extends ConsumerState<DailyTasksScreen> {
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
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(awardMessage(l10n, transition))),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.failureText(error))),
      );
    } finally {
      if (mounted) setState(() => _busyTaskIds.remove(taskId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ChildProfile? child = ref.watch(activeChildProvider);
    final LapState? lap = ref.watch(todayLapProvider).value;
    final List<DailyTask> tasks = ref.watch(todayTasksProvider);
    final AsyncValue<DailyTaskCatalog> catalogAsync =
        ref.watch(dailyTaskCatalogProvider);
    final String languageCode = Localizations.localeOf(context).languageCode;

    final bool lapComplete = lap?.isComplete ?? false;
    final int tasksDone = lap?.tasksDone ?? 0;
    final int tasksTotal = lap?.tasksTotal ?? AppConfig.dailyTaskCount;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tasksTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Text(l10n.tasksSubtitle, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),

            // ------------------------------------------------------- progress
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.tasksProgress(tasksDone, tasksTotal),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (child != null && child.streakCurrent > 0)
                        Text(
                          l10n.trackStreakLabel(child.streakCurrent),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.secondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: LinearProgressIndicator(
                      value: tasksTotal == 0 ? 0 : tasksDone / tasksTotal,
                      minHeight: 10,
                      backgroundColor: theme.dividerColor,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            if (lapComplete) ...<Widget>[
              AppCard(
                backgroundColor: AppColors.success.withValues(alpha: 0.10),
                borderColor: AppColors.success.withValues(alpha: 0.40),
                child: Row(
                  children: <Widget>[
                    const Text('🎉', style: TextStyle(fontSize: 30)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.tasksAllDoneTitle,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.tasksAllDoneBody,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            // ---------------------------------------------------------- habits
            if (tasks.isEmpty)
              AppCard(
                child: Row(
                  children: <Widget>[
                    if (catalogAsync.hasError)
                      const Icon(Icons.wifi_off, color: AppColors.danger, size: 22)
                    else
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        catalogAsync.hasError
                            ? l10n.tasksLoadFailed
                            : l10n.tasksLoading,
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
                  onTap: () => _completeTask(task.id),
                  awardLabel: l10n.awardXpCoins(
                    AppConfig.taskXp,
                    AppConfig.taskCoins,
                  ),
                  markLabel: l10n.tasksMarkDone,
                  doneLabel: l10n.tasksDone,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],

          ],
        ),
      ),
    );
  }
}
