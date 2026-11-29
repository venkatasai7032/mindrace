import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/goal/domain/goal_content.dart';
import 'package:mindrace/features/goal/domain/placement.dart';

/// Hand-calculated expectations, all from the rules in docs/V2-JOURNEYS.md §4.1:
///   <= 5 correct  -> beginner
///   6..10         -> intermediate
///   >= 11         -> advanced
///   <= 2 of the first 6 -> stop early (the level is already beginner)

List<bool> answers(int correct, {int asked = 15}) =>
    <bool>[for (int i = 0; i < asked; i++) i < correct];

GoalQuestion question(String id, int difficulty) => GoalQuestion(
      id: id,
      subject: 'reasoning',
      topic: 'reason_series',
      difficulty: difficulty,
      textEn: 'q $id',
      textTe: 'ప్ర $id',
      optionsEn: const <String>['a', 'b', 'c', 'd'],
      optionsTe: const <String>['అ', 'బ', 'స', 'ద'],
      correctIndex: 0,
      explanationEn: 'because',
      explanationTe: 'ఎందుకంటే',
      hintEn: 'hint',
      hintTe: 'సూచన',
    );

void main() {
  group('levelFor boundaries', () {
    test('5 correct is beginner, 6 is intermediate', () {
      expect(PlacementScorer.levelFor(0), PlacementLevel.beginner);
      expect(PlacementScorer.levelFor(5), PlacementLevel.beginner);
      expect(PlacementScorer.levelFor(6), PlacementLevel.intermediate);
    });

    test('10 correct is intermediate, 11 is advanced', () {
      expect(PlacementScorer.levelFor(10), PlacementLevel.intermediate);
      expect(PlacementScorer.levelFor(11), PlacementLevel.advanced);
      expect(PlacementScorer.levelFor(15), PlacementLevel.advanced);
    });

    test('levels map to the SAME 1..3 difficulty scale as questions', () {
      expect(PlacementLevel.beginner.difficulty, 1);
      expect(PlacementLevel.intermediate.difficulty, 2);
      expect(PlacementLevel.advanced.difficulty, 3);
    });

    test('an unknown key degrades to beginner, not to a crash', () {
      expect(PlacementLevelX.fromKey('expert'), PlacementLevel.beginner);
      expect(PlacementLevelX.fromKey('advanced'), PlacementLevel.advanced);
    });
  });

  group('early exit', () {
    test('two or fewer of the first six stops the test', () {
      expect(PlacementScorer.shouldStopEarly(answers(0)), isTrue);
      expect(PlacementScorer.shouldStopEarly(answers(2)), isTrue);
    });

    test('three of six continues', () {
      expect(PlacementScorer.shouldStopEarly(answers(3)), isFalse);
    });

    test('the first six are not re-scored later: a strong finish does not rescue', () {
      // Weak start, then all correct. The exit is decided at question 6.
      final List<bool> weakStart = <bool>[
        false, false, true, false, false, false, // 1 correct of 6
        true, true, true, true, true, true, true, true, true,
      ];
      expect(PlacementScorer.shouldStopEarly(weakStart), isTrue);
    });

    test('a list shorter than six never triggers the early exit', () {
      expect(PlacementScorer.shouldStopEarly(<bool>[false, false]), isFalse);
      expect(PlacementScorer.shouldStopEarly(<bool>[]), isFalse);
    });
  });

  group('score', () {
    test('a full run scores every answer', () {
      final PlacementResult result = PlacementScorer.score(answers(12));

      expect(result.stop, PlacementStop.completed);
      expect(result.level, PlacementLevel.advanced);
      expect(result.correct, 12);
      expect(result.asked, 15);
      expect(result.percent, 80);
      expect(result.isProvisional, isFalse);
    });

    test('an early exit stops at question six and says so', () {
      final PlacementResult result = PlacementScorer.score(
        <bool>[false, false, true, false, false, false],
      );

      expect(result.stop, PlacementStop.earlyExit);
      expect(result.level, PlacementLevel.beginner);
      expect(result.asked, 6);
      expect(result.correct, 1);
      expect(result.percent, 17); // 1/6 = 16.67 -> 17
      expect(result.isProvisional, isTrue);
    });

    test('abandoning is not a failure: beginner, marked provisional', () {
      final PlacementResult result = PlacementScorer.score(
        <bool>[true, true, true],
        abandoned: true,
      );

      expect(result.stop, PlacementStop.abandoned);
      expect(result.level, PlacementLevel.beginner);
      expect(result.isProvisional, isTrue);
    });

    test('zero questions asked gives 0 percent, never NaN', () {
      final PlacementResult result = PlacementScorer.score(<bool>[]);

      expect(result.percent, 0);
      expect(result.level, PlacementLevel.beginner);
    });

    test('is deterministic for the same answers', () {
      final PlacementResult a = PlacementScorer.score(answers(9));
      final PlacementResult b = PlacementScorer.score(answers(9));

      expect(a.level, b.level);
      expect(a.stop, b.stop);
      expect(a.correct, b.correct);
    });
  });

  group('visibleQuestions', () {
    final PlacementPaper paper = PlacementPaper(
      questions: <GoalQuestion>[for (int i = 0; i < 15; i++) question('p$i', (i % 3) + 1)],
    );

    test('shows the whole paper before the exit', () {
      expect(PlacementScorer.visibleQuestions(paper, <bool>[true, true]).length, 15);
    });

    test('stops at the answered count once the exit fires', () {
      final List<bool> six = <bool>[false, false, false, false, false, false];
      expect(PlacementScorer.visibleQuestions(paper, six).length, 6);
    });

    test('never asks more questions than the paper has', () {
      final PlacementPaper short = PlacementPaper(
        questions: <GoalQuestion>[for (int i = 0; i < 5; i++) question('s$i', 1)],
      );
      expect(PlacementScorer.visibleQuestions(short, <bool>[]).length, 5);
    });

    test('an empty paper yields no questions', () {
      expect(PlacementScorer.visibleQuestions(const PlacementPaper(questions: <GoalQuestion>[]), <bool>[]), isEmpty);
    });
  });

  group('config', () {
    test('the placement shape matches the validator', () {
      // tool/check_goal_pack.py PLACEMENT_SIZE = 15 and the tier minimums; if
      // these drift, a validated pack and the app disagree.
      expect(AppConfig.placementQuestions, 15);
      expect(AppConfig.placementEarlyStopAt, 6);
      expect(AppConfig.placementBeginnerMax, 5);
      expect(AppConfig.placementIntermediateMax, 10);
    });
  });
}
