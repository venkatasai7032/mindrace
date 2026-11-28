import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/app_providers.dart';
import '../../lap/data/daily_task_catalog.dart';
import '../../lap/domain/lap_engine.dart';
import '../../lap/presentation/lap_providers.dart';
import '../data/quiz_bank.dart';
import '../domain/quiz_question.dart';

/// The bundled question bank (CDN JSON in Phase 8).
final FutureProvider<QuizBank> quizBankProvider = FutureProvider<QuizBank>(
  (ref) => QuizBank.load(remote: ref.watch(contentSourceProvider)),
);

/// Today's 15 questions for the active racer — deterministic per child + lap
/// day, so a resume shows the same ladder and the ledger ids are reproducible.
final Provider<List<Question>> todayLadderProvider = Provider<List<Question>>((ref) {
  final QuizBank? bank = ref.watch(quizBankProvider).value;
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;

  if (bank == null || target == null || dateKey == null) {
    return const <Question>[];
  }
  return bank.ladder(
    childId: target.childId,
    dateKey: dateKey,
    classLevel: target.classLevel,
  );
});

typedef SubmitQuizAnswer = Future<LedgerWrite> Function({
  required String questionId,
  required int xp,
  required int score,
  required int correctCount,
});

typedef SettleQuiz = Future<LedgerWrite> Function({
  required int score,
  required int correctCount,
  required bool perfect,
});

/// Writes one correct answer to the ledger (10/20/40 XP + 2 coins).
final Provider<SubmitQuizAnswer> submitQuizAnswerProvider =
    Provider<SubmitQuizAnswer>((ref) {
  return ({
    required String questionId,
    required int xp,
    required int score,
    required int correctCount,
  }) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    final List<DailyTask> tasks = ref.read(todayTasksProvider);
    if (target == null || dateKey == null) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'quiz-not-ready');
    }

    return ref.read(lapRepositoryProvider).submitQuizAnswer(
          parentUid: target.parentUid,
          childId: target.childId,
          dateKey: dateKey,
          taskIds: tasks.map((DailyTask task) => task.id).toList(growable: false),
          classLevel: target.classLevel,
          medium: target.medium,
          questionId: questionId,
          xp: xp,
          score: score,
          correctCount: correctCount,
        );
  };
});

/// Closes the ladder: finish bonus (+ perfect bonus) and `quiz.settled`.
final Provider<SettleQuiz> settleQuizProvider = Provider<SettleQuiz>((ref) {
  return ({
    required int score,
    required int correctCount,
    required bool perfect,
  }) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    final List<DailyTask> tasks = ref.read(todayTasksProvider);
    if (target == null || dateKey == null) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'quiz-not-ready');
    }

    return ref.read(lapRepositoryProvider).settleQuiz(
          parentUid: target.parentUid,
          childId: target.childId,
          dateKey: dateKey,
          taskIds: tasks.map((DailyTask task) => task.id).toList(growable: false),
          classLevel: target.classLevel,
          medium: target.medium,
          score: score,
          correctCount: correctCount,
          perfect: perfect,
        );
  };
});
