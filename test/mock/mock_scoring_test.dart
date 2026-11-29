import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/mock/domain/mock_scoring.dart';

/// Every mark below is calculated by hand in the comment above the assertion.
/// The pack ships `negativeMarkPer: 0`, so the penalty path is the one that must
/// be tested hardest — it is dead code in pack 1 and would rot silently.
MockRules rules({
  int questionCount = 10,
  int marksPerQuestion = 1,
  double negative = 0,
  int secondsPerQuestion = 45,
  int passingPercent = 40,
}) =>
    MockRules(
      questionCount: questionCount,
      marksPerQuestion: marksPerQuestion,
      negativeMarkPerWrong: negative,
      secondsPerQuestion: secondsPerQuestion,
      passingPercent: passingPercent,
    );

List<MockAnswer> answers({int correct = 0, int wrong = 0, int blank = 0}) =>
    <MockAnswer>[
      for (int i = 0; i < correct; i++) MockAnswer.correct,
      for (int i = 0; i < wrong; i++) MockAnswer.wrong,
      for (int i = 0; i < blank; i++) MockAnswer.blank,
    ];

void main() {
  group('MockRules', () {
    test('totals come from the declared shape', () {
      final MockRules r = rules(questionCount: 60, secondsPerQuestion: 45);

      expect(r.totalMarks, 60);
      expect(r.totalSeconds, 2700); // 45 minutes
    });

    test('a junk config degrades to usable defaults instead of dividing by zero', () {
      final MockRules r = MockRules.fromMap(<String, dynamic>{
        'questionCount': 'sixty',
        'marksPerQuestion': 0,
        'secondsPerQuestion': -5,
      });

      expect(r.questionCount, 0);
      expect(r.marksPerQuestion, 1); // never 0: marks would always be 0
      expect(r.secondsPerQuestion, 45);
      expect(r.negativeMarkPerWrong, 0);
    });

    test('negative marking is read as a magnitude, so -0.25 and 0.25 agree', () {
      expect(
        MockRules.fromMap(<String, dynamic>{'negativeMarkPer': -0.25}).negativeMarkPerWrong,
        0.25,
      );
      expect(
        MockRules.fromMap(<String, dynamic>{'negativeMarkPer': 0.25}).negativeMarkPerWrong,
        0.25,
      );
    });

    test('the shipped mock file parses into the expected totals', () {
      // assets/content/goals/police_constable/mocks/mock_01.json
      final MockRules r = MockRules.fromMap(<String, dynamic>{
        'questionCount': 60,
        'marksPerQuestion': 1,
        'negativeMarkPer': 0,
        'secondsPerQuestion': 45,
      });

      expect(r.totalMarks, 60);
      expect(r.totalSeconds, 2700);
      expect(r.negativeMarkPerWrong, 0);
    });
  });

  group('MockResult.score without negative marking', () {
    test('6 correct of 10 is 60%', () {
      final MockResult result = MockResult.score(
        rules(),
        answers(correct: 6, wrong: 3, blank: 1),
      );

      expect(result.correct, 6);
      expect(result.wrong, 3);
      expect(result.blank, 1);
      expect(result.answered, 9);
      expect(result.rawMarks, 6);
      expect(result.penalty, 0);
      expect(result.finalMarks, 6);
      expect(result.percent, 60);
      expect(result.isAbovePracticeLine, isTrue);
    });

    test('an all-blank paper scores 0 and is not negative', () {
      final MockResult result = MockResult.score(rules(), answers(blank: 10));

      expect(result.percent, 0);
      expect(result.isNegative, isFalse);
      expect(result.answered, 0);
    });

    test('marks per question scales the raw score', () {
      // 8 correct × 2 marks = 16 of 20 = 80%
      final MockResult result = MockResult.score(
        rules(marksPerQuestion: 2),
        answers(correct: 8, blank: 2),
      );

      expect(result.rawMarks, 16);
      expect(result.percent, 80);
    });

    test('a perfect paper is exactly 100, never 101', () {
      final MockResult result = MockResult.score(rules(), answers(correct: 10));

      expect(result.percent, 100);
      expect(result.finalMarks, 10);
    });

    test('the practice line is inclusive', () {
      // 4 of 10 = 40%, the default line.
      expect(
        MockResult.score(rules(), answers(correct: 4, wrong: 6)).isAbovePracticeLine,
        isTrue,
      );
      expect(
        MockResult.score(rules(), answers(correct: 3, wrong: 7)).isAbovePracticeLine,
        isFalse,
      );
    });
  });

  group('MockResult.score WITH negative marking (not used by pack 1)', () {
    test('a wrong answer costs a quarter mark', () {
      // 8 correct = 8, 4 wrong × 0.25 = 1.0 penalty -> 7.0 of 12 = 58.33 -> 58%
      final MockResult result = MockResult.score(
        rules(questionCount: 12, negative: 0.25),
        answers(correct: 8, wrong: 4),
      );

      expect(result.rawMarks, 8);
      expect(result.penalty, 1.0);
      expect(result.finalMarks, 7.0);
      expect(result.percent, 58);
    });

    test('a blank never attracts the penalty, even with negative marking on', () {
      final MockResult blank = MockResult.score(
        rules(questionCount: 10, negative: 0.25),
        answers(correct: 5, blank: 5),
      );
      final MockResult wrong = MockResult.score(
        rules(questionCount: 10, negative: 0.25),
        answers(correct: 5, wrong: 5),
      );

      // Same correct count, but guessing costs: 5 vs 3.75.
      expect(blank.finalMarks, 5.0);
      expect(wrong.finalMarks, 3.75);
      expect(wrong.finalMarks, lessThan(blank.finalMarks));
    });

    test('guessing everything can go below zero, and it is reported as such', () {
      // 0 correct, 10 wrong × 0.5 = 5.0 penalty -> -5.0
      final MockResult result = MockResult.score(
        rules(negative: 0.5),
        answers(wrong: 10),
      );

      expect(result.finalMarks, -5.0);
      expect(result.isNegative, isTrue);
      // Displayed percent is clamped, but isNegative tells the UI to say so
      // instead of showing a cheerful 0%.
      expect(result.percent, 0);
    });

    test('percent stays inside 0..100 even when marks are negative', () {
      final MockResult result = MockResult.score(
        rules(negative: 2),
        answers(correct: 1, wrong: 9),
      );

      expect(result.finalMarks, lessThan(0));
      expect(result.percent, 0);
      expect(result.percent, greaterThanOrEqualTo(0));
    });

    test('a zero-question paper cannot divide by zero', () {
      final MockResult result = MockResult.score(
        MockRules.fromMap(<String, dynamic>{'questionCount': 0}),
        <MockAnswer>[],
      );

      expect(result.percent, 0);
      expect(result.correct, 0);
    });
  });

  group('TopicBreakdown', () {
    test('worst three = lowest accuracy first, asked topics only', () {
      final Map<String, TopicBreakdown> byTopic = <String, TopicBreakdown>{
        'a': const TopicBreakdown(topicId: 'a', asked: 10, correct: 8), // 80
        'b': const TopicBreakdown(topicId: 'b', asked: 10, correct: 2), // 20
        'c': const TopicBreakdown(topicId: 'c', asked: 4, correct: 1), // 25
        'd': const TopicBreakdown(topicId: 'd', asked: 0, correct: 0), // not asked
      };

      final List<TopicBreakdown> worst =
          TopicBreakdown.worst(byTopic, limit: 3);

      expect(worst.map((TopicBreakdown t) => t.topicId), <String>['b', 'c', 'a']);
      // A topic that was not asked cannot be judged.
      expect(worst.map((TopicBreakdown t) => t.topicId), isNot(contains('d')));
    });

    test('equal accuracy breaks the tie by more questions asked', () {
      final List<TopicBreakdown> worst = TopicBreakdown.worst(
        <String, TopicBreakdown>{
          'small': const TopicBreakdown(topicId: 'small', asked: 2, correct: 1),
          'big': const TopicBreakdown(topicId: 'big', asked: 20, correct: 10),
        },
        limit: 2,
      );

      expect(worst.first.topicId, 'big');
    });
  });

  group('MockTimer', () {
    test('counts down and stops at zero', () {
      final MockRules r = rules(questionCount: 60, secondsPerQuestion: 1);

      expect(MockTimer(rules: r, elapsedSeconds: 0).remainingSeconds, 60);
      expect(MockTimer(rules: r, elapsedSeconds: 30).remainingSeconds, 30);
      expect(MockTimer(rules: r, elapsedSeconds: 60).isExpired, isTrue);
      // A timer that overshoots must not report a negative remaining time.
      expect(MockTimer(rules: r, elapsedSeconds: 99).remainingSeconds, 0);
    });

    test('formats as mm:ss with leading zeros', () {
      final MockRules r = rules(questionCount: 60, secondsPerQuestion: 45);

      expect(MockTimer(rules: r, elapsedSeconds: 0).label, '45:00');
      expect(MockTimer(rules: r, elapsedSeconds: 36).label, '44:24');
      expect(MockTimer(rules: r, elapsedSeconds: 2691).label, '00:09');
    });
  });
}
