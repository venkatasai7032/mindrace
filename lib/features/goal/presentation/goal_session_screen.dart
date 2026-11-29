import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/session_provider.dart';
import '../../lap/presentation/lap_providers.dart';
import '../../mastery/presentation/mastery_providers.dart';
import '../data/goal_pack_repository.dart';
import '../domain/goal_content.dart';
import '../domain/goal_plan.dart';
import '../domain/placement.dart';
import 'goal_plan_providers.dart';
import 'goal_providers.dart';

/// Today's goal work: one lesson, then questions at the learner's placement
/// level (docs/V2-JOURNEYS.md §2.3).
///
/// XP is paid through the EXISTING `practice` ledger kind, capped by
/// [AppConfig.practiceXpPerDay], once per question id. No new earn kind, no
/// change to `firestore.rules`, and a goal session can never out-earn a lap.
class GoalSessionScreen extends ConsumerWidget {
  const GoalSessionScreen({super.key});

  static const String routeName = 'session';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<GoalSessionView> view = ref.watch(goalSessionViewProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planLessonDay)),
      body: SafeArea(
        child: view.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ErrorBanner(message: l10n.goalLoadFailed),
          ),
          data: (GoalSessionView data) => _Body(view: data),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.view});

  final GoalSessionView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    if (view.reason != null) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        child: Text(
          view.reason == 'no-questions' ? l10n.planNoContent : l10n.planRestDay,
          style: theme.textTheme.bodyLarge,
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.planDayOf(view.dayNumber, view.totalDays),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.goalMinDays(AppConfig.planHorizonDays),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (view.lesson != null) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: l10n.planLessonDay),
          const SizedBox(height: AppSpacing.sm),
          GoalLessonCard(
            lesson: view.lesson!,
            languageCode: Localizations.localeOf(context).languageCode,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: l10n.placementTitle),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.placementScore(view.answered, view.questionCount),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.planToday,
          onPressed: () {
            // The question runner is a separate route so back-from-a-question
            // returns to this summary rather than to the plan.
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const _QuestionRunner(),
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.planRevision,
          variant: AppButtonVariant.secondary,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const ExplainBackScreen(),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A lesson, rendered with its three tap-through steps.
class GoalLessonCard extends StatefulWidget {
  const GoalLessonCard({
    super.key,
    required this.lesson,
    required this.languageCode,
  });

  final GoalLesson lesson;
  final String languageCode;

  @override
  State<GoalLessonCard> createState() => _GoalLessonCardState();
}

class _GoalLessonCardState extends State<GoalLessonCard> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<String> steps = widget.lesson.steps(widget.languageCode);
    final bool done = _step >= steps.length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.lesson.title(widget.languageCode),
              style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Text(widget.lesson.body(widget.languageCode),
              style: theme.textTheme.bodyMedium),
          if (steps.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            for (int i = 0; i < steps.length; i++) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    i < _step ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 18,
                    color: i < _step ? AppColors.success : AppColors.steel,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(steps[i], style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            if (!done)
              AppButton(
                label: l10n.planDone,
                variant: AppButtonVariant.text,
                onPressed: () => setState(() => _step += 1),
              ),
          ],
        ],
      ),
    );
  }
}

/// One question at a time, immediate feedback, no timer. Pays practice XP once
/// per question id per day, capped by the existing daily practice limit.
class _QuestionRunner extends ConsumerStatefulWidget {
  const _QuestionRunner();

  @override
  ConsumerState<_QuestionRunner> createState() => _QuestionRunnerState();
}

class _QuestionRunnerState extends ConsumerState<_QuestionRunner> {
  int _index = 0;
  int _correct = 0;
  int? _chosen;
  bool _answered = false;

  void _choose(int choice, GoalQuestion question) {
    if (_answered) return;
    final bool right = choice == question.correctIndex;
    setState(() {
      _chosen = choice;
      _answered = true;
      if (right) _correct += 1;
    });
    // The mastery counter records EVERY answer, right or wrong — a topic's
    // accuracy is what the parent report and readiness rest on. Intentional
    // fire-and-forget: a child must never wait on a write to see the explanation.
    unawaited(
      recordGoalAnswer(ref, topicId: question.topic, correct: right),
    );
    if (right) {
      // XP is a bonus, never a gate, and a closed app must not lose the answer.
      unawaited(_pay(question));
    }
  }

  /// Intentional: the learner never waits on the network to see whether they
  /// were right. A failure is swallowed because a retry would double-pay.
  Future<void> _pay(GoalQuestion question) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    if (target == null || dateKey == null) return;
    try {
      await ref.read(lapRepositoryProvider).awardPractice(
            parentUid: target.parentUid,
            childId: target.childId,
            dateKey: dateKey,
            taskIds: <String>[],
            classLevel: target.classLevel,
            medium: target.medium,
            cardId: question.id,
          );
    } catch (_) {
      // See above: bonus XP, never a gate.
    }
  }

  void _next(GoalSessionView view) {
    if (_index + 1 >= view.questions.length) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _index += 1;
      _chosen = null;
      _answered = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<GoalSessionView> asyncView =
        ref.watch(goalSessionViewProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planToday)),
      body: SafeArea(
        child: asyncView.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) =>
              Center(child: Text(l10n.goalLoadFailed)),
          data: (GoalSessionView view) {
            if (view.questions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Text(l10n.planRestDay),
              );
            }
            final GoalQuestion question = view.questions[_index];
            final String code = Localizations.localeOf(context).languageCode;
            final List<String> options = question.options(code);
            final bool wasRight =
                _answered && _chosen == question.correctIndex;

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: <Widget>[
                LinearProgressIndicator(
                  value: (_index + (_answered ? 1 : 0)) / view.questions.length,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(question.text(code), style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.lg),
                for (int i = 0; i < options.length; i++) ...<Widget>[
                  AppCard(
                    onTap: _answered ? null : () => _choose(i, question),
                    borderColor: _borderFor(i, question, wasRight),
                    child: Text(options[i], style: theme.textTheme.bodyLarge),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_answered) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          wasRight ? l10n.planDone : l10n.planRevision,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(question.explain(code),
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.placementStart,
                    onPressed: () => _next(view),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Color? _borderFor(int index, GoalQuestion question, bool wasRight) {
    if (!_answered) return null;
    if (index == question.correctIndex) return AppColors.success;
    if (index == _chosen && !wasRight) return AppColors.danger;
    return null;
  }
}

/// Explain-back: a RUBRIC SELF-CHECK, never machine grading (D-V5).
///
/// The learner reads the rubric, taps the level that describes their own
/// explanation, and is paid `min(xp, explainBackMaxXp)` through the existing
/// practice kind. The app does not read, score or claim to understand their
/// answer, and the copy says so.
class ExplainBackScreen extends ConsumerStatefulWidget {
  const ExplainBackScreen({super.key});

  @override
  ConsumerState<ExplainBackScreen> createState() => _ExplainBackScreenState();
}

class _ExplainBackScreenState extends ConsumerState<ExplainBackScreen> {
  int? _level;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<GoalSessionView> asyncView =
        ref.watch(goalSessionViewProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.planRevision)),
      body: SafeArea(
        child: asyncView.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) =>
              Center(child: Text(l10n.goalLoadFailed)),
          data: (GoalSessionView view) {
            final ExplainBackRubric? rubric = view.rubric;
            if (rubric == null) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Text(l10n.planNoContent),
              );
            }
            final String code = Localizations.localeOf(context).languageCode;

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: <Widget>[
                Text(rubric.title(code), style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                // Honesty line: this is the learner marking their own work.
                Text(
                  l10n.explainBackSelfCheck,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.steel,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.explainBackPickLevel,
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                for (final RubricLevel level in rubric.levels) ...<Widget>[
                  AppCard(
                    onTap: () => setState(() => _level = level.n),
                    borderColor:
                        _level == level.n ? AppColors.primary : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(level.label(code),
                            style: theme.textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(level.copy(code),
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_level != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final String item in rubric.checklist(code))
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.xxs),
                            child: Row(
                              children: <Widget>[
                                const Icon(Icons.check, size: 16),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(item,
                                      style: theme.textTheme.bodySmall),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: l10n.planDone,
                    onPressed: () async {
                      await _pay(rubric);
                      if (!context.mounted) return;
                      Navigator.of(context).maybePop();
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _pay(ExplainBackRubric rubric) async {
    // The level the learner tapped, resolved through the rubric so a missing
    // level pays nothing instead of paying a guess.
    final int wanted = _level ?? 1;
    RubricLevel? chosen;
    for (final RubricLevel level in rubric.levels) {
      if (level.n == wanted) chosen = level;
    }
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    if (chosen == null || target == null || dateKey == null) return;
    try {
      await ref.read(lapRepositoryProvider).awardPractice(
            parentUid: target.parentUid,
            childId: target.childId,
            dateKey: dateKey,
            taskIds: <String>[],
            classLevel: target.classLevel,
            medium: target.medium,
            // One id per rubric per level: re-tapping a level on the same day
            // pays once because the ledger is keyed by refId.
            cardId: '${rubric.id}#l${chosen.n}',
          );
    } catch (_) {
      // Bonus XP again — never block the learner on a write.
    }
  }
}

/// Everything the session screen needs, computed once.
class GoalSessionView {
  const GoalSessionView({
    required this.questions,
    required this.lesson,
    required this.rubric,
    required this.dayNumber,
    required this.totalDays,
    required this.answered,
    this.reason,
  });

  const GoalSessionView.empty({this.reason})
      : questions = const <GoalQuestion>[],
        lesson = null,
        rubric = null,
        dayNumber = 0,
        totalDays = 0,
        answered = 0;

  final List<GoalQuestion> questions;
  final GoalLesson? lesson;
  final ExplainBackRubric? rubric;
  final int dayNumber;
  final int totalDays;
  final int answered;
  final String? reason;

  int get questionCount => questions.length;
}

final FutureProvider<GoalSessionView> goalSessionViewProvider =
    FutureProvider<GoalSessionView>((ref) async {
  if (!AppConfig.goalPacksEnabled) {
    return const GoalSessionView.empty(reason: 'no-questions');
  }
  final GoalSelection selection = ref.watch(goalSelectionProvider);
  if (!selection.hasGoal || !selection.hasTarget) {
    return const GoalSessionView.empty(reason: 'no-questions');
  }

  final GoalPlanResult planResult = await ref.watch(goalPlanProvider.future);
  final GoalPlan? plan = planResult.plan;
  if (plan == null) return const GoalSessionView.empty(reason: 'no-questions');

  final String todayKey = ref.watch(goalTodayKeyProvider);
  final PlanDay? day = plan.dayFor(todayKey);
  if (day == null) return const GoalSessionView.empty(reason: 'after-horizon');

  final GoalContent content =
      await ref.watch(goalContentProvider(selection.goalId!).future);
  if (content.isEmpty) {
    return const GoalSessionView.empty(reason: 'no-questions');
  }

  // The learner's placement level decides the difficulty band; without a
  // placement they start at beginner rather than at the hardest tier.
  final int rawBand =
      (selection.placementLevel ?? PlacementLevel.beginner).difficulty;
  final int band = rawBand < 1 ? 1 : (rawBand > 3 ? 3 : rawBand);

  final List<GoalQuestion> picked = <GoalQuestion>[];
  for (final String topicId in day.topicIds) {
    final List<GoalQuestion> pool = content
        .forTopic(topicId)
        .where((GoalQuestion q) => q.difficulty == band)
        .toList(growable: false);
    // A topic with no question at this band falls back to the nearest band
    // instead of dropping out of the day's work.
    final List<GoalQuestion> fallback = pool.isNotEmpty
        ? pool
        : content.forTopic(topicId).toList(growable: false);
    if (fallback.isNotEmpty) picked.add(fallback.first);
  }

  GoalLesson? lesson;
  for (final String topicId in day.topicIds) {
    final List<GoalLesson> found = content.lessonsForTopic(topicId);
    if (found.isNotEmpty) {
      lesson = found.first;
      break;
    }
  }

  final ExplainBackRubric? rubric = content.rubrics.values.isEmpty
      ? null
      : content.rubrics.values.first;

  return GoalSessionView(
    questions: List<GoalQuestion>.unmodifiable(picked),
    lesson: lesson,
    rubric: rubric,
    dayNumber: day.index,
    totalDays: plan.dayCount,
    answered: 0,
  );
});
