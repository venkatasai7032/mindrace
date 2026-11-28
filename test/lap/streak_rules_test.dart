import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/streak_rules.dart';

void main() {
  group('streak state machine', () {
    test('the first lap starts the streak at 1', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 0,
        longest: 0,
        lastLapDateKey: null,
        lapDateKey: '20261128',
      );
      expect(outcome.current, 1);
      expect(outcome.longest, 1);
      expect(outcome.lastLapDateKey, '20261128');
      expect(outcome.incremented, isTrue);
    });

    test('a consecutive day increments and updates the best', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 4,
        longest: 4,
        lastLapDateKey: '20261127',
        lapDateKey: '20261128',
      );
      expect(outcome.current, 5);
      expect(outcome.longest, 5);
      expect(outcome.incremented, isTrue);
    });

    test('same lap day twice is a no-op (idempotent retry)', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 4,
        longest: 7,
        lastLapDateKey: '20261128',
        lapDateKey: '20261128',
      );
      expect(outcome.current, 4);
      expect(outcome.longest, 7);
      expect(outcome.incremented, isFalse);
    });

    test('a missed day resets the streak but keeps the best', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 9,
        longest: 9,
        lastLapDateKey: '20261120',
        lapDateKey: '20261128',
      );
      expect(outcome.current, 1);
      expect(outcome.longest, 9);
      expect(outcome.incremented, isTrue);
    });

    test('month rollover still counts as consecutive', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 12,
        longest: 12,
        lastLapDateKey: '20261130',
        lapDateKey: '20261201',
      );
      expect(outcome.current, 13);
      expect(outcome.incremented, isTrue);
    });

    test('the best never goes down, even after a reset', () {
      final StreakOutcome outcome = StreakRules.onLapCompleted(
        current: 1,
        longest: 30,
        lastLapDateKey: '20260901',
        lapDateKey: '20261128',
      );
      expect(outcome.current, 1);
      expect(outcome.longest, 30);
    });
  });

  group('streak bonus XP (earn table: +5 x min(streak, 7))', () {
    test('grows by 5 a day up to a week', () {
      expect(StreakRules.bonusXp(1), 5);
      expect(StreakRules.bonusXp(2), 10);
      expect(StreakRules.bonusXp(6), 30);
      expect(StreakRules.bonusXp(7), 35);
    });

    test('is capped at 7 days so a long streak cannot break the economy', () {
      expect(StreakRules.bonusXp(8), 35);
      expect(StreakRules.bonusXp(30), 35);
      expect(StreakRules.bonusXp(365), 35);
    });

    test('no streak, no bonus', () {
      expect(StreakRules.bonusXp(0), 0);
      expect(StreakRules.bonusXp(-3), 0);
    });
  });
}
