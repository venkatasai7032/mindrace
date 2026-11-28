import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/child_progress.dart';
import 'package:mindrace/features/lap/domain/lap_engine.dart';
import 'package:mindrace/features/lap/domain/lap_state.dart';
import 'package:mindrace/features/lap/domain/streak_rules.dart';

const String kToday = '20261128';
const String kYesterday = '20261127';
const String kTwoDaysAgo = '20261126';

LapState openLap() => const LapState(
      parentUid: 'u1',
      childId: 'c1',
      dateKey: kToday,
      classLevel: 7,
      medium: 'te',
      taskIds: <String>['t1', 't2', 't3'],
      completedTaskIds: <String>[],
    );

ChildProgress childWith({
  int streak = 0,
  int longest = 0,
  String? last,
  int passes = 0,
}) =>
    ChildProgress(
      xp: 0,
      coins: 0,
      streakCurrent: streak,
      streakLongest: longest,
      lastLapDateKey: last,
      passes: passes,
    );

/// Complete all three tasks and return the final transition.
LapTransition completeAll(LapState lap, ChildProgress child) {
  LapTransition result = LapEngine.completeTask(lap: lap, child: child, taskId: 't1');
  result = LapEngine.completeTask(
    lap: result.lap,
    child: result.child,
    taskId: 't2',
  );
  return LapEngine.completeTask(
    lap: result.lap,
    child: result.child,
    taskId: 't3',
  );
}

void main() {
  group('StreakRules with a Pit Stop Pass', () {
    test('a one-day gap is frozen by a pass', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 5,
        longest: 5,
        lastLapDateKey: kTwoDaysAgo,
        lapDateKey: kToday,
        passes: 1,
      );

      expect(outcome.current, 6);
      expect(outcome.longest, 6);
      expect(outcome.passConsumed, isTrue);
      expect(outcome.passes, 0);
    });

    test('a two-day gap is not frozen, pass or not', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 5,
        longest: 5,
        lastLapDateKey: '20261125',
        lapDateKey: kToday,
        passes: 2,
      );

      expect(outcome.current, 1);
      expect(outcome.passConsumed, isFalse);
      expect(outcome.passes, 2, reason: 'a pass is never spent on a long break');
    });

    test('a one-day gap without a pass restarts the streak', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 5,
        longest: 9,
        lastLapDateKey: kTwoDaysAgo,
        lapDateKey: kToday,
      );

      expect(outcome.current, 1);
      expect(outcome.longest, 9);
      expect(outcome.passes, 0);
    });

    test('a same-day retry changes nothing, including passes', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 3,
        longest: 3,
        lastLapDateKey: kToday,
        lapDateKey: kToday,
        passes: 2,
      );

      expect(outcome.incremented, isFalse);
      expect(outcome.current, 3);
      expect(outcome.passes, 2);
    });
  });

  group('LapEngine free pass', () {
    test('the 7th consecutive lap hands over a free pass', () {
      final LapTransition result = completeAll(
        openLap(),
        childWith(streak: 6, longest: 6, last: kYesterday),
      );

      expect(result.child.streakCurrent, 7);
      expect(result.child.passes, 1);
      expect(result.completedNow, isTrue);
    });

    test('a pass is not handed over on a normal day', () {
      final LapTransition result = completeAll(
        openLap(),
        childWith(streak: 3, longest: 3, last: kYesterday),
      );

      expect(result.child.streakCurrent, 4);
      expect(result.child.passes, 0);
    });

    test('the free pass is capped at two held', () {
      final LapTransition result = completeAll(
        openLap(),
        childWith(streak: 6, longest: 6, last: kYesterday, passes: 2),
      );

      expect(result.child.streakCurrent, 7);
      expect(result.child.passes, 2);
    });

    test('a missed day consumes a pass instead of resetting the streak', () {
      final LapTransition result = completeAll(
        openLap(),
        childWith(streak: 4, longest: 4, last: kTwoDaysAgo, passes: 1),
      );

      expect(result.child.streakCurrent, 5);
      expect(result.child.passes, 0);
      expect(result.child.streakLongest, 5);
    });

    test('without a pass a missed day restarts at one', () {
      final LapTransition result = completeAll(
        openLap(),
        childWith(streak: 4, longest: 4, last: kTwoDaysAgo),
      );

      expect(result.child.streakCurrent, 1);
      expect(result.child.streakLongest, 4);
    });
  });
}
