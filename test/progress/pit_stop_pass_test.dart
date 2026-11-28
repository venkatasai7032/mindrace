import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/progress/domain/pit_stop_pass.dart';

void main() {
  group('numbers match the spec', () {
    test('150 coins, max 2 held, one free every 7-day streak', () {
      expect(PitStopPass.priceCoins, 150);
      expect(PitStopPass.maxHeld, 2);
      expect(PitStopPass.freeEveryStreakDay, 7);
    });
  });

  group('canBuy', () {
    test('needs 150 coins and a free slot', () {
      expect(PitStopPass.canBuy(coins: 150, held: 0), isTrue);
      expect(PitStopPass.canBuy(coins: 400, held: 1), isTrue);
      expect(PitStopPass.canBuy(coins: 149, held: 0), isFalse);
      expect(PitStopPass.canBuy(coins: 1000, held: 2), isFalse);
    });
  });

  group('earnsFreePass', () {
    test('every seventh day of a streak', () {
      expect(PitStopPass.earnsFreePass(0), isFalse);
      expect(PitStopPass.earnsFreePass(6), isFalse);
      expect(PitStopPass.earnsFreePass(7), isTrue);
      expect(PitStopPass.earnsFreePass(8), isFalse);
      expect(PitStopPass.earnsFreePass(14), isTrue);
      expect(PitStopPass.earnsFreePass(21), isTrue);
    });
  });

  group('protectsStreak', () {
    test('covers exactly one missed day', () {
      expect(PitStopPass.protectsStreak(held: 1, missedDays: 1), isTrue);
      expect(PitStopPass.protectsStreak(held: 2, missedDays: 1), isTrue);
      expect(PitStopPass.protectsStreak(held: 0, missedDays: 1), isFalse);
      expect(PitStopPass.protectsStreak(held: 2, missedDays: 2), isFalse);
      expect(PitStopPass.protectsStreak(held: 2, missedDays: 0), isFalse);
    });
  });

  group('capHeld', () {
    test('never above two', () {
      expect(PitStopPass.capHeld(0), 0);
      expect(PitStopPass.capHeld(1), 1);
      expect(PitStopPass.capHeld(2), 2);
      expect(PitStopPass.capHeld(3), 2);
    });
  });
}
