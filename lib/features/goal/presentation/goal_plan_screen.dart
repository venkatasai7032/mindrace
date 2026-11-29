import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/goal_plan.dart';
import 'goal_plan_providers.dart';
import 'goal_session_screen.dart';
import '../../mock/presentation/mock_screen.dart';
import 'goal_target_screen.dart';
import 'placement_screen.dart';

/// The road map (docs/V2-JOURNEYS.md §2.2).
///
/// Shows the first [AppConfig.planHorizonDays] days and says so twice: in the
/// horizon note and in the milestone card. A learner on day 31 sees "the next
/// month opens when its content is ready", not an empty screen and not a
/// countdown to content that does not exist.
class GoalPlanScreen extends ConsumerWidget {
  const GoalPlanScreen({super.key});

  static const String routeName = 'plan';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<GoalPlanResult> asyncPlan = ref.watch(goalPlanProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planHorizonNote(AppConfig.planHorizonDays))),
      body: SafeArea(
        child: asyncPlan.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ErrorBanner(message: l10n.goalLoadFailed),
          ),
          data: (GoalPlanResult result) => _Body(result: result),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.result});

  final GoalPlanResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    if (!result.hasPlan) {
      return _EmptyPlan(reason: result.reason);
    }

    final GoalPlan plan = result.plan!;
    final String todayKey = ref.watch(goalTodayKeyProvider);
    final ThemeData theme = Theme.of(context);
    final PlanDay? today = plan.dayFor(todayKey);
    final int dayNumber = plan.dayNumberFor(todayKey);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        // ---------------------------------------------------------- today card
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                today != null
                    ? l10n.planDayOf(dayNumber, plan.dayCount)
                    : l10n.planDayOf(plan.dayCount, plan.dayCount),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              if (today != null) ...<Widget>[
                Text(kindLabel(l10n, today.kind), style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.planRestDay,
                  style: theme.textTheme.bodySmall,
                ),
              ] else
                Text(l10n.planHorizonNote(AppConfig.planHorizonDays),
                    style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(value: plan.progressAt(todayKey)),
            ],
          ),
        ),
        if (today != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.planToday,
            onPressed: () => context.go(
              '$routeGoal/${GoalPlanScreen.routeName}/${GoalSessionScreen.routeName}',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // A test day leads with the paper; a normal day keeps it one tap away
          // rather than hiding it until day 30.
          if (today.kind == PlanDayKind.mock ||
              today.kind == PlanDayKind.milestone) ...<Widget>[
            AppButton(
              label: l10n.mockTitle,
              onPressed: () => context.go(
                '$routeGoal/${GoalPlanScreen.routeName}/${MockScreen.routeName}',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          // Placement sits beside the day's work because the level decides which
          // difficulty band the session draws from.
          AppButton(
            label: l10n.placementTitle,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.go(
              '$routeGoal/${GoalPlanScreen.routeName}/${PlacementScreen.routeName}',
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // ------------------------------------------------- indicative banner
        if (plan.indicativeSyllabus) ...<Widget>[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.goalIndicativeTitle, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.goalSyllabusNotVerified,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // ------------------------------------------------------------ roadmap
        SectionHeader(title: l10n.planHorizonNote(AppConfig.planHorizonDays)),
        const SizedBox(height: AppSpacing.sm),
        for (final PlanDay day in plan.days) ...<Widget>[
          _DayRow(
            day: day,
            isToday: day.dateKey == todayKey,
            isPast: day.index < dayNumber,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],

        const SizedBox(height: AppSpacing.lg),
        if (plan.daysToTargetAfterHorizon() > 0)
          Text(
            l10n.planHorizonNote(AppConfig.planHorizonDays),
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.steel),
          ),
      ],
    );
  }

}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.isToday,
    required this.isPast,
  });

  final PlanDay day;
  final bool isToday;
  final bool isPast;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool isTest = day.kind == PlanDayKind.weeklyTest ||
        day.kind == PlanDayKind.milestone ||
        day.kind == PlanDayKind.mock;

    return AppCard(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 44,
            child: Text(
              l10n.planDayOf(day.index, day.index),
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(
            isTest ? Icons.assignment_outlined : Icons.menu_book_outlined,
            size: 18,
            color: isTest ? AppColors.secondary : AppColors.steel,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              kindLabel(l10n, day.kind),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (isToday)
            Chip(
              label: Text(l10n.planToday, style: theme.textTheme.labelSmall),
              visualDensity: VisualDensity.compact,
            )
          else if (isPast)
            Text(l10n.planDone, style: theme.textTheme.labelSmall)
          else
            Text(
              l10n.planLocked,
              style: theme.textTheme.labelSmall?.copyWith(color: AppColors.steel),
            ),
        ],
      ),
    );
  }
}

class _EmptyPlan extends ConsumerWidget {
  const _EmptyPlan({required this.reason});

  final String? reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    final String message;
    switch (reason) {
      case GoalPlanResult.reasonNeedTarget:
        message = l10n.planTargetDate;
      case 'target-before-start':
        message = l10n.planTargetBeforeStart;
      case 'too-short':
        message = l10n.planTooShort;
      case 'no-topics':
      case 'pack-empty':
      case GoalPlanResult.reasonPackMissing:
        message = l10n.planNoContent;
      default:
        message = l10n.goalNoneAvailable;
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(message, style: theme.textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: l10n.planTargetDate,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const GoalTargetScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One label per plan-day kind, shared by the today card and the roadmap rows.
String kindLabel(AppLocalizations l10n, PlanDayKind kind) {
  switch (kind) {
    case PlanDayKind.lesson:
      return l10n.planLessonDay;
    case PlanDayKind.revision:
      return l10n.planRevision;
    case PlanDayKind.weeklyTest:
      return l10n.planWeeklyTest;
    case PlanDayKind.milestone:
      return l10n.planMilestone;
    case PlanDayKind.mock:
      return l10n.planMock;
  }
}
