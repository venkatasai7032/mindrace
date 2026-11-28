import 'ladder_rules.dart';
import 'quiz_question.dart';

enum LadderStatus {
  /// Questions are still coming.
  active,

  /// Ladder over: won (15/15), lost on a wrong answer, timed out, or walked
  /// away at a pit stop.
  finished,
}

/// One recorded answer, kept for the result screen and for the ledger meta.
class LadderAnswer {
  const LadderAnswer({
    required this.questionId,
    required this.chosenIndex,
    required this.correct,
    required this.xp,
  });

  final String questionId;
  final int chosenIndex;
  final bool correct;
  final int xp;
}

/// The whole quiz ladder as an immutable value.
///
/// Pure Dart on purpose: the tension rules (wrong answer ends the run, skip
/// moves on without paying, lifelines are consumed once) are the part most
/// likely to have a bug, so they are unit-tested in `test/quiz/` with no
/// Firebase, no timers and no widgets.
class LadderState {
  const LadderState({
    required this.questions,
    required this.index,
    required this.answers,
    required this.score,
    required this.correctCount,
    required this.fiftyFiftyLeft,
    required this.skipLeft,
    required this.hintLeft,
    required this.status,
    required this.hiddenOptions,
    required this.hintVisible,
    required this.won,
  });

  final List<Question> questions;
  final int index;
  final List<LadderAnswer> answers;

  /// In-ladder points = XP earned from correct answers (10/20/40).
  final int score;

  final int correctCount;
  final int fiftyFiftyLeft;
  final int skipLeft;
  final int hintLeft;
  final LadderStatus status;

  /// Option indexes removed by 50-50 for the current question.
  final Set<int> hiddenOptions;

  final bool hintVisible;

  /// True only if all 15 were answered correctly.
  final bool won;

  factory LadderState.start(List<Question> questions) => LadderState(
        questions: List<Question>.unmodifiable(questions),
        index: 0,
        answers: const <LadderAnswer>[],
        score: 0,
        correctCount: 0,
        fiftyFiftyLeft: LadderRules.freeFiftyFifty,
        skipLeft: LadderRules.freeSkip,
        hintLeft: LadderRules.freeHint,
        status: LadderStatus.active,
        hiddenOptions: const <int>{},
        hintVisible: false,
        won: false,
      );

  Question get current =>
      questions[index < questions.length ? index : questions.length - 1];

  int get segment => LadderRules.segmentForIndex(index);

  int get total => questions.length;

  bool get isLast => index >= questions.length - 1;

  bool get isActive => status == LadderStatus.active;

  // NOTE: there used to be a getter `bank` here (LadderRules.bankAfter). It had
  // no call sites and clashed with the `bank()` action below; the pit-stop
  // preview shows `score`, which is what the ledger actually pays. The rule
  // itself (50 at Q5, 150 at Q10) stays in LadderRules and is unit-tested.

  /// The last answer given, or `null` before the first one. Drives the
  /// explanation card that appears after each answer.
  LadderAnswer? get lastAnswer => answers.isEmpty ? null : answers.last;

  /// Record an answer. A wrong answer ends the ladder (that is the format: one
  /// mistake and the run is over), a correct answer advances.
  LadderState answer(int chosenIndex) {
    if (!isActive) return this;
    final Question question = current;
    final bool correct = chosenIndex == question.correctIndex;
    final int gained = correct ? LadderRules.xpForSegment(segment) : 0;

    final List<LadderAnswer> next = <LadderAnswer>[
      ...answers,
      LadderAnswer(
        questionId: question.id,
        chosenIndex: chosenIndex,
        correct: correct,
        xp: gained,
      ),
    ];

    if (!correct) {
      return _finished(answers: next, gained: 0, correct: false);
    }
    if (isLast) {
      return _finished(answers: next, gained: gained, correct: true);
    }
    return _copyWith(
      index: index + 1,
      answers: next,
      score: score + gained,
      correctCount: correctCount + 1,
      hiddenOptions: const <int>{},
      hintVisible: false,
    );
  }

  /// Timeout counts as a wrong answer — with kind copy on screen, no penalty
  /// beyond ending the run.
  LadderState timeout() {
    if (!isActive) return this;
    return _finished(
      answers: <LadderAnswer>[
        ...answers,
        LadderAnswer(
          questionId: current.id,
          chosenIndex: -1,
          correct: false,
          xp: 0,
        ),
      ],
      gained: 0,
      correct: false,
    );
  }

  /// Skip: consume the lifeline, move on, earn nothing.
  LadderState skip() {
    if (!isActive || skipLeft <= 0) return this;
    final List<LadderAnswer> next = <LadderAnswer>[
      ...answers,
      LadderAnswer(
        questionId: current.id,
        chosenIndex: -2,
        correct: false,
        xp: 0,
      ),
    ];
    if (isLast) {
      return _copyWith(
        answers: next,
        skipLeft: skipLeft - 1,
        status: LadderStatus.finished,
      );
    }
    return _copyWith(
      index: index + 1,
      answers: next,
      skipLeft: skipLeft - 1,
      hiddenOptions: const <int>{},
      hintVisible: false,
    );
  }

  /// 50-50: hides two wrong options for the current question. Deterministic
  /// (lowest-indexed wrong options) so a rerun of the same day behaves the same.
  LadderState useFiftyFifty() {
    if (!isActive || fiftyFiftyLeft <= 0 || hiddenOptions.isNotEmpty) return this;
    final List<int> wrong = <int>[0, 1, 2, 3]
        .where((int i) => i != current.correctIndex)
        .toList(growable: false);
    return _copyWith(
      fiftyFiftyLeft: fiftyFiftyLeft - 1,
      hiddenOptions: <int>{wrong[0], wrong[1]},
    );
  }

  LadderState revealHint() {
    if (!isActive || hintLeft <= 0 || hintVisible) return this;
    return _copyWith(hintLeft: hintLeft - 1, hintVisible: true);
  }

  /// Walking away at a pit stop: keep what was earned, no "won".
  LadderState bank() {
    if (!isActive) return this;
    return _copyWith(status: LadderStatus.finished);
  }

  LadderState _finished({
    required List<LadderAnswer> answers,
    required int gained,
    required bool correct,
  }) {
    final int correctNext = correctCount + (correct ? 1 : 0);
    final int scoreNext = score + gained;
    return _copyWith(
      answers: answers,
      score: scoreNext,
      correctCount: correctNext,
      status: LadderStatus.finished,
      hiddenOptions: const <int>{},
      hintVisible: false,
      won: correct && correctNext == questions.length,
    );
  }

  LadderState _copyWith({
    int? index,
    List<LadderAnswer>? answers,
    int? score,
    int? correctCount,
    int? fiftyFiftyLeft,
    int? skipLeft,
    int? hintLeft,
    LadderStatus? status,
    Set<int>? hiddenOptions,
    bool? hintVisible,
    bool? won,
  }) =>
      LadderState(
        questions: questions,
        index: index ?? this.index,
        answers: answers ?? this.answers,
        score: score ?? this.score,
        correctCount: correctCount ?? this.correctCount,
        fiftyFiftyLeft: fiftyFiftyLeft ?? this.fiftyFiftyLeft,
        skipLeft: skipLeft ?? this.skipLeft,
        hintLeft: hintLeft ?? this.hintLeft,
        status: status ?? this.status,
        hiddenOptions: hiddenOptions ?? this.hiddenOptions,
        hintVisible: hintVisible ?? this.hintVisible,
        won: won ?? this.won,
      );
}
