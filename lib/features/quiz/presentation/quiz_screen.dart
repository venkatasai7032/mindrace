import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/session_provider.dart';
import '../../lap/domain/lap_engine.dart';
import '../../lap/domain/lap_state.dart';
import '../../lap/presentation/lap_providers.dart';
import '../data/quiz_bank.dart';
import '../domain/ladder_rules.dart';
import '../domain/ladder_state.dart';
import '../domain/quiz_question.dart';
import 'quiz_providers.dart';
import 'widgets/answer_tile.dart';

/// The Race tab: today's 15-question ladder (Koteswarudu-style format, our own
/// race-track theme).
///
/// Flow: intro → 15 questions (3 segments, one pit stop each) → result.
/// One wrong answer or a timeout ends the run; the points already earned stay.
///
/// Rewards are written as they happen (one small transaction per correct
/// answer, fired in the background) and the ladder is closed with a single
/// "settle" transaction. Every ledger id is deterministic, so a retried write
/// can never pay twice.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  LadderState? _ladder;
  Question? _asked;
  int? _chosen;
  bool _revealed = false;
  bool _timedOut = false;
  bool _settling = false;
  bool _syncWarning = false;
  LedgerWrite? _settleResult;

  Timer? _ticker;
  int _secondsLeft = 0;
  int _secondsTotal = 1;

  final List<Future<void>> _pending = <Future<void>>[];

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------------ timers

  void _restartTimer() {
    _ticker?.cancel();
    final int classLevel = ref.read(activeChildProvider)?.classLevel ?? 6;
    final int seconds = LadderRules.timerSeconds(classLevel);
    setState(() {
      _secondsTotal = seconds;
      _secondsLeft = seconds;
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _onTimeout();
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  void _onTimeout() {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive || _revealed) return;
    final Question asked = ladder.current;
    setState(() {
      _ladder = ladder.timeout();
      _asked = asked;
      _chosen = -1;
      _revealed = true;
      _timedOut = true;
    });
  }

  // ----------------------------------------------------------------- actions

  void _start(List<Question> questions) {
    setState(() {
      _ladder = LadderState.start(questions);
      _asked = null;
      _chosen = null;
      _revealed = false;
      _timedOut = false;
      _settleResult = null;
      _syncWarning = false;
    });
    _restartTimer();
  }

  void _answer(int index) {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive || _revealed) return;

    _ticker?.cancel();
    final Question asked = ladder.current;
    final int segment = ladder.segment;
    final LadderState next = ladder.answer(index);
    final bool correct = index == asked.correctIndex;

    setState(() {
      _ladder = next;
      _asked = asked;
      _chosen = index;
      _revealed = true;
      _timedOut = false;
    });

    if (correct) {
      _pending.add(
        _submitAnswer(
          questionId: asked.id,
          xp: LadderRules.xpForSegment(segment),
          score: next.score,
          correctCount: next.correctCount,
        ),
      );
    }
  }

  void _skip() {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive || _revealed) return;
    final LadderState next = ladder.skip();
    if (identical(next, ladder)) return;
    setState(() => _ladder = next);
    _restartTimer();
  }

  void _fiftyFifty() {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive) return;
    setState(() => _ladder = ladder.useFiftyFifty());
  }

  void _showHint() {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive) return;
    setState(() => _ladder = ladder.revealHint());
  }

  void _continue() {
    final LadderState? ladder = _ladder;
    if (ladder == null) return;
    if (ladder.isActive) {
      setState(() {
        _revealed = false;
        _asked = null;
        _chosen = null;
      });
      _restartTimer();
      return;
    }
    unawaited(_settle(ladder));
  }

  /// Walk away at a pit stop (after Q5 or Q10) with the points already banked.
  void _bank() {
    final LadderState? ladder = _ladder;
    if (ladder == null || !ladder.isActive) return;
    final LadderState banked = ladder.bank();
    setState(() {
      _ladder = banked;
      _revealed = false;
      _asked = null;
      _chosen = null;
    });
    unawaited(_settle(banked));
  }

  /// Points on the table if the child stops here: only at the two pit stops.
  int? _pitStopPoints(LadderState ladder) {
    if (!ladder.isActive) return null;
    if (ladder.index != LadderRules.pitStopAfterFirst &&
        ladder.index != LadderRules.pitStopAfterSecond) {
      return null;
    }
    return ladder.score;
  }

  Future<void> _submitAnswer({
    required String questionId,
    required int xp,
    required int score,
    required int correctCount,
  }) async {
    try {
      await ref.read(submitQuizAnswerProvider)(
        questionId: questionId,
        xp: xp,
        score: score,
        correctCount: correctCount,
      );
    } catch (_) {
      // Kept as a soft failure: the visible score is already earned on screen,
      // the finish bonus still settles, and the ledger ids stay idempotent.
      if (mounted) setState(() => _syncWarning = true);
    }
  }

  Future<void> _settle(LadderState ladder) async {
    if (_settling) return;

    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    _ticker?.cancel();
    setState(() => _settling = true);

    for (final Future<void> pending in _pending) {
      try {
        await pending;
      } catch (_) {
        _syncWarning = true;
      }
    }
    _pending.clear();

    try {
      final LedgerWrite write = await ref.read(settleQuizProvider)(
        score: ladder.score,
        correctCount: ladder.correctCount,
        perfect: ladder.won,
      );
      ref.read(analyticsProvider).log(
            AnalyticsRecord.of(
              AnalyticsEvent.quizLadderSettled,
              <String, Object>{
                'score': ladder.score,
                'correct': ladder.correctCount,
                'perfect': ladder.won,
                'paid': write.awards.isNotEmpty,
              },
            ),
          );
      if (!mounted) return;
      setState(() {
        _settleResult = write;
        _settling = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _settling = false);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(l10n.failureText(error))));
    }
  }

  void _finishAndReset() {
    setState(() {
      _ladder = null;
      _asked = null;
      _chosen = null;
      _revealed = false;
      _settleResult = null;
    });
  }

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ChildProfile? child = ref.watch(activeChildProvider);
    final LapState? lap = ref.watch(todayLapProvider).value;
    final List<Question> questions = ref.watch(todayLadderProvider);
    final AsyncValue<QuizBank> bank = ref.watch(quizBankProvider);

    if (child == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final String languageCode = Localizations.localeOf(context).languageCode;
    final LadderState? state = _ladder;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.quizTitle),
        actions: <Widget>[
          if (state != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Center(
                child: Text(
                  l10n.quizResultScore(state.score),
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            if (bank.hasError)
              _BankErrorCard(
                message: l10n.quizBankError,
                retryLabel: l10n.actionRetry,
                onRetry: () => ref.invalidate(quizBankProvider),
              )
            else if (questions.isEmpty)
              const AppCard(
                child: SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (state == null)
              (lap?.quizSettled ?? false)
                  ? _DoneTodayCard(lap: lap, l10n: l10n)
                  : _IntroCard(
                      l10n: l10n,
                      onStart: () => _start(questions),
                    )
            else if (_settling)
              AppCard(child: _SavingBody(l10n: l10n))
            else if (_settleResult != null)
              _ResultCard(
                l10n: l10n,
                ladder: state,
                write: _settleResult!,
                syncWarning: _syncWarning,
                onDone: _finishAndReset,
              )
            else if (_revealed)
              _FeedbackCard(
                l10n: l10n,
                ladder: state,
                asked: _asked,
                chosen: _chosen ?? -1,
                timedOut: _timedOut,
                languageCode: languageCode,
                bankPoints: _pitStopPoints(state),
                onBank: _bank,
                onContinue: _continue,
              )
            else
              _QuestionCard(
                l10n: l10n,
                ladder: state,
                languageCode: languageCode,
                secondsLeft: _secondsLeft,
                secondsTotal: _secondsTotal,
                onAnswer: _answer,
                onSkip: _skip,
                onFiftyFifty: _fiftyFifty,
                onHint: _showHint,
                syncWarning: _syncWarning,
              ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------- cards

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.l10n, required this.onStart});

  final AppLocalizations l10n;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('🏁', style: const TextStyle(fontSize: 40)),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.quizIntroTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.quizIntroBody, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.quizStart,
            icon: Icons.play_arrow,
            onPressed: onStart,
          ),
        ],
      ),
    );
  }
}

class _DoneTodayCard extends StatelessWidget {
  const _DoneTodayCard({required this.lap, required this.l10n});

  final LapState? lap;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('🎯', style: const TextStyle(fontSize: 36)),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.quizDoneTodayTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.quizDoneTodayBody(lap?.quizScore ?? 0),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.quizResultCorrect(
              lap?.quizCorrectCount ?? 0,
              AppConfig.quizLadderSize,
            ),
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.l10n,
    required this.ladder,
    required this.languageCode,
    required this.secondsLeft,
    required this.secondsTotal,
    required this.onAnswer,
    required this.onSkip,
    required this.onFiftyFifty,
    required this.onHint,
    required this.syncWarning,
  });

  final AppLocalizations l10n;
  final LadderState ladder;
  final String languageCode;
  final int secondsLeft;
  final int secondsTotal;
  final void Function(int index) onAnswer;
  final VoidCallback onSkip;
  final VoidCallback onFiftyFifty;
  final VoidCallback onHint;
  final bool syncWarning;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Question question = ladder.current;
    final List<String> options = question.options(languageCode);
    const List<String> letters = <String>['A', 'B', 'C', 'D'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.quizQuestionOf(ladder.index + 1, ladder.total),
                style: theme.textTheme.labelLarge,
              ),
            ),
            _TimerPill(
              l10n: l10n,
              secondsLeft: secondsLeft,
              secondsTotal: secondsTotal,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: LinearProgressIndicator(
            value: ladder.total == 0 ? 0 : (ladder.index + 1) / ladder.total,
            minHeight: 8,
            backgroundColor: theme.dividerColor,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.quizSegmentLabel(
                  ladder.segment,
                  LadderRules.xpForSegment(ladder.segment),
                ),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(question.text(languageCode), style: theme.textTheme.titleMedium),
              if (ladder.hintVisible) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(Icons.lightbulb_outline, size: 18, color: AppColors.gold),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        question.hint(languageCode),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (int i = 0; i < options.length; i++) ...<Widget>[
          AnswerTile(
            letter: letters[i],
            label: options[i],
            state: ladder.hiddenOptions.contains(i)
                ? AnswerState.hidden
                : AnswerState.idle,
            onTap: () => onAnswer(i),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: <Widget>[
            _LifelineButton(
              label: l10n.quizLifelineFifty,
              icon: Icons.filter_alt_outlined,
              left: ladder.fiftyFiftyLeft,
              onTap: onFiftyFifty,
            ),
            const SizedBox(width: AppSpacing.xs),
            _LifelineButton(
              label: l10n.quizLifelineSkip,
              icon: Icons.skip_next,
              left: ladder.skipLeft,
              onTap: onSkip,
            ),
            const SizedBox(width: AppSpacing.xs),
            _LifelineButton(
              label: l10n.quizLifelineHint,
              icon: Icons.lightbulb_outline,
              left: ladder.hintLeft,
              onTap: onHint,
            ),
          ],
        ),
        if (syncWarning) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.quizSyncWarning,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
          ),
        ],
      ],
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.l10n,
    required this.ladder,
    required this.asked,
    required this.chosen,
    required this.timedOut,
    required this.languageCode,
    required this.bankPoints,
    required this.onBank,
    required this.onContinue,
  });

  final AppLocalizations l10n;
  final LadderState ladder;
  final Question? asked;
  final int chosen;
  final bool timedOut;
  final String languageCode;

  /// Non-null only on a pit-stop question (after Q5 / Q10).
  final int? bankPoints;
  final VoidCallback onBank;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Question? question = asked;
    final bool correct = chosen >= 0 && question != null && chosen == question.correctIndex;

    final String title;
    if (timedOut) {
      title = l10n.quizTimeoutTitle;
    } else if (correct) {
      title = l10n.quizCorrectTitle;
    } else {
      title = l10n.quizWrongTitle;
    }

    if (question == null) {
      return AppCard(child: Text(title, style: theme.textTheme.titleMedium));
    }

    final List<String> options = question.options(languageCode);
    const List<String> letters = <String>['A', 'B', 'C', 'D'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppCard(
          backgroundColor: correct
              ? AppColors.success.withValues(alpha: 0.10)
              : AppColors.warning.withValues(alpha: 0.10),
          borderColor: correct ? AppColors.success : AppColors.warning,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(question.text(languageCode), style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (int i = 0; i < options.length; i++) ...<Widget>[
          AnswerTile(
            letter: letters[i],
            label: options[i],
            state: i == question.correctIndex
                ? AnswerState.correct
                : (i == chosen ? AnswerState.chosenWrong : AnswerState.idle),
            onTap: null,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.quizExplanationLabel, style: theme.textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(question.explanation(languageCode), style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(label: l10n.quizContinue, onPressed: onContinue),
        if (bankPoints != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.quizPitStopBank(bankPoints ?? 0),
            variant: AppButtonVariant.secondary,
            onPressed: onBank,
          ),
        ],
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.l10n,
    required this.ladder,
    required this.write,
    required this.syncWarning,
    required this.onDone,
  });

  final AppLocalizations l10n;
  final LadderState ladder;
  final LedgerWrite write;
  final bool syncWarning;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String title = ladder.won ? l10n.quizWonTitle : l10n.quizLostTitle;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ladder.won ? '🏆' : '🏁', style: const TextStyle(fontSize: 40)),
          const SizedBox(height: AppSpacing.sm),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.quizResultScore(ladder.score),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            l10n.quizResultCorrect(ladder.correctCount, ladder.total),
            style: theme.textTheme.bodyMedium,
          ),
          const Divider(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.quizResultXp(write.xp + ladder.score),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                l10n.quizResultCoins(write.coins),
                style: theme.textTheme.titleSmall?.copyWith(color: AppColors.gold),
              ),
            ],
          ),
          if (syncWarning) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.quizSyncWarning,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(label: l10n.quizDone, onPressed: onDone),
        ],
      ),
    );
  }
}

class _SavingBody extends StatelessWidget {
  const _SavingBody({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(l10n.quizSettling)),
      ],
    );
  }
}

class _BankErrorCard extends StatelessWidget {
  const _BankErrorCard({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(message),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: retryLabel,
            variant: AppButtonVariant.secondary,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _LifelineButton extends StatelessWidget {
  const _LifelineButton({
    required this.label,
    required this.icon,
    required this.left,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: left > 0 ? onTap : null,
        icon: Icon(icon, size: 18),
        label: Text('$label · $left', style: theme.textTheme.labelMedium),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        ),
      ),
    );
  }
}

class _TimerPill extends StatelessWidget {
  const _TimerPill({
    required this.l10n,
    required this.secondsLeft,
    required this.secondsTotal,
  });

  final AppLocalizations l10n;
  final int secondsLeft;
  final int secondsTotal;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool low = secondsLeft <= 5;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
      decoration: BoxDecoration(
        color: (low ? AppColors.danger : AppColors.steel).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.timer_outlined,
            size: 16,
            color: low ? AppColors.danger : AppColors.steel,
          ),
          const SizedBox(width: 4),
          Text(
            l10n.quizSecondsLeft(secondsLeft),
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 28,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: secondsTotal == 0 ? 0 : secondsLeft / secondsTotal,
                minHeight: 3,
                backgroundColor: theme.dividerColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
