import '../../lap/domain/lap_day.dart';

/// How the child rated a card after seeing the answer.
enum SrsRating {
  again,
  good,
  easy;

  static SrsRating fromName(String name) {
    for (final SrsRating rating in SrsRating.values) {
      if (rating.name == name) return rating;
    }
    return SrsRating.good;
  }
}

/// One card's spaced-repetition state: `srs/{cardId}` under the child.
///
/// This is a deliberately small SM-2 variant: three buttons instead of five
/// (a 10-year-old should not have to judge "how easy was that, 3 or 4?"), a
/// 120-day ceiling so nothing disappears for a year, and `again` never makes
/// the card due *today* again — a card you got wrong comes back tomorrow.
class SrsReview {
  const SrsReview({
    required this.cardId,
    required this.dueDateKey,
    required this.intervalDays,
    required this.reps,
    required this.lapses,
    required this.ease,
  });

  final String cardId;

  /// `yyyyMMdd` of the lap day the card becomes due.
  final String dueDateKey;

  final int intervalDays;
  final int reps;
  final int lapses;

  /// 1.3 … 2.8 (SM-2's ease factor).
  final double ease;

  /// A card that has never been studied, due today.
  factory SrsReview.fresh(String cardId, String todayKey) => SrsReview(
        cardId: cardId,
        dueDateKey: todayKey,
        intervalDays: 0,
        reps: 0,
        lapses: 0,
        ease: 2.5,
      );

  bool isDue(String todayKey) => dueDateKey.compareTo(todayKey) <= 0;

  bool get isNew => reps == 0;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'cardId': cardId,
        'dueDateKey': dueDateKey,
        'intervalDays': intervalDays,
        'reps': reps,
        'lapses': lapses,
        'ease': ease,
      };

  factory SrsReview.fromMap(String cardId, Map<String, dynamic> map) {
    return SrsReview(
      cardId: cardId,
      dueDateKey: _asString(map['dueDateKey']),
      intervalDays: _asInt(map['intervalDays']),
      reps: _asInt(map['reps']),
      lapses: _asInt(map['lapses']),
      ease: _asDouble(map['ease'], 2.5),
    );
  }

  static String _asString(dynamic value) => value is String ? value : '';
  static int _asInt(dynamic value) => value is num ? value.toInt() : 0;
  static double _asDouble(dynamic value, double fallback) =>
      value is num ? value.toDouble() : fallback;
}

/// The scheduling maths, in one pure function.
class SrsScheduler {
  const SrsScheduler._();

  static const double minEase = 1.3;
  static const double maxEase = 2.8;
  static const int maxIntervalDays = 120;

  /// Apply one rating and return the next state.
  static SrsReview review({
    required SrsReview state,
    required SrsRating rating,
    required String todayKey,
  }) {
    double ease = state.ease;
    int intervalDays;
    int lapses = state.lapses;
    final int reps = state.reps + 1;

    switch (rating) {
      case SrsRating.again:
        ease = (ease - 0.2).clamp(minEase, maxEase);
        lapses += 1;
        intervalDays = 1;
      case SrsRating.good:
        intervalDays = state.intervalDays <= 0
            ? 1
            : (state.intervalDays * ease).round();
      case SrsRating.easy:
        ease = (ease + 0.15).clamp(minEase, maxEase);
        intervalDays = state.intervalDays <= 0
            ? 3
            : (state.intervalDays * ease * 1.3).round();
    }

    if (intervalDays < 1) intervalDays = 1;
    if (intervalDays > maxIntervalDays) intervalDays = maxIntervalDays;

    return SrsReview(
      cardId: state.cardId,
      dueDateKey: addDays(todayKey, intervalDays),
      intervalDays: intervalDays,
      reps: reps,
      lapses: lapses,
      ease: ease,
    );
  }

  /// `yyyyMMdd` + n days → `yyyyMMdd`.
  ///
  /// Delegates to [LapDay], which does the maths in UTC. This used to parse the
  /// key into a **local** `DateTime` and add a `Duration`: on a device with
  /// daylight saving (or any negative-of-IST offset) that shifts the date for
  /// part of the year, so a card scheduled "tomorrow" could come back today or
  /// be skipped. SRS is the one feature where a one-day error is invisible and
  /// compounds, so it shares the lap engine's calendar instead of its own.
  static String addDays(String dateKey, int days) =>
      LapDay.addDays(dateKey, days);
}
