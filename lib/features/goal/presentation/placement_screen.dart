import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/async_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/goal_content.dart';
import '../domain/placement.dart';
import 'goal_plan_providers.dart';
import 'goal_providers.dart';

/// Placement (docs/V2-JOURNEYS.md §4.1).
///
/// One question at a time, no timer, no XP, no score shown during the test. It
/// stops at six questions when the learner is already struggling, because the
/// point is to find a *start*, not to grade a child. The result screen is the
/// only place the level appears, and it always says what happens next.
class PlacementScreen extends ConsumerStatefulWidget {
  const PlacementScreen({super.key});

  static const String routeName = 'placement';

  @override
  ConsumerState<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends ConsumerState<PlacementScreen> {
  int _index = 0;
  final List<bool> _answers = <bool>[];

  PlacementLevel? _level;
  bool _finished = false;

  void _answer(GoalQuestion question, int choice) {
    final bool correct = choice == question.correctIndex;
    _answers.add(correct);

    if (PlacementScorer.shouldStopEarly(_answers)) {
      _finish();
      return;
    }
    if (_answers.length >= AppConfig.placementQuestions) {
      _finish();
      return;
    }
    setState(() => _index += 1);
  }

  void _finish() {
    final PlacementResult result = PlacementScorer.score(_answers);
    setState(() {
      _level = result.level;
      _finished = true;
    });
    // Recorded only when the learner finishes or the early exit fires. An
    // abandoned run is not recorded here: the "take it again tomorrow" promise
    // must stay true, so backing out costs nothing.
    ref.read(goalSelectionProvider.notifier).recordPlacement(result.level);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<PlacementPaper> paper =
        ref.watch(placementPaperProvider).whenData((PlacementPaper p) => p);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.placementTitle)),
      body: SafeArea(
        child: AsyncStateView<PlacementPaper>(
          value: paper,
          onRetry: () => ref.invalidate(placementPaperProvider),
          // A placement with no questions is CONTENT-EMPTY, not an error: drafts
          // are hidden by design, so this is the normal state of a fresh pack.
          isEmpty: (PlacementPaper data) => data.questions.isEmpty,
          empty: (BuildContext context) => Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Text(l10n.planNoContent),
          ),
          builder: (BuildContext context, PlacementPaper data) {
            if (_finished) return _Result(level: _level!, answers: _answers);
            if (data.questions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Text(l10n.planNoContent),
              );
            }
            if (_index >= data.questions.length) {
              // Defensive: a short paper that the scorer has already passed.
              return _Result(
                level: PlacementScorer.score(_answers).level,
                answers: _answers,
              );
            }

            final GoalQuestion question = data.questions[_index];
            return _Question(
              question: question,
              number: _index + 1,
              total: AppConfig.placementQuestions,
              answered: _answers.length,
              onAnswer: (int choice) => _answer(question, choice),
            );
          },
        ),
      ),
    );
  }
}


class _Question extends ConsumerStatefulWidget {
  const _Question({
    required this.question,
    required this.number,
    required this.total,
    required this.answered,
    required this.onAnswer,
  });

  final GoalQuestion question;
  final int number;
  final int total;
  final int answered;
  final ValueChanged<int> onAnswer;

  @override
  ConsumerState<_Question> createState() => _QuestionState();
}

class _QuestionState extends ConsumerState<_Question> {
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    // `text`/`options` take a language CODE ('te' | 'en'), not a bool.
    final String code = Localizations.localeOf(context).languageCode;
    final List<String> options = widget.question.options(code);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        LinearProgressIndicator(
          value: widget.total == 0 ? 0 : widget.number / widget.total,
        ),
        const SizedBox(height: AppSpacing.md),
        SectionHeader(title: l10n.placementTitle),
        const SizedBox(height: AppSpacing.sm),
        Text(
          widget.question.text(code),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        for (int i = 0; i < options.length; i++) ...<Widget>[
          AppCard(
            onTap: _chosen != null ? null : () => setState(() => _chosen = i),
            borderColor: _chosen == i ? AppColors.primary : null,
            child: Row(
              children: <Widget>[
                Text(
                  String.fromCharCode(65 + i),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(options[i], style: theme.textTheme.bodyLarge),
                ),
                if (_chosen == i)
                  const Icon(Icons.check_circle, color: AppColors.primary),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: l10n.placementStart,
          onPressed: _chosen == null ? null : () => widget.onAnswer(_chosen!),
        ),
        const SizedBox(height: AppSpacing.sm),
        // No timer, no "you are losing", no streak: this is a placement, and a
        // child who feels judged answers worse.
        Text(l10n.placementIntro, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.level, required this.answers});

  final PlacementLevel level;
  final List<bool> answers;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final PlacementResult result = PlacementScorer.score(answers);

    final String message;
    switch (level) {
      case PlacementLevel.beginner:
        message = l10n.placementResultBeginner;
      case PlacementLevel.intermediate:
        message = l10n.placementResultIntermediate;
      case PlacementLevel.advanced:
        message = l10n.placementResultAdvanced;
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.placementTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(message, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.placementScore(result.correct, result.asked),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.steel,
                  ),
                ),
                if (result.isProvisional) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.placementAbandoned,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: l10n.planTargetDate,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}

/// The paper for the selected goal. Empty in the school flavor, so the screen
/// degrades instead of crashing.
final FutureProvider<PlacementPaper> placementPaperProvider =
    FutureProvider<PlacementPaper>((ref) async {
  final GoalSelection selection = ref.watch(goalSelectionProvider);
  if (!selection.hasGoal) {
    return const PlacementPaper(questions: <GoalQuestion>[]);
  }
  final GoalContent content =
      await ref.watch(goalContentProvider(selection.goalId!).future);
  return content.placement;
});
