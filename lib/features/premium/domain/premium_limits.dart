import '../../../core/config/app_config.dart';

/// Every free-vs-premium limit in one place, as pure functions.
///
/// Three rules govern this file:
///
/// 1. **With Premium off sale, nothing is restricted.** While
///    `AppConfig.premiumEnabled` is false every limit returns the launch
///    behaviour (3 children, 20 cards), so shipping this code cannot take
///    anything away from a beta family.
/// 2. **Nothing a parent needs for safety is here.** Privacy, deletion, export,
///    leaderboard visibility and the Grand Race are never gated (spec §9).
/// 3. **A limit the rules cannot back is not enforced.** "Unlimited quiz ladders"
///    and "unlimited paid games" are *not* implemented: the day ceilings live in
///    `firestore.rules`, and lifting them from the client is exactly the coin
///    farming the ledger exists to stop. Those two become a server-issued
///    allowance in Phase 7b; until then premium buys what the client can honestly
///    deliver (children, cards per day, report depth).
class PremiumLimits {
  const PremiumLimits._();

  /// False while the paywall is not live; every gate below is then a no-op.
  ///
  /// `enforced` is a parameter (defaulting to the build flag) only so the tests
  /// can cover both worlds — nothing in the app passes it.
  static bool enforced({bool? enforced}) =>
      enforced ?? AppConfig.premiumEnabled;

  /// How many racer profiles a family may have.
  static int maxChildren({required bool premiumActive, bool? enforced}) {
    if (!PremiumLimits.enforced(enforced: enforced)) return AppConfig.maxChildren;
    return premiumActive ? AppConfig.premiumChildLimit : AppConfig.freeChildLimit;
  }

  static bool canAddChild({
    required int currentCount,
    required bool premiumActive,
    bool? enforced,
  }) =>
      currentCount <
      maxChildren(premiumActive: premiumActive, enforced: enforced);

  /// New cards the daily revision queue introduces. Due reviews are never
  /// capped — a parent must never lose a scheduled review because of a tier.
  static int newCardsPerDay({required bool premiumActive, bool? enforced}) {
    if (!PremiumLimits.enforced(enforced: enforced)) {
      return AppConfig.premiumNewCardsPerDay;
    }
    return premiumActive
        ? AppConfig.premiumNewCardsPerDay
        : AppConfig.freeNewCardsPerDay;
  }

  /// The free weekly report shows the habit (laps, streak, XP); the full one adds
  /// accuracy by subject, games and the best day. Both are read-only and neither
  /// hides anything about safety.
  static bool fullWeeklyReport({required bool premiumActive, bool? enforced}) =>
      !PremiumLimits.enforced(enforced: enforced) || premiumActive;

  /// The comparison the paywall advertises, as English values for the tests to
  /// assert against the gates above. The screen itself prints the translated
  /// labels and the same `AppConfig` numbers — this list exists so a claim like
  /// "3 children" that the code no longer honours fails a test instead of
  /// shipping.
  static List<PremiumBenefit> get benefits => <PremiumBenefit>[
        PremiumBenefit(
          id: 'children',
          freeValue: '${AppConfig.freeChildLimit} child',
          premiumValue: '${AppConfig.premiumChildLimit} children',
        ),
        PremiumBenefit(
          id: 'cards',
          freeValue: '${AppConfig.freeNewCardsPerDay} new cards/day',
          premiumValue: '${AppConfig.premiumNewCardsPerDay} new cards/day',
        ),
        const PremiumBenefit(
          id: 'report',
          freeValue: 'basic week',
          premiumValue: 'full week',
        ),
      ];
}

/// One row of the comparison table. `id` is a stable key the ARB file can map to
/// a translated label; the values are numbers so they cannot drift from the code.
class PremiumBenefit {
  const PremiumBenefit({
    required this.id,
    required this.freeValue,
    required this.premiumValue,
  });

  final String id;
  final String freeValue;
  final String premiumValue;
}
