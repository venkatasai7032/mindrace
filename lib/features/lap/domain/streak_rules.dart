import '../../../core/config/app_config.dart';
import 'lap_day.dart';

/// Result of applying one completed lap to the streak counters.
class StreakOutcome {
  const StreakOutcome({
    required this.current,
    required this.longest,
    required this.lastLapDateKey,
    required this.incremented,
    this.passConsumed = false,
    this.passes = 0,
  });

  /// Streak length after this lap (0 is impossible once a lap is counted).
  final int current;

  /// All-time best.
  final int longest;

  /// The lap day this streak currently ends on.
  final String? lastLapDateKey;

  /// False when the same lap day was already counted (a retried write).
  final bool incremented;

  /// True when a Pit Stop Pass was spent to cover exactly one missed day.
  final bool passConsumed;

  /// Passes still held after this lap.
  final int passes;
}

/// The streak state machine, as a pure function.
///
/// Product rules (docs/00-product-spec.md §6.2) implemented here:
/// * consecutive lap day → `current + 1`
/// * same lap day twice → no change (idempotent, safe to retry)
/// * a missed day → `current` restarts at 1
/// * `longest` never goes down
///
/// Phase 6 added Pit Stop Passes: an exact one-day miss is covered by a pass
/// instead of resetting the streak. A longer break is not — a pass is a pit
/// stop, not a time machine. The Comeback Bonus still waits for the analytics
/// read model (Phase 7).
class StreakRules {
  const StreakRules._();

  static StreakOutcome onLapCompleted({
    required int current,
    required int longest,
    required String? lastLapDateKey,
    required String lapDateKey,
    int passes = 0,
  }) {
    if (lastLapDateKey == lapDateKey) {
      return StreakOutcome(
        current: current,
        longest: longest,
        lastLapDateKey: lastLapDateKey,
        incremented: false,
        passes: passes,
      );
    }

    final bool continues =
        lastLapDateKey != null && LapDay.isNextDay(lastLapDateKey, lapDateKey);

    if (continues) {
      final int next = current + 1;
      final int longestNext = next > longest ? next : longest;
      return StreakOutcome(
        current: next,
        longest: longestNext,
        lastLapDateKey: lapDateKey,
        incremented: true,
        passes: passes,
      );
    }

    // A gap of exactly one missed day can be frozen with a Pit Stop Pass.
    final int missed = lastLapDateKey == null
        ? -1
        : LapDay.daysBetween(lastLapDateKey, lapDateKey) - 1;
    if (lastLapDateKey != null && missed == 1 && passes > 0) {
      final int next = current + 1;
      final int longestNext = next > longest ? next : longest;
      return StreakOutcome(
        current: next,
        longest: longestNext,
        lastLapDateKey: lapDateKey,
        incremented: true,
        passConsumed: true,
        passes: passes - 1,
      );
    }

    return StreakOutcome(
      current: 1,
      longest: longest > 0 ? longest : 1,
      lastLapDateKey: lapDateKey,
      incremented: true,
      passes: passes,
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
