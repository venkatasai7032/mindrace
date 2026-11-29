/// Mock and weekly-test scoring (docs/V2-JOURNEYS.md §4.3).
///
/// Pure and clock-free. The clock is the caller's problem and, honestly, is local
/// and therefore spoofable: that is exactly why a mock result never pays more
/// than the existing daily `quiz_finish` line and never appears in any ranking.
library;

/// How one question was answered.
enum MockAnswer {
  /// Not answered. Deliberately distinct from [MockAnswer.wrong]: a blank costs
  /// the mark but no negative marking, and a report that merges the two hides
  /// the difference between "ran out of time" and "thought and chose badly".
  blank,
  correct,
  wrong,
}

/// One test's scoring configuration, straight from the content file so a pack
/// can raise negative marking without a code change (default 0).
class MockRules {
  const MockRules({
    required this.questionCount,
    required this.marksPerQuestion,
    required this.negativeMarkPerWrong,
    required this.secondsPerQuestion,
    this.passingPercent = 40,
  });

  final int questionCount;
  final int marksPerQuestion;

  /// Absolute value of the penalty per wrong answer; 0 means no negative marking.
  final double negativeMarkPerWrong;

  final int secondsPerQuestion;

  /// Only used for a "you are at/above the practice line" note — never a claim
  /// about the real exam's cut-off, which is not ours to predict.
  final int passingPercent;

  int get totalMarks => questionCount * marksPerQuestion;

  int get totalSeconds => questionCount * secondsPerQuestion;

  factory MockRules.fromMap(Map<String, dynamic> map) {
    final int count = _int(map['questionCount'], 0);
    final int marks = _int(map['marksPerQuestion'], 1);
    final Object? negative = map['negativeMarkPer'];
    final double penalty = negative is num ? negative.toDouble().abs() : 0;
    final int seconds = _int(map['secondsPerQuestion'], 45);
    return MockRules(
      questionCount: count < 0 ? 0 : count,
      marksPerQuestion: marks <= 0 ? 1 : marks,
      negativeMarkPerWrong: penalty,
      secondsPerQuestion: seconds <= 0 ? 45 : seconds,
      passingPercent: _int(map['passingPercent'], 40),
    );
  }
}

/// The result of one attempt. Everything here is derived from [answers] and
/// [rules]; nothing is stored as a score, so a formula change cannot leave a
/// stale number behind.
class MockResult {
  const MockResult({
    required this.rules,
    required this.correct,
    required this.wrong,
    required this.blank,
    required this.rawMarks,
    required this.penalty,
    required this.finalMarks,
    required this.percent,
    required this.isNegative,
  });

  final MockRules rules;
  final int correct;
  final int wrong;
  final int blank;

  /// Before negative marking.
  final int rawMarks;

  /// Positive number: how much was deducted.
  final double penalty;

  /// Can be negative when negative marking outweighs the correct answers. Shown
  /// as-is rather than clamped to 0, because a clamped 0 hides that the learner
  /// lost marks by guessing.
  final double finalMarks;

  /// Percentage of total marks, clamped to 0..100 for display.
  final int percent;

  /// True when [finalMarks] is below zero.
  final bool isNegative;

  int get answered => correct + wrong;

  bool get isAbovePracticeLine => percent >= rules.passingPercent;

  static MockResult score(MockRules rules, List<MockAnswer> answers) {
    int correct = 0;
    int wrong = 0;
    int blank = 0;

    for (final MockAnswer answer in answers) {
      switch (answer) {
        case MockAnswer.correct:
          correct += 1;
        case MockAnswer.wrong:
          wrong += 1;
        case MockAnswer.blank:
          blank += 1;
      }
    }

    final int raw = correct * rules.marksPerQuestion;
    final double penalty = wrong * rules.negativeMarkPerWrong;
    final double finalMarks = raw - penalty;
    final int total = rules.totalMarks;
    final int percent = total <= 0
        ? 0
        : ((finalMarks / total) * 100).round().clamp(0, 100);

    return MockResult(
      rules: rules,
      correct: correct,
      wrong: wrong,
      blank: blank,
      rawMarks: raw,
      penalty: penalty,
      finalMarks: finalMarks,
      percent: percent,
      isNegative: finalMarks < 0,
    );
  }
}

/// Per-topic breakdown, so the mock feeds the weak-topic loop instead of just
/// producing a number. A mock whose result does not change next week's plan is
/// decoration.
class TopicBreakdown {
  const TopicBreakdown({
    required this.topicId,
    required this.asked,
    required this.correct,
  });

  final String topicId;
  final int asked;
  final int correct;

  int get percent => asked <= 0 ? 0 : ((correct / asked) * 100).round();

  /// "Worst three" as the plan regenerator consumes it: lowest accuracy first,
  /// and only topics that were actually asked.
  static List<TopicBreakdown> worst(
    Map<String, TopicBreakdown> byTopic, {
    int limit = 3,
  }) {
    final List<TopicBreakdown> asked = byTopic.values
        .where((TopicBreakdown t) => t.asked > 0)
        .toList()
      ..sort((TopicBreakdown a, TopicBreakdown b) {
        final int byPercent = a.percent.compareTo(b.percent);
        if (byPercent != 0) return byPercent;
        return b.asked.compareTo(a.asked);
      });
    return asked.take(limit).toList(growable: false);
  }
}

/// A countdown that never goes below zero and does not itself read a clock.
class MockTimer {
  const MockTimer({required this.rules, required this.elapsedSeconds});

  final MockRules rules;
  final int elapsedSeconds;

  int get remainingSeconds {
    final int remaining = rules.totalSeconds - elapsedSeconds;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isExpired => remainingSeconds <= 0;

  /// `mm:ss`.
  String get label {
    final int total = remainingSeconds;
    final int minutes = total ~/ 60;
    final int seconds = total % 60;
    return '${minutes < 10 ? '0' : ''}$minutes:${seconds < 10 ? '0' : ''}$seconds';
  }
}

int _int(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}
