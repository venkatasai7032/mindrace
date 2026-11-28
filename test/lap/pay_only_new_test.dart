import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/child_progress.dart';
import 'package:mindrace/features/lap/domain/lap_engine.dart';
import 'package:mindrace/features/lap/domain/lap_state.dart';

/// `LapEngine.payOnlyNew` is the guard that makes delete-and-replay pay
/// nothing. **Contract:** the lap and child handed to it are already
/// *post-award* — `LapRepository._commit` is called after the caller has added
/// the XP/coins (see `completeTask`, `settleQuiz`, `completeGame`), so a
/// duplicate is removed from counters that already contain it.
///
/// Every number below is the earn table (docs/00-product-spec.md §7.1):
///   daily task  10 XP /  5 coins
///   lap bonus   25 XP / 25 coins
///   quiz answer 20 XP /  2 coins   (coins = AppConfig.quizCoinsPerCorrect)
void main() {
  const String childId = 'c1';
  const String dateKey = '2026-11-28';

  ChildProgress child({int xp = 100, int coins = 10}) =>
      ChildProgress.empty().adding(xp: xp, coins: coins);

  LapState lap() => LapState.empty(
        parentUid: 'p1',
        childId: childId,
        dateKey: dateKey,
        taskIds: const <String>['t1', 't2', 't3'],
        classLevel: 7,
        medium: 'en',
      );

  /// The two lines the repository sends for the task that also completes the
  /// lap: 10 + 25 = 35 XP, 5 + 25 = 30 coins. (Streak is out of scope here; it
  /// would add a third `streak_bonus` line.)
  const List<LapAward> taskAndBonus = <LapAward>[
    LapAward.task('t1'),
    LapAward.lapBonus(),
  ];

  group('payOnlyNew', () {
    test('pays everything when the ledger is empty', () {
      // Post-award state: 100 + 35 XP, 10 + 30 coins.
      final LapState before = lap().copyWith(xpEarned: 35, coinsEarned: 30);
      final ChildProgress childBefore = child(xp: 135, coins: 40);

      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: taskAndBonus,
        existingEventIds: const <String>{},
        childId: childId,
        dateKey: dateKey,
      );

      // Nothing is a duplicate, so nothing is taken back.
      expect(paid.written, hasLength(2));
      expect(
        paid.written.map((LapAward award) => award.kind),
        <String>[LapAward.kindTask, LapAward.kindLapBonus],
      );
      expect(paid.lap.xpEarned, 35);
      expect(paid.lap.coinsEarned, 30);
      expect(paid.child.xp, 135);
      expect(paid.child.coins, 40);
    });

    test('pays nothing when both lines already exist', () {
      // A deleted lap replayed: the engine added 35/30 again, but both ledger
      // ids are already there, so the counters must come back down.
      //
      // The ids are built with `eventId()`, never typed by hand. The ledger id
      // is `childId_dateKey_kind_refId` (firestore.rules rebuilds and compares
      // the same string), and the lap-bonus line ends in `_lap`, not in the
      // literal `lap_bonus` — a hand-written id that looks right silently
      // becomes a *different* document, which is how this test first failed.
      final LapState before = lap().copyWith(xpEarned: 35, coinsEarned: 30);
      final ChildProgress childBefore = child(xp: 135, coins: 40);

      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: taskAndBonus,
        existingEventIds: <String>{
          for (final LapAward award in taskAndBonus)
            award.eventId(childId, dateKey),
        },
        childId: childId,
        dateKey: dateKey,
      );

      // Guards the whole class of bug: the ids really are the two distinct
      // documents the engine would write.
      expect(
        taskAndBonus.map((LapAward a) => a.eventId(childId, dateKey)),
        <String>['c1_2026-11-28_task_t1', 'c1_2026-11-28_lap_bonus_lap'],
      );

      expect(paid.written, isEmpty);
      expect(paid.lap.xpEarned, 0);
      expect(paid.lap.coinsEarned, 0);
      // Back to where the replay started — never below it.
      expect(paid.child.xp, 100);
      expect(paid.child.coins, 10);
    });

    test('pays only the new line when the task was already paid', () {
      final LapState before = lap().copyWith(xpEarned: 35, coinsEarned: 30);
      final ChildProgress childBefore = child(xp: 135, coins: 40);

      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: taskAndBonus,
        existingEventIds: const <String>{'c1_2026-11-28_task_t1'},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, hasLength(1));
      expect(paid.written.single.kind, LapAward.kindLapBonus);
      // The task's 10 XP / 5 coins are removed; the bonus's 25 / 25 stay.
      expect(paid.lap.xpEarned, 25);
      expect(paid.lap.coinsEarned, 25);
      expect(paid.child.xp, 125);
      expect(paid.child.coins, 35);
    });

    test('a repeated quiz answer pays nothing the second time', () {
      // A hard answer: 40 XP + 2 coins (AppConfig.quizCoinsPerCorrect).
      final LapAward answer = LapAward.quizAnswer(questionId: 'q12', xp: 40);
      final LapState before = lap().copyWith(xpEarned: 40, coinsEarned: 2);
      final ChildProgress childBefore = child(xp: 140, coins: 12);

      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: <LapAward>[answer],
        existingEventIds: <String>{answer.eventId(childId, dateKey)},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, isEmpty);
      expect(paid.lap.xpEarned, 0);
      expect(paid.lap.coinsEarned, 0);
      expect(paid.child.xp, 100);
      expect(paid.child.coins, 10);
    });

    test('nothing to take back leaves the counters exactly as they are', () {
      // The early return (no duplicates at all) must not touch the objects.
      final LapState before = lap().copyWith(xpEarned: 12, coinsEarned: 4);
      final ChildProgress childBefore = child(xp: 112, coins: 14);

      final PayResult paid = LapEngine.payOnlyNew(
        lap: before,
        child: childBefore,
        awards: <LapAward>[const LapAward.practice('card1')],
        existingEventIds: const <String>{},
        childId: childId,
        dateKey: dateKey,
      );

      expect(paid.written, hasLength(1));
      expect(paid.lap.xpEarned, 12);
      expect(paid.lap.coinsEarned, 4);
      expect(paid.child.xp, 112);
      expect(paid.child.coins, 14);
    });
  });
}
