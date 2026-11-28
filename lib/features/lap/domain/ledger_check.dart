import 'lap_engine.dart';

/// The invariant that makes the ledger worth having:
///
/// ```
/// sum(pointEvents.xp   for one lap day) == laps.{dateKey}.xpEarned
/// sum(pointEvents.coins for one lap day) == laps.{dateKey}.coinsEarned
/// ```
///
/// Phase 2 made this true by construction (one transaction writes both), Phase 7
/// makes it **checkable**: the debug screen and `tool/` scripts can run this over
/// a day's ledger and shout when the two disagree — which is what a support
/// ticket ("my points vanished") needs on day one of beta.
///
/// Pure Dart, no Firestore, so it is unit-tested.
class LedgerCheck {
  const LedgerCheck({
    required this.ledgerXp,
    required this.ledgerCoins,
    required this.lapXp,
    required this.lapCoins,
    required this.rows,
  });

  final int ledgerXp;
  final int ledgerCoins;
  final int lapXp;
  final int lapCoins;

  /// Number of ledger rows seen for the day.
  final int rows;

  factory LedgerCheck.of({
    required Iterable<LapAward> awards,
    required int lapXp,
    required int lapCoins,
  }) {
    int xp = 0;
    int coins = 0;
    int count = 0;
    for (final LapAward award in awards) {
      xp += award.xp;
      coins += award.coins;
      count += 1;
    }
    return LedgerCheck(
      ledgerXp: xp,
      ledgerCoins: coins,
      lapXp: lapXp,
      lapCoins: lapCoins,
      rows: count,
    );
  }

  bool get xpMatches => ledgerXp == lapXp;

  bool get coinsMatches => ledgerCoins == lapCoins;

  bool get ok => xpMatches && coinsMatches;

  /// Human-readable diff for the debug screen / support ticket.
  String describe() {
    if (ok) return 'ok ($rows rows, $ledgerXp XP, $ledgerCoins coins)';
    return 'MISMATCH: ledger $ledgerXp/$ledgerCoins vs lap $lapXp/$lapCoins '
        '($rows rows)';
  }
}
