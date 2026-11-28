import '../../../core/config/app_config.dart';

/// Day arithmetic for a MindRace **lap day**.
///
/// Product rule (docs/00-product-spec.md §6): a study day ends at **04:00 IST**,
/// so a 12:30 am session still belongs to "yesterday". Students study late; the
/// app should not punish them for it.
///
/// IST is UTC+05:30 all year (India has no daylight saving), which makes this
/// two constant durations and one calendar read:
///
/// ```text
/// wall-clock IST = utc + 05:30
/// lap clock      = wall-clock IST − 04:00      ← its calendar date IS the dateKey
/// ```
///
/// Everything in this file is **pure Dart** — no Firebase, no Flutter — so the
/// rules can be unit-tested on a laptop without an emulator or a device.
class LapDay {
  const LapDay._();

  /// India Standard Time offset. Never changes (no DST).
  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// One source of truth: `AppConfig.dayBoundaryHourIst` (04:00).
  static const int boundaryHour = AppConfig.dayBoundaryHourIst;

  // ------------------------------------------------------------------ clocks

  /// The instant shifted onto the lap clock.
  ///
  /// The returned [DateTime] is flagged UTC, but its `year/month/day` are the
  /// **IST wall-clock date after the 04:00 shift** — i.e. exactly the day the
  /// lap belongs to. Only compare its calendar fields, never its offset.
  static DateTime lapClock(DateTime now) {
    final DateTime ist = now.toUtc().add(istOffset);
    return ist.subtract(const Duration(hours: boundaryHour));
  }

  /// `dateKey` for "now", e.g. `20261128`. This is what goes into document IDs.
  static String keyFor(DateTime now) => keyOfDate(lapClock(now));

  /// `dateKey` for a calendar date (year/month/day only).
  static String keyOfDate(DateTime date) =>
      '${date.year}${_pad2(date.month)}${_pad2(date.day)}';

  // ---------------------------------------------------------------- parsing

  static bool isValidKey(String key) =>
      key.length == 8 && int.tryParse(key) != null;

  /// Midnight UTC of the calendar day a key refers to. Used only for day maths,
  /// so the flag (UTC) is deliberate: `difference` then counts whole days.
  static DateTime dateOfKey(String key) {
    if (!isValidKey(key)) {
      throw ArgumentError.value(key, 'key', 'Expected a yyyyMMdd date key');
    }
    return DateTime.utc(
      int.parse(key.substring(0, 4)),
      int.parse(key.substring(4, 6)),
      int.parse(key.substring(6, 8)),
    );
  }

  static String addDays(String key, int days) =>
      keyOfDate(dateOfKey(key).add(Duration(days: days)));

  /// True when [later] is exactly the day after [earlier] (streak continues).
  static bool isNextDay(String earlier, String later) =>
      daysBetween(earlier, later) == 1;

  static int daysBetween(String earlier, String later) =>
      dateOfKey(later).difference(dateOfKey(earlier)).inDays;

  // -------------------------------------------------------------- boundary

  /// How long until the next lap day starts (the next 04:00 IST).
  ///
  /// Used by a timer so a phone left open overnight flips to the new lap
  /// instead of showing yesterday's completed card forever.
  static Duration untilNextLap(DateTime now) {
    final DateTime ist = now.toUtc().add(istOffset);
    DateTime boundary = DateTime.utc(ist.year, ist.month, ist.day, boundaryHour);
    if (!boundary.isAfter(ist)) {
      boundary = boundary.add(const Duration(days: 1));
    }
    return boundary.difference(ist);
  }

  /// The `count` consecutive keys that end at [lastKey] (newest last).
  ///
  /// With `lastKey = 20261128` and `count = 3` you get
  /// `[20261126, 20261127, 20261128]` — the filled dots on the week strip.
  static List<String> windowEndingAt(String lastKey, int count) {
    if (count <= 0) return const <String>[];
    return <String>[
      for (int i = count - 1; i >= 0; i--) addDays(lastKey, -i),
    ];
  }

  static String _pad2(int value) => value < 10 ? '0$value' : '$value';
}
