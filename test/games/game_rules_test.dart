import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/games/domain/game_kind.dart';
import 'package:mindrace/features/games/domain/game_rules.dart';

void main() {
  group('earn table', () {
    test('numbers match AppConfig (and the rules file)', () {
      expect(GameRules.xpPerSession, 15);
      expect(GameRules.coinsPerSession, 10);
      expect(GameRules.xpPerSession, AppConfig.gameXp);
      expect(GameRules.coinsPerSession, AppConfig.gameCoins);
    });

    test('two paid sessions a day, twelve sessions a day at most', () {
      expect(GameRules.maxPaidPerDay, 2);
      expect(GameRules.maxSessionsPerDay, 12);
      expect(GameRules.maxXpPerDay, 30);
      expect(GameRules.maxCoinsPerDay, 20);
    });
  });

  group('xpFor / coinsFor', () {
    test('first two distinct games of the day pay', () {
      expect(GameRules.xpFor(paidToday: 0, alreadyPaidKind: false), 15);
      expect(GameRules.xpFor(paidToday: 1, alreadyPaidKind: false), 15);
      expect(GameRules.coinsFor(paidToday: 0, alreadyPaidKind: false), 10);
      expect(GameRules.coinsFor(paidToday: 1, alreadyPaidKind: false), 10);
    });

    test('the third game of the day is practice', () {
      expect(GameRules.xpFor(paidToday: 2, alreadyPaidKind: false), 0);
      expect(GameRules.coinsFor(paidToday: 2, alreadyPaidKind: false), 0);
    });

    test('replaying a game that already paid is practice', () {
      expect(GameRules.xpFor(paidToday: 1, alreadyPaidKind: true), 0);
      expect(GameRules.coinsFor(paidToday: 1, alreadyPaidKind: true), 0);
    });
  });

  group('paidSessionsLeft', () {
    test('counts down and never goes negative', () {
      expect(GameRules.paidSessionsLeft(0), 2);
      expect(GameRules.paidSessionsLeft(1), 1);
      expect(GameRules.paidSessionsLeft(2), 0);
      expect(GameRules.paidSessionsLeft(5), 0);
    });
  });

  group('GameKind', () {
    test('ids are the ones the rules whitelist', () {
      expect(GameKind.allIds, <String>['memory', 'sequence', 'quick_maths']);
      expect(GameKind.values.map((GameKind k) => k.id).toList(), GameKind.allIds);
    });

    test('fromId round-trips and rejects unknown ids', () {
      expect(GameKind.fromId('memory'), GameKind.memory);
      expect(GameKind.fromId('quick_maths'), GameKind.quickMaths);
      expect(() => GameKind.fromId('chess'), throwsA(isA<ArgumentError>()));
    });

    test('session lengths follow the spec', () {
      expect(GameKind.memory.sessionSeconds, 90);
      expect(GameKind.quickMaths.sessionSeconds, 60);
      expect(GameKind.memory.startDifficulty, 6);
      expect(GameKind.sequence.startDifficulty, 3);
    });
  });
}
