import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/lap_engine.dart';
import 'package:mindrace/features/lap/domain/ledger_check.dart';

void main() {
  group('LedgerCheck.of', () {
    test('matches when the ledger sums equal the lap counters', () {
      const List<LapAward> awards = <LapAward>[
        LapAward.task('t1'),
        LapAward.task('t2'),
        LapAward.task('t3'),
        LapAward.lapBonus(),
        LapAward.streakBonus(15),
      ];
      // 3 tasks (10 each) + lap bonus 25 + streak bonus 15 = 70 XP, and
      // 3 tasks (5 each) + lap bonus 25 = 40 coins, per the earn table.
      final LedgerCheck check = LedgerCheck.of(
        awards: awards,
        lapXp: 70,
        lapCoins: 40,
      );

      expect(check.rows, 5);
      expect(check.ledgerXp, 70);
      expect(check.ledgerCoins, 40);
      expect(check.ok, isTrue);
      expect(check.describe(), startsWith('ok'));
    });

    test('flags an XP mismatch', () {
      final LedgerCheck check = LedgerCheck.of(
        awards: const <LapAward>[LapAward.task('t1')],
        lapXp: 999,
        lapCoins: 5,
      );

      expect(check.xpMatches, isFalse);
      expect(check.coinsMatches, isTrue);
      expect(check.ok, isFalse);
      expect(check.describe(), contains('MISMATCH'));
    });

    test('flags a coin mismatch', () {
      final LedgerCheck check = LedgerCheck.of(
        awards: const <LapAward>[LapAward.lapBonus()],
        lapXp: 25,
        lapCoins: 0,
      );

      expect(check.coinsMatches, isFalse);
      expect(check.ok, isFalse);
    });

    test('an empty ledger matches a zero lap', () {
      final LedgerCheck check = LedgerCheck.of(
        awards: const <LapAward>[],
        lapXp: 0,
        lapCoins: 0,
      );

      expect(check.rows, 0);
      expect(check.ok, isTrue);
    });

    test('a coin sink row (negative coins) is counted, not ignored', () {
      final LedgerCheck check = LedgerCheck.of(
        awards: const <LapAward>[LapAward.passPurchase()],
        lapXp: 0,
        lapCoins: -150,
      );

      expect(check.ledgerCoins, -150);
      expect(check.ok, isTrue);
    });
  });
}
