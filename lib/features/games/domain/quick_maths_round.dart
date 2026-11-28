import '../../../core/utils/stable_random.dart';

/// One mental-maths question. Answers are always integers, division is always
/// exact, and subtraction never goes negative — a class 6 child should not meet
/// `-7 × 4` in a speed sprint.
class MathsQuestion {
  const MathsQuestion({
    required this.prompt,
    required this.answer,
    required this.operation,
    required this.options,
  });

  final String prompt;
  final int answer;

  /// `+` `-` `×` `÷`
  final String operation;

  /// Four answer choices, already shuffled, containing [answer] exactly once.
  /// Multiple choice keeps the sprint to taps (no keyboard on a cheap phone).
  final List<int> options;
}

/// Quick Maths (spec §7.4): a 60-second sprint, operations chosen by class.
///
/// | Class | Operations | Operand range |
/// |---|---|---|
/// | 6 | + − | 1–20 |
/// | 7 | + − × | 1–20 |
/// | 8–9 | + − × ÷ | 2–30 |
/// | 10+ | + − × ÷ | 2–60 |
class QuickMathsRound {
  const QuickMathsRound({
    required this.questions,
    required this.index,
    required this.correct,
    required this.wrong,
    required this.streak,
    required this.bestStreak,
  });

  final List<MathsQuestion> questions;
  final int index;
  final int correct;
  final int wrong;

  /// Current correct-in-a-row streak (shown as a small flame).
  final int streak;
  final int bestStreak;

  factory QuickMathsRound.build({
    required int seed,
    required int classLevel,
    int count = 10,
  }) {
    final StableRandom random = StableRandom(seed);
    final List<String> operations = _operationsFor(classLevel);
    final int maxOperand = classLevel >= 10 ? 60 : (classLevel >= 8 ? 30 : 20);

    final List<MathsQuestion> built = <MathsQuestion>[];
    for (int i = 0; i < count; i++) {
      built.add(_question(random, operations, maxOperand));
    }

    return QuickMathsRound(
      questions: List<MathsQuestion>.unmodifiable(built),
      index: 0,
      correct: 0,
      wrong: 0,
      streak: 0,
      bestStreak: 0,
    );
  }

  bool get isComplete => index >= questions.length;

  MathsQuestion? get current => isComplete ? null : questions[index];

  /// Score for the result card: 10 points per correct answer, 0 for a miss.
  int get score => correct * 10;

  /// Submit an answer for the current question.
  QuickMathsRound answer(int value) {
    final MathsQuestion? question = current;
    if (question == null) return this;
    final bool right = value == question.answer;
    final int streakNext = right ? streak + 1 : 0;
    return QuickMathsRound(
      questions: questions,
      index: index + 1,
      correct: right ? correct + 1 : correct,
      wrong: right ? wrong : wrong + 1,
      streak: streakNext,
      bestStreak: streakNext > bestStreak ? streakNext : bestStreak,
    );
  }

  /// Timed out or "don't know" — counted as wrong, moves on.
  QuickMathsRound skip() => answer(-1);

  static List<String> _operationsFor(int classLevel) {
    if (classLevel <= 6) return const <String>['+', '-'];
    if (classLevel == 7) return const <String>['+', '-', '×'];
    return const <String>['+', '-', '×', '÷'];
  }

  static MathsQuestion _question(
    StableRandom random,
    List<String> operations,
    int maxOperand,
  ) {
    final String operation = operations[random.nextInt(operations.length)];
    int a = 1 + random.nextInt(maxOperand);
    int b = 1 + random.nextInt(maxOperand);

    String prompt;
    int answer;
    switch (operation) {
      case '×':
        // Keep products inside a mental-maths range.
        a = 2 + random.nextInt(11);
        b = 2 + random.nextInt(9);
        prompt = '$a × $b';
        answer = a * b;
      case '÷':
        b = 2 + random.nextInt(9);
        final int product = b * (2 + random.nextInt(11));
        prompt = '$product ÷ $b';
        answer = product ~/ b;
      case '-':
        if (b > a) {
          final int swap = a;
          a = b;
          b = swap;
        }
        prompt = '$a − $b';
        answer = a - b;
      default:
        prompt = '$a + $b';
        answer = a + b;
    }

    return MathsQuestion(
      prompt: prompt,
      answer: answer,
      operation: operation,
      options: _options(random, answer),
    );
  }

  /// The correct answer plus three plausible near misses, shuffled.
  static List<int> _options(StableRandom random, int answer) {
    final Set<int> values = <int>{answer};
    final List<int> deltas = <int>[1, 2, 3, 10, -1, -2, -3, -10];
    for (final int delta in deltas) {
      if (values.length >= 4) break;
      final int candidate = answer + delta;
      if (candidate >= 0) values.add(candidate);
    }
    int filler = answer + 4;
    while (values.length < 4) {
      values.add(filler);
      filler += 3;
    }
    final List<int> options = values.toList();
    random.shuffle(options);
    return List<int>.unmodifiable(options);
  }
}
