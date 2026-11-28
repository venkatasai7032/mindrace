import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/games/domain/quick_maths_round.dart';

void main() {
  group('build', () {
    test('makes ten questions with four usable options each', () {
      final QuickMathsRound round =
          QuickMathsRound.build(seed: 2024, classLevel: 6);

      expect(round.questions, hasLength(10));
      for (final MathsQuestion question in round.questions) {
        expect(question.options, hasLength(4));
        expect(question.options.toSet(), hasLength(4),
            reason: 'duplicate answers would make a question unanswerable');
        expect(question.options.contains(question.answer), isTrue);
        expect(question.options.every((int value) => value >= 0), isTrue);
      }
      expect(round.isComplete, isFalse);
      expect(round.current, isNotNull);
    });

    test('is deterministic for the same seed and class', () {
      final QuickMathsRound a = QuickMathsRound.build(seed: 77, classLevel: 8);
      final QuickMathsRound b = QuickMathsRound.build(seed: 77, classLevel: 8);

      expect(
        a.questions.map((MathsQuestion q) => q.prompt).toList(),
        b.questions.map((MathsQuestion q) => q.prompt).toList(),
      );
    });

    test('class 6 gets only + and −, class 8+ gets all four', () {
      // A long round so the assertion cannot be flaky: 200 draws from four
      // operations will always cover all four with a fixed seed.
      final Set<String> easy = QuickMathsRound.build(
        seed: 5,
        classLevel: 6,
        count: 200,
      ).questions.map((MathsQuestion q) => q.operation).toSet();
      final Set<String> hard = QuickMathsRound.build(
        seed: 5,
        classLevel: 9,
        count: 200,
      ).questions.map((MathsQuestion q) => q.operation).toSet();

      expect(easy.difference(<String>{'+', '-'}), isEmpty);
      expect(hard.containsAll(<String>{'+', '-', '×', '÷'}), isTrue);
    });

    test('subtraction never goes negative and division is exact', () {
      for (int classLevel = 6; classLevel <= 10; classLevel++) {
        final QuickMathsRound round =
            QuickMathsRound.build(seed: classLevel * 31, classLevel: classLevel);
        for (final MathsQuestion question in round.questions) {
          expect(question.answer, isNonNegative, reason: question.prompt);
          if (question.operation == '÷') {
            final List<String> parts = question.prompt.split(' ÷ ');
            final int a = int.parse(parts[0]);
            final int b = int.parse(parts[1]);
            expect(a % b, 0, reason: 'division must be exact: ${question.prompt}');
            expect(question.answer, a ~/ b);
          }
          if (question.operation == '×') {
            final List<String> parts = question.prompt.split(' × ');
            expect(
              int.parse(parts[0]) * int.parse(parts[1]),
              question.answer,
            );
          }
        }
      }
    });
  });

  group('answer', () {
    test('a correct answer scores 10 and grows the streak', () {
      QuickMathsRound round = QuickMathsRound.build(seed: 3, classLevel: 6);
      for (int i = 0; i < 3; i++) {
        round = round.answer(round.current!.answer);
      }

      expect(round.correct, 3);
      expect(round.wrong, 0);
      expect(round.score, 30);
      expect(round.streak, 3);
      expect(round.bestStreak, 3);
      expect(round.index, 3);
    });

    test('a wrong answer resets the streak but keeps the score', () {
      QuickMathsRound round = QuickMathsRound.build(seed: 3, classLevel: 6);
      round = round.answer(round.current!.answer);
      round = round.answer(round.current!.answer);
      final int wrongValue = round.current!.answer + 1;
      round = round.answer(wrongValue);

      expect(round.correct, 2);
      expect(round.wrong, 1);
      expect(round.score, 20);
      expect(round.streak, 0);
      expect(round.bestStreak, 2);
    });

    test('skip counts as wrong and moves on', () {
      final QuickMathsRound start = QuickMathsRound.build(seed: 3, classLevel: 6);
      final QuickMathsRound round = start.skip();

      expect(round.index, 1);
      expect(round.wrong, 1);
      expect(round.correct, 0);
    });

    test('finishes after ten answers and ignores extra input', () {
      QuickMathsRound round = QuickMathsRound.build(seed: 3, classLevel: 6);
      for (int i = 0; i < 10; i++) {
        round = round.answer(round.current!.answer);
      }

      expect(round.isComplete, isTrue);
      expect(round.current, isNull);
      expect(round.score, 100);
      expect(identical(round.answer(0), round), isTrue);
    });
  });
}
