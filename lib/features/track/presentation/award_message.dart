import '../../../l10n/generated/app_localizations.dart';
import '../../lap/domain/lap_engine.dart';

/// "… +35 XP · +30 coins" for the snackbar after a successful write.
///
/// Kept out of the widgets so the number that the child sees is always the sum
/// of what actually went into the ledger — one place to change if a future
/// phase adds a new award kind.
String awardMessage(AppLocalizations l10n, LapTransition transition) {
  int xp = 0;
  int coins = 0;
  for (final LapAward award in transition.awards) {
    xp += award.xp;
    coins += award.coins;
  }
  return l10n.awardXpCoins(xp, coins);
}
