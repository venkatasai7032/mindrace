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
import '../../goal/domain/goal_content.dart';
import '../../goal/presentation/goal_plan_providers.dart';
import '../../goal/presentation/goal_providers.dart';
import '../domain/mock_paper.dart';
import '../domain/mock_scoring.dart';

/// The mock shell (docs/V2-JOURNEYS.md §4.3).
///
/// The timer is a LOCAL clock, so a modified client can pause it. That is stated
/// on the start screen in both languages, and it is why a mock result pays only
/// the ordinary daily `quiz_finish` XP — never a bonus, never a ranking.
class MockScreen extends ConsumerStatefulWidget {
  const MockScreen({super.key});

  static const String routeName = 'mock';

  @override
  ConsumerState<MockScreen> createState() => _MockScreenState();
}

class _MockScreenState extends ConsumerState<MockScreen> {
  Timer? _ticker;
  int _elapsed = 0;
  bool _running = false;
  int _index = 0;
  final Map<String, MockAnswer> _answers = <String, MockAnswer>{};
  MockResult? _result;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start(MockRules rules) {
    setState(() {
      _running = true;
      _elapsed = 0;
      _index = 0;
      _answers.clear();
      _result = null;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _elapsed += 1);
      if (_elapsed >= rules.totalSeconds) {
        timer.cancel();
        _finish();
      }
    });
  }

  void _finish() {
    _ticker?.cancel();
    final AsyncValue<MockPaper> paper = ref.read(mockPaperProvider);
    final MockPaper? data = paper.value;
    if (data == null) return;

    final List<MockAnswer> ordered = <MockAnswer>[
      for (final GoalQuestion question in data.questions)
        _answers[question.id] ?? MockAnswer.blank,
    ];
    setState(() {
      _running = false;
      _result = MockResult.score(data.rules, ordered);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<MockPaper> asyncPaper = ref.watch(mockPaperProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.mockTitle)),
      body: SafeArea(
        child: asyncPaper.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ErrorBanner(message: l10n.goalLoadFailed),
          ),
          data: (MockPaper paper) {
            if (paper.questions.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Text(l10n.planNoContent),
              );
            }
            if (_result != null) {
              return _Result(
                result: _result!,
                paper: paper,
                answers: _answers,
              );
            }
            if (!_running) return _Intro(paper: paper, onStart: () => _start(paper.rules));
            return _Runner(
              paper: paper,
              timer: MockTimer(rules: paper.rules, elapsedSeconds: _elapsed),
              index: _index,
              answers: _answers,
              onAnswer: (String id, MockAnswer answer) {
                setState(() => _answers[id] = answer);
              },
              onNext: () {
                if (_index + 1 >= paper.questions.length) {
                  _finish();
                } else {
                  setState(() => _index += 1);
                }
              },
              onFinish: _finish,
            );
          },
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.paper, required this.onStart});

  final MockPaper paper;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(paper.titleEn.isEmpty ? l10n.mockTitle : paper.titleEn,
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.mockShape(paper.questions.length, paper.rules.totalSeconds ~/ 60),
                style: theme.textTheme.bodyMedium,
              ),
              if (paper.isHalfMock) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.mockHalf, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // The honest bit: the clock is on the device.
        AppCard(
          child: Text(l10n.mockLocalClock, style: theme.textTheme.bodySmall),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: l10n.mockStart, onPressed: onStart),
      ],
    );
  }
}

class _Runner extends StatelessWidget {
  const _Runner({
    required this.paper,
    required this.timer,
    required this.index,
    required this.answers,
    required this.onAnswer,
    required this.onNext,
    required this.onFinish,
  });

  final MockPaper paper;
  final MockTimer timer;
  final int index;
  final Map<String, MockAnswer> answers;
  final void Function(String id, MockAnswer answer) onAnswer;
  final VoidCallback onNext;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final GoalQuestion question = paper.questions[index];
    final String code = Localizations.localeOf(context).languageCode;
    final List<String> options = question.options(code);
    final MockAnswer? chosen = answers[question.id];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.mockOf(index + 1, paper.questions.length),
                style: theme.textTheme.bodySmall,
              ),
            ),
            // Turns red-ish at a minute left, and never shows a negative time.
            Text(
              timer.label,
              style: theme.textTheme.titleMedium?.copyWith(
                color: timer.remainingSeconds <= 60
                    ? theme.colorScheme.error
                    : AppColors.steel,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LinearProgressIndicator(
          value: paper.questions.length == 0
              ? 0
              : (index + 1) / paper.questions.length,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(question.text(code), style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.lg),
        for (int i = 0; i < options.length; i++) ...<Widget>[
          AppCard(
            onTap: () => onAnswer(
              question.id,
              i == question.correctIndex ? MockAnswer.correct : MockAnswer.wrong,
            ),
            borderColor: chosen == null
                ? null
                : (i == question.correctIndex && chosen == MockAnswer.correct
                    ? AppColors.primary
                    : null),
            child: Text(options[i], style: theme.textTheme.bodyLarge),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.md),
        // No feedback during a mock: that is the point of a mock. The
        // explanation is shown in the review after the paper, not now.
        AppButton(
          label: index + 1 >= paper.questions.length ? l10n.mockSubmit : l10n.mockNext,
          onPressed: onNext,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.mockSubmit,
          variant: AppButtonVariant.text,
          onPressed: onFinish,
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.result, required this.paper, required this.answers});

  final MockResult result;
  final MockPaper paper;
  final Map<String, MockAnswer> answers;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    // Per-topic breakdown drives the weak-topic loop, which is the real product.
    final Map<String, TopicBreakdown> byTopic = <String, TopicBreakdown>{};
    for (final GoalQuestion question in paper.questions) {
      final TopicBreakdown prior = byTopic[question.topic] ??
          TopicBreakdown(topicId: question.topic, asked: 0, correct: 0);
      final bool right = answers[question.id] == MockAnswer.correct;
      byTopic[question.topic] = TopicBreakdown(
        topicId: question.topic,
        asked: prior.asked + 1,
        correct: prior.correct + (right ? 1 : 0),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.mockResultTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.mockMarks(result.finalMarks, result.rules.totalMarks),
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.mockBreakdown(result.correct, result.wrong, result.blank),
                  style: theme.textTheme.bodyMedium),
              if (result.isNegative) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.mockNegativeNote, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.sm),
              // Same discipline as readiness: a score is practice feedback.
              Text(l10n.readinessDisclaimer, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(title: l10n.readinessWeakTopics),
        const SizedBox(height: AppSpacing.sm),
        for (final TopicBreakdown topic in TopicBreakdown.worst(byTopic))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(topic.topicId, style: theme.textTheme.bodyMedium),
                  ),
                  Text(l10n.readinessTopicAccuracy(topic.percent, topic.asked),
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}


/// The single mock the shell plays. Empty unless the flavor has mocks enabled,
/// so a school build never even reads the file.
final FutureProvider<MockPaper> mockPaperProvider =
    FutureProvider<MockPaper>((ref) async {
  const MockPaper empty = MockPaper(
    id: '',
    titleEn: '',
    titleTe: '',
    rules: MockRules(
      questionCount: 0,
      marksPerQuestion: 1,
      negativeMarkPerWrong: 0,
      secondsPerQuestion: 45,
    ),
    questions: <GoalQuestion>[],
    isHalfMock: false,
    isDraft: true,
  );
  final GoalSelection selection = ref.watch(goalSelectionProvider);
  if (!selection.hasGoal || !AppConfig.goalPacksEnabled || !AppConfig.mockTestsEnabled) {
    return empty;
  }
  final GoalContent content =
      await ref.watch(goalContentProvider(selection.goalId!).future);
  // content.mocks is already draft-gated by the repository.
  return content.mocks.isEmpty ? empty : content.mocks.first;
});
