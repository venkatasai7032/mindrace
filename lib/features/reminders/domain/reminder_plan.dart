/// When the next reminder should fire — pure, and timezone-proof.
///
/// The whole point of this file is that it never touches a local `DateTime`. The
/// device may be in any timezone; the learner's day boundary is 04:00 IST
/// (`LapDay`), and a reminder at "07:30" means 07:30 **IST**, not 07:30 wherever
/// the phone happens to be. A child travelling to Dubai must not get a 10:00
/// nudge, and a phone whose clock is set to UTC must not get one at 02:00.
library;

/// One scheduled notification: a UTC instant plus the reason it exists.
class ReminderSlot {
  const ReminderSlot({
    required this.atUtc,
    required this.kind,
    required this.id,
  });

  /// The instant to fire, in UTC. Everything here is UTC; nothing is local.
  final DateTime atUtc;

  /// `morning` — the daily nudge. `lastCall` — one component left, 20:30 IST.
  final String kind;

  /// Stable id so re-scheduling REPLACES the previous slot instead of stacking a
  /// second notification for the same day.
  final int id;

  static const String kindMorning = 'morning';
  static const String kindLastCall = 'lastCall';

  /// Two fixed ids: Android keeps at most one pending per id, which is exactly
  /// what "one nudge per day" means.
  static const int idMorning = 1001;
  static const int idLastCall = 1002;
}

class ReminderPlan {
  const ReminderPlan._();

  static const Duration ist = Duration(hours: 5, minutes: 30);

  /// 07:30 IST.
  static const int morningMinuteOfDay = 7 * 60 + 30;

  /// 20:30 IST — only when one component is left (00-product-spec §5).
  static const int lastCallMinuteOfDay = 20 * 60 + 30;

  /// The next [minuteOfDay] IST strictly after [nowUtc].
  ///
  /// Hand-checked examples (all UTC in, UTC out; `TZ` cannot affect them):
  ///   now 2026-11-29T00:00:00Z (05:30 IST) -> 2026-11-29T02:00:00Z (07:30 IST)
  ///   now 2026-11-29T02:00:00Z (07:30 IST) -> 2026-11-30T02:00:00Z  (strictly after)
  ///   now 2026-11-29T02:30:00Z (08:00 IST) -> 2026-11-30T02:00:00Z
  ///   now 2026-11-29T18:00:00Z (23:30 IST) -> 2026-11-30T02:00:00Z
  static DateTime nextAtIst(DateTime nowUtc, int minuteOfDay) {
    final DateTime now = nowUtc.toUtc();
    final DateTime istNow = now.add(ist);
    // Build the Ist wall-clock date at minuteOfDay, then subtract the offset to
    // get back to a real instant. DateTime.utc here is a CALENDAR, not a clock.
    final DateTime istDate = DateTime.utc(
      istNow.year,
      istNow.month,
      istNow.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );
    DateTime candidate = istDate.subtract(ist);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  /// The morning slot, always next-day-or-today.
  static ReminderSlot morning(DateTime nowUtc) => ReminderSlot(
        atUtc: nextAtIst(nowUtc, morningMinuteOfDay),
        kind: ReminderSlot.kindMorning,
        id: ReminderSlot.idMorning,
      );

  /// The 20:30 nudge, and **only** when exactly one component is left.
  ///
  /// Returns null otherwise — a "last call" that fires after the lap is done is
  /// the kind of notification that teaches a child to ignore all of them.
  static ReminderSlot? lastCall({
    required DateTime nowUtc,
    required int componentsLeft,
    required bool lapDone,
  }) {
    if (lapDone || componentsLeft != 1) return null;
    final DateTime at = nextAtIst(nowUtc, lastCallMinuteOfDay);
    // 20:30 IST is inside the same lap day as the morning before it; if that day
    // has already rolled over, the nudge would be for a lap that no longer
    // exists, so skip it.
    if (istDayKey(at) != istDayKey(nowUtc)) return null;
    return ReminderSlot(
      atUtc: at,
      kind: ReminderSlot.kindLastCall,
      id: ReminderSlot.idLastCall,
    );
  }

  /// `yyyyMMdd` of the IST wall date for an instant. Mirrors `LapDay.keyOfDate`
  /// without importing it, so this file stays dependency-free.
  static String istDayKey(DateTime instantUtc) {
    // NOT named `ist`: that is the static Duration above, and local shadowing would
    // make the right-hand `ist` refer to the local being declared (a compile error,
    // caught in the compile-review pass).
    final DateTime wall = instantUtc.toUtc().add(ist);
    final String m = wall.month < 10 ? '0${wall.month}' : '${wall.month}';
    final String d = wall.day < 10 ? '0${wall.day}' : '${wall.day}';
    return '${wall.year}$m$d';
  }
}
