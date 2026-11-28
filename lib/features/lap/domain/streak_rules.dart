import '../../../core/config/app_config.dart';
import 'lap_day.dart';

/// Result of applying one completed lap to the streak counters.
class StreakOutcome {
  const StreakOutcome({
    required this.current,
    required this.longest,
    required this.lastLapDateKey,
    required this.incremented,
  });

  /// Streak length after this lap (0 is impossible once a lap is counted).
  final int current;

  /// All-time best.
  final int longest;

  /// The lap day this streak currently ends on.
  final String? lastLapDateKey;

  /// False when the same lap day was already counted (a retried write).
  final bool incremented;
}

/// The streak state machine, as a pure function.
///
/// Product rules (docs/00-product-spec.md §6.2) implemented here:
/// * consecutive lap day → `current + 1`
/// * same lap day twice → no change (idempotent, safe to retry)
/// * a missed day → `current` restarts at 1
/// * `longest` never goes down
///
/// **Not** implemented in Phase 2 (deliberately, documented in the phase doc):
/// Pit Stop Passes (streak freeze) and the Comeback Bonus. Both need the coin
/// shop (Phase 6) and the "yesterday's XP" read model, so they land there.
class StreakRules {
  const StreakRules._();

  static StreakOutcome onLapCompleted({
    required int current,
    required int longest,
    required String? lastLapDateKey,
    required String lapDateKey,
  }) {
    if (lastLapDateKey == lapDateKey) {
      return StreakOutcome(
        current: current,
        longest: longest,
        lastLapDateKey: lastLapDateKey,
        incremented: false,
      );
    }

    final bool continues =
        lastLapDateKey != null && LapDay.isNextDay(lastLapDateKey, lapDateKey);
    final int next = continues ? current + 1 : 1;
    final int longestNext = next > longest ? next : longest;

    return StreakOutcome(
      current: next,
      longest: longestNext,
      lastLapDateKey: lapDateKey,
      incremented: true,
    );
  }

  /// Streak bonus from the earn table: `+5 XP × min(streak, 7)`.
  ///
  /// Capped at 7 days on purpose — a 100-day streak should feel great, not pay
  /// 500 XP a day and break the economy.
  static int bonusXp(int streakDay) {
    if (streakDay <= 0) return 0;
    final int capped = streakDay > AppConfig.streakBonusMaxDays
        ? AppConfig.streakBonusMaxDays
        : streakDay;
    return AppConfig.streakBonusXpPerDay * capped;
  }
}
