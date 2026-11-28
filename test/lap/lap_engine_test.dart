import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/lap/domain/child_progress.dart';
import 'package:mindrace/features/lap/domain/lap_engine.dart';
import 'package:mindrace/features/lap/domain/lap_state.dart';

const String kDateKey = '20261128';

LapState lapWith({
  List<String> done = const <String>[],
  LapStatus status = LapStatus.open,
  bool bonusAwarded = false,
  int xp = 0,
  int coins = 0,
  String dateKey = kDateKey,
}) =>
    LapState(
      parentUid: 'u1',
      childId: 'c1',
      dateKey: dateKey,
      classLevel: 7,
      medium: 'te',
      taskIds: const <String>['t1', 't2', 't3'],
      completedTaskIds: done,
      status: status,
      bonusAwarded: bonusAwarded,
      xpEarned: xp,
      coinsEarned: coins,
    );

ChildProgress childWith({
  int xp = 0,
  int coins = 0,
  int streak = 0,
  int longest = 0,
  String? last,
  int laps = 0,
}) =>
    ChildProgress(
      xp: xp,
      coins: coins,
      streakCurrent: streak,
      streakLongest: longest,
      lastLapDateKey: last,
      lapCount: laps,
    );

int sumXp(List<LapAward> awards) {
  int total = 0;
  for (final LapAward award in awards) {
    total += award.xp;
  }
  return total;
}

int sumCoins(List<LapAward> awards) {
  int total = 0;
  for (final LapAward award in awards) {
    total += award.coins;
  }
  return total;
}

void main() {
  group('one daily task', () {
    test('pays 10 XP and 5 coins and keeps the lap open', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(),
        child: childWith(),
        taskId: 't1',
      );

      expect(t.changed, isTrue);
      expect(t.completedNow, isFalse);
      expect(t.awards.length, 1);
      expect(t.awards.first.kind, LapAward.kindTask);
      expect(t.awards.first.xp, 10);
      expect(t.awards.first.coins, 5);

      expect(t.lap.completedTaskIds, <String>['t1']);
      expect(t.lap.status, LapStatus.open);
      expect(t.lap.xpEarned, 10);
      expect(t.lap.coinsEarned, 5);

      expect(t.child.xp, 10);
      expect(t.child.coins, 5);
      expect(t.child.streakCurrent, 0);
      expect(t.child.lastActiveDateKey, kDateKey);
    });

    test('the same task twice pays nothing the second time (idempotent)', () {
      final LapTransition first = LapEngine.completeTask(
        lap: lapWith(),
        child: childWith(),
        taskId: 't1',
      );
      final LapTransition second = LapEngine.completeTask(
        lap: first.lap,
        child: first.child,
        taskId: 't1',
      );

      expect(second.changed, isFalse);
      expect(second.awards, isEmpty);
      expect(second.lap.xpEarned, 10);
      expect(second.child.xp, 10);
    });

    test('a task that is not in today\'s lap is rejected', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(),
        child: childWith(),
        taskId: 'not-today',
      );
      expect(t.changed, isFalse);
      expect(t.awards, isEmpty);
    });
  });

  group('lap completion', () {
    test('third task pays the lap bonus and starts the streak', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(
          done: const <String>['t1', 't2'],
          xp: 20,
          coins: 10,
        ),
        child: childWith(xp: 20, coins: 10),
        taskId: 't3',
      );

      expect(t.completedNow, isTrue);
      expect(t.lap.isComplete, isTrue);
      expect(t.lap.bonusAwarded, isTrue);

      // this write: task 10 + lap bonus 25 + streak bonus 5 (day 1)
      expect(sumXp(t.awards), 40);
      expect(sumCoins(t.awards), 30);
      // the day's running totals include the two tasks already done earlier
      expect(t.lap.xpEarned, 60);
      expect(t.lap.coinsEarned, 40);
      expect(t.child.xp, 60);
      expect(t.child.coins, 40);
      expect(t.child.streakCurrent, 1);
      expect(t.child.streakLongest, 1);
      expect(t.child.lastLapDateKey, kDateKey);
      expect(t.child.lapCount, 1);
    });

    test('the ledger always adds up to the child totals', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1']),
        child: childWith(xp: 500, coins: 90, streak: 3, longest: 5, last: '20261127'),
        taskId: 't2',
      );

      // This is the invariant Phase 7 reconciles nightly.
      expect(t.child.xp - 500, sumXp(t.awards));
      expect(t.child.coins - 90, sumCoins(t.awards));
    });

    test('a finished lap can never pay the bonus twice', () {
      final LapTransition finished = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1', 't2']),
        child: childWith(),
        taskId: 't3',
      );
      final LapTransition replay = LapEngine.completeTask(
        lap: finished.lap,
        child: finished.child,
        taskId: 't3',
      );

      expect(replay.changed, isFalse);
      expect(replay.lap.xpEarned, finished.lap.xpEarned);
      expect(replay.child.xp, finished.child.xp);
      expect(replay.child.streakCurrent, finished.child.streakCurrent);
    });

    test('worst-case single write matches the Firestore rules ceiling', () {
      // A 7-day streak completing the last task in one transaction:
      // task 10 + lap 25 + streak 35 = 70 XP, task 5 + lap 25 = 30 coins.
      // firestore.rules hard-codes the same two numbers, so if somebody raises
      // an award without raising the rules, this test fails first.
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1', 't2']),
        child: childWith(streak: 7, longest: 7, last: '20261127'),
        taskId: 't3',
      );

      expect(sumXp(t.awards), AppConfig.maxXpPerLapWrite);
      expect(sumCoins(t.awards), AppConfig.maxCoinsPerLapWrite);
    });
  });

  group('streak across days', () {
    test('the next day continues the streak and raises the bonus', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1', 't2']),
        child: childWith(streak: 1, longest: 1, last: '20261127', laps: 1),
        taskId: 't3',
      );

      expect(t.child.streakCurrent, 2);
      expect(t.child.streakLongest, 2);
      expect(t.child.lapCount, 2);
      // task 10 + lap 25 + day-2 streak 10
      expect(sumXp(t.awards), 45);
    });

    test('missing a day resets the streak but keeps the best', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1', 't2']),
        child: childWith(streak: 9, longest: 9, last: '20261120', laps: 9),
        taskId: 't3',
      );

      expect(t.child.streakCurrent, 1);
      expect(t.child.streakLongest, 9);
      // day-1 bonus, not day-10
      expect(sumXp(t.awards), 40);
    });

    test('level is derived from XP and can go up mid-lap', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(),
        child: childWith(xp: 990),
        taskId: 't1',
      );
      expect(t.child.xp, 1000);
      expect(t.child.level, 2);
    });
  });

  group('ledger ids (deterministic, so retries are safe)', () {
    test('event ids follow child_date_kind_ref', () {
      expect(const LapAward.task('t1').eventId('c1', kDateKey), 'c1_20261128_task_t1');
      expect(const LapAward.lapBonus().eventId('c1', kDateKey), 'c1_20261128_lap_bonus_lap');
      expect(
        const LapAward.streakBonus(20).eventId('c1', kDateKey),
        'c1_20261128_streak_bonus_streak',
      );
    });

    test('event payload carries the earn-table amounts', () {
      final Map<String, dynamic> event = const LapAward.task('t1').toMap(
        parentUid: 'u1',
        childId: 'c1',
        dateKey: kDateKey,
        streakDay: 3,
      );

      expect(event['kind'], 'task');
      expect(event['xp'], 10);
      expect(event['coins'], 5);
      expect(event['source'], 'client_txn');
      expect(event['eventId'], 'c1_20261128_task_t1');
    });
  });

  group('serialisation', () {
    test('lap survives a toMap / fromMap round trip', () {
      final LapTransition t = LapEngine.completeTask(
        lap: lapWith(done: const <String>['t1', 't2']),
        child: childWith(streak: 2, longest: 2, last: '20261127'),
        taskId: 't3',
      );

      final LapState restored = LapState.fromMap(t.lap.toMap());
      expect(restored.isComplete, isTrue);
      expect(restored.bonusAwarded, isTrue);
      expect(restored.completedTaskIds.length, 3);
      expect(restored.xpEarned, t.lap.xpEarned);
      expect(restored.coinsEarned, t.lap.coinsEarned);
      expect(restored.progress, 1);
    });

    test('child progress survives a round trip and keeps the streak map', () {
      final ChildProgress original =
          childWith(xp: 120, coins: 45, streak: 3, longest: 8, last: kDateKey, laps: 3);
      final ChildProgress restored = ChildProgress.fromMap(original.toMap());

      expect(restored.xp, 120);
      expect(restored.coins, 45);
      expect(restored.streakCurrent, 3);
      expect(restored.streakLongest, 8);
      expect(restored.lastLapDateKey, kDateKey);
      expect(restored.lapCount, 3);
      expect(restored.level, AppConfig.levelForXp(120));
    });

    test('a half-written document does not crash the home screen', () {
      final LapState broken = LapState.fromMap(<String, dynamic>{'tasks': 'oops'});
      expect(broken.tasksTotal, 0);
      expect(broken.progress, 0);
      expect(broken.isComplete, isFalse);
    });
  });
}
