import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/lap_engine.dart';
import 'package:mindrace/features/lap/domain/child_progress.dart';

void main() {
  const String childId = 'c1';
  const String dateKey = '2026-11-28';

  ChildProgress child({int xp = 100, int coins = 10}) =>
      ChildProgress.empty().adding(xp: xp, coins: coins);

  LapState lap() => LapState.empty(
        parentUid: 'p1',
        childId: childId,
        dateKey: dateKey,
        taskIds: const <String>['t1'],
        classLevel: 7,
        medium: 'en',
      );

  group('payOnlyNew', () {
    test('pays everything when the ledger is empty', () {
      final LapState before = lap();
      final ChildProgress childBefore = child();
      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: <LapAward>[const LapAward.task('t1'), const LapAward.lapBonus()],
        existingEventIds: const <String>{},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, hasLength(2));
      expect(paid.child.xp, childBefore.xp);
      expect(paid.child.coins, childBefore.coins);
      expect(paid.lap.xpEarned, before.xpEarned);
    });

    test('pays nothing when both lines already exist', () {
      final ChildProgress before = child();
      final LapState before = lap().copyWith(xpEarned: 60, coinsEarned: 6);
      final PayResult paid = LapEngine.payOnlyNew(
        lap: lap,
        child: childBefore,
        awards: <LapAward>[const LapAward.task('t1'), const LapAward.lapBonus()],
        existingEventIds: const <String>{
          'c1_2026-11-28_task_t1',
          'c1_2026-11-28_lap_bonus',
        },
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, isEmpty);
      // The engine had already added the points to these copies, so "pay
      // nothing" means the totals come back down to where they were.
      expect(paid.lap.xpEarned, 0);
      expect(paid.lap.coinsEarned, 0);
    });

    test('pays only the new line when the task was already paid', () {
      final ChildProgress doubled = child(xp: 160, coins: 16);
      final LapState before = lap().copyWith(xpEarned: 60, coinsEarned: 6);
      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: doubled,
        awards: <LapAward>[const LapAward.task('t1'), const LapAward.lapBonus()],
        existingEventIds: const <String>{'c1_2026-11-28_task_t1'},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, hasLength(1));
      expect(paid.written.single.kind, LapAward.kindLapBonus);
      expect(paid.child.xp, lessThan(doubled.xp));
      expect(paid.lap.xpEarned, lessThan(before.xpEarned));
    });

    test('a repeated quiz answer pays nothing the second time', () {
      final LapAward answer = LapAward.quizAnswer(questionId: 'q12', xp: 20);
      final PayResult paid = LapEngine.payOnlyNew(
        lap: lap(),
        child: child(),
        awards: <LapAward>[answer],
        existingEventIds: <String>{answer.eventId(childId, dateKey)},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, isEmpty);
      expect(paid.lap.xpEarned, lessThanOrEqualTo(0));
    });
  });
}
