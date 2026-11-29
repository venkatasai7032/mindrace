import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../lap/domain/lap_day.dart';
import '../domain/goal_pack.dart';
import '../domain/goal_plan.dart';
import 'goal_plan_providers.dart';
import 'goal_providers.dart';

/// Step 2 of the goal flow: when is the exam?
///
/// The date picker is bounded to [minPlanDays] .. [maxPlanDays], and the copy
/// says the plan only covers the first
/// [AppConfig.planHorizonDays] days — a learner must not think a 6-month pack is
/// finished on day 30 (docs/V2-JOURNEYS.md §2.2).
class GoalTargetScreen extends ConsumerStatefulWidget {
  const GoalTargetScreen({super.key});

  @override
  ConsumerState<GoalTargetScreen> createState() => _GoalTargetScreenState();
}

class _GoalTargetScreenState extends ConsumerState<GoalTargetScreen> {
  String? _error;

  /// Six months of content is the most any pack will hold; a target beyond that
  /// would ask the plan to invent days.
  static const int maxPlanDays = 186;

  Future<void> _pickDate(GoalSelection selection) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String todayKey = ref.read(goalTodayKeyProvider);
    // Both bounds are lap-date keys converted straight to a DateTime; no local
    // `DateTime.now()` (AGENT-HANDOFF §4b).
    final DateTime first = LapDay.dateOfKey(
      LapDay.addDays(todayKey, AppConfig.minPlanDays),
    );
    final DateTime last = LapDay.dateOfKey(
      LapDay.addDays(todayKey, maxPlanDays),
    );

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: LapDay.dateOfKey(todayKey).add(
        const Duration(days: 90),
      ).isAfter(last)
          ? first
          : LapDay.dateOfKey(todayKey).add(const Duration(days: 90)),
      firstDate: first,
      lastDate: last,
      helpText: l10n.planTargetDate,
    );
    if (picked == null || !mounted) return;

    // showDatePicker hands back a local midnight; converting through the lap
    // helper keeps the key independent of the device timezone.
    final String key = LapDay.keyOfDate(picked);
    final GoalPack? pack = await ref.read(goalPackProvider(selection.goalId!).future);
    if (!mounted) return;

    // Validate BEFORE saving, so a bad date never reaches storage and the plan
    // screen never has to explain a state it cannot build.
    final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
      pack: pack,
      startDateKey: selection.startDateKey ?? todayKey,
      targetDateKey: key,
    );
    if (plan == null && reason != null) {
      setState(() => _error = reason);
      return;
    }

    await ref.read(goalSelectionProvider.notifier).chooseTarget(key);
    if (!mounted) return;
    setState(() => _error = null);
    Navigator.of(context).maybePop();
  }

  String _errorText(AppLocalizations l10n, String reason) {
    switch (reason) {
      case 'target-before-start':
        return l10n.planTargetBeforeStart;
      case 'too-short':
        return l10n.planTooShort;
      case 'no-topics':
      case 'pack-empty':
        return l10n.planNoContent;
      default:
        return l10n.planTooShort;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final GoalSelection selection = ref.watch(goalSelectionProvider);

    if (!selection.hasGoal) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.planTargetDate)),
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Text(l10n.goalNoneAvailable),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planTargetDate)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.planTargetDate, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.planHorizonNote(AppConfig.planHorizonDays),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.goalMinDays(AppConfig.minPlanDays),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (selection.hasTarget) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                '${l10n.planTargetDate}: ${selection.targetDateKey}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                _errorText(l10n, _error!),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.planTargetDate,
              onPressed: () => _pickDate(selection),
            ),
          ],
        ),
      ),
    );
  }
}
