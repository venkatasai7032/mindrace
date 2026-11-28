import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/quiz/domain/ladder_rules.dart';

void main() {
  group('LadderRules.segmentForIndex', () {
    test('maps 15 questions to three segments of five', () {
      for (int i = 0; i < 5; i++) {
        expect(LadderRules.segmentForIndex(i), 1);
      }
      for (int i = 5; i < 10; i++) {
        expect(LadderRules.segmentForIndex(i), 2);
      }
      for (int i = 10; i < 15; i++) {
        expect(LadderRules.segmentForIndex(i), 3);
      }
    });
  });

  group('answer XP and pit stops', () {
    test('10 / 20 / 40 points per segment', () {
      expect(LadderRules.xpForSegment(1), 10);
      expect(LadderRules.xpForSegment(2), 20);
      expect(LadderRules.xpForSegment(3), 40);
    });

    test('pit stops sit after Q5 and Q10', () {
      expect(LadderRules.pitStopAfterFirst, 5);
      expect(LadderRules.pitStopAfterSecond, 10);
    });

    test('bankAfter matches the pit-stop values', () {
      expect(LadderRules.bankAfter(0), 0);
      expect(LadderRules.bankAfter(4), 0);
      expect(LadderRules.bankAfter(5), 50);
      expect(LadderRules.bankAfter(9), 50);
      expect(LadderRules.bankAfter(10), 150);
      expect(LadderRules.bankAfter(15), 150);
    });
  });

  group('timers', () {
    test('45 s for class 6–7, 35 s for 8–9, 30 s for 10 and above', () {
      expect(LadderRules.timerSeconds(6), 45);
      expect(LadderRules.timerSeconds(7), 45);
      expect(LadderRules.timerSeconds(8), 35);
      expect(LadderRules.timerSeconds(9), 35);
      expect(LadderRules.timerSeconds(10), 30);
    });
  });

  group('ladder ceilings', () {
    test('a perfect run is 350 + 10 + 50 = 410 XP', () {
      final int answers = 5 * LadderRules.xpForSegment(1) +
          5 * LadderRules.xpForSegment(2) +
          5 * LadderRules.xpForSegment(3);

      expect(answers, 350);
      expect(answers + AppConfig.quizFinishXp + AppConfig.quizPerfectXp,
          LadderRules.maxXpPerLadder);
      expect(LadderRules.maxXpPerLadder, 410);
    });

    test('a perfect run is 30 + 15 + 20 = 65 coins', () {
      final int answerCoins = AppConfig.quizLadderSize * AppConfig.quizCoinsPerCorrect;

      expect(answerCoins, 30);
      expect(answerCoins + AppConfig.quizFinishCoins + AppConfig.quizPerfectCoins,
          LadderRules.maxCoinsPerLadder);
      expect(LadderRules.maxCoinsPerLadder, 65);
    });

    test('the day ceiling covers a perfect ladder', () {
      // 3 tasks + lap bonus + best streak bonus = 90 XP / 40 coins (Phase 2)
      expect(AppConfig.maxXpPerDayLap, greaterThanOrEqualTo(90 + LadderRules.maxXpPerLadder));
      expect(AppConfig.maxCoinsPerDayLap, greaterThanOrEqualTo(40 + LadderRules.maxCoinsPerLadder));
    });
  });

  group('isPerfect', () {
    test('only a full sweep counts', () {
      expect(LadderRules.isPerfect(15, 15), isTrue);
      expect(LadderRules.isPerfect(14, 15), isFalse);
      expect(LadderRules.isPerfect(0, 0), isFalse);
    });
  });
}
