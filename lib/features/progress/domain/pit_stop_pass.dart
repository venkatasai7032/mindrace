/// Pit Stop Pass — the streak freeze (spec §7.2: price 150 coins, hold max 2,
/// also earned free every 7-day streak).
///
/// This is the **only functional coin sink** in the game. Everything else coins
/// buy is cosmetic, so the pass is deliberately boring and bounded:
/// * 150 coins (about four good days)
/// * never hold more than 2
/// * protects **one** missed day — a two-week break is still a fresh start
class PitStopPass {
  const PitStopPass._();

  static const int priceCoins = 150;
  static const int maxHeld = 2;
  static const int freeEveryStreakDay = 7;

  static bool canBuy({required int coins, required int held}) =>
      coins >= priceCoins && held < maxHeld;

  /// Every 7th consecutive day hands over one free pass (capped at 2).
  static bool earnsFreePass(int streakDay) =>
      streakDay > 0 && streakDay % freeEveryStreakDay == 0;

  /// A pass covers exactly one missed lap day.
  static bool protectsStreak({required int held, required int missedDays}) =>
      held > 0 && missedDays == 1;

  static int capHeld(int held) => held > maxHeld ? maxHeld : held;
}
