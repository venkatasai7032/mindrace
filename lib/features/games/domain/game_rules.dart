import '../../../core/config/app_config.dart';

/// Money rules for the games, mirroring the earn table (docs/00-product-spec.md
/// §7.1 + §9): a paid game session is **15 XP / 10 coins**, and the free tier
/// gets **2 paid sessions a day** ("Games: 2 sessions/day" for free, unlimited
/// for premium — but extra sessions stay *practice*: they never pay).
///
/// Why a hard cap instead of a cooldown: a child who wants to keep playing
/// should be able to, without the economy turning into a grind loop. Practice
/// sessions still count in `laps.game.sessions`, so the parent dashboard and
/// later the leaderboard can see the real effort.
class GameRules {
  const GameRules._();

  /// Same numbers as the earn table in `AppConfig` (and in `firestore.rules`).
  static const int xpPerSession = AppConfig.gameXp;
  static const int coinsPerSession = AppConfig.gameCoins;

  /// Paid sessions per lap day on the free tier (premium flag lands in Phase 11).
  static const int maxPaidPerDay = 2;

  /// Safety valve: even a shared phone tapping "again" all evening cannot write
  /// more than this many sessions into one lap document.
  static const int maxSessionsPerDay = 12;

  /// What a session pays, given how many sessions were already paid today and
  /// whether this kind has already been paid today (one paid memory session a
  /// day is plenty — the ladder/quiz is the main earner).
  static int xpFor({required int paidToday, required bool alreadyPaidKind}) {
    if (alreadyPaidKind) return 0;
    if (paidToday >= maxPaidPerDay) return 0;
    return xpPerSession;
  }

  static int coinsFor({required int paidToday, required bool alreadyPaidKind}) {
    if (alreadyPaidKind) return 0;
    if (paidToday >= maxPaidPerDay) return 0;
    return coinsPerSession;
  }

  /// "2 of 2 paid sessions left" copy on the hub.
  static int paidSessionsLeft(int paidToday) {
    final int left = maxPaidPerDay - paidToday;
    return left < 0 ? 0 : left;
  }

  /// Money ceiling used in tests and the rules cross-check: two paid sessions.
  static const int maxXpPerDay = xpPerSession * maxPaidPerDay;
  static const int maxCoinsPerDay = coinsPerSession * maxPaidPerDay;
}
