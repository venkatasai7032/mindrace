import '../../../core/config/app_config.dart';
import '../../lap/domain/lap_day.dart';
import '../../lap/domain/lap_state.dart';

/// One day of the week, as the parent sees it.
class ReportDay {
  const ReportDay({
    required this.dateKey,
    required this.tasksDone,
    required this.tasksTotal,
    required this.quizCorrect,
    required this.quizTotal,
    required this.games,
    required this.xp,
    required this.coins,
    required this.completed,
  });

  /// A day with no lap document — the child did not open the app.
  factory ReportDay.empty(String dateKey) => ReportDay(
        dateKey: dateKey,
        tasksDone: 0,
        tasksTotal: 0,
        quizCorrect: 0,
        quizTotal: 0,
        games: 0,
        xp: 0,
        coins: 0,
        completed: false,
      );

  factory ReportDay.fromLap(LapState lap) => ReportDay(
        dateKey: lap.dateKey,
        tasksDone: lap.completedTaskIds.length,
        tasksTotal: lap.taskIds.length,
        // Accuracy only counts a *settled* ladder: before that we cannot tell
        // how many questions were asked, only how many were right.
        quizCorrect: lap.quizSettled ? lap.quizCorrectCount : 0,
        quizTotal: lap.quizSettled ? AppConfig.quizLadderSize : 0,
        games: lap.gameSessions,
        xp: lap.xpEarned,
        coins: lap.coinsEarned,
        completed: lap.status == LapStatus.complete,
      );

  final String dateKey;
  final int tasksDone;
  final int tasksTotal;
  final int quizCorrect;

  /// Questions in finished ladders (`AppConfig.quizLadderSize` per settled
  /// ladder); 0 when the ladder was not finished. Accuracy is
  /// `quizCorrect / quizTotal`.
  final int quizTotal;
  final int games;
  final int xp;
  final int coins;
  final bool completed;

  bool get active => tasksDone > 0 || quizTotal > 0 || games > 0;

  /// `20261128` → `28` — the only bit a bar chart needs.
  String get dayOfMonth => dateKey.length == 8 ? dateKey.substring(6) : dateKey;

  @override
  String toString() => 'ReportDay($dateKey, $tasksDone/$tasksTotal, xp $xp)';
}

/// Seven days of laps, aggregated. Pure — built from lap documents only, so it
/// can be unit-tested without Firestore and printed in a test without a screen.
///
/// This is the *parent's* view: proof of the habit, not surveillance. It says
/// "5 of 7 days", never "the child was on the phone at 19:42".
class WeeklyReport {
  const WeeklyReport(this.days);

  factory WeeklyReport.empty() => const WeeklyReport(<ReportDay>[]);

  /// [laps] is keyed by `dateKey`; missing days become empty days, in order.
  factory WeeklyReport.fromLaps({
    required List<String> dateKeys,
    required Map<String, LapState?> laps,
  }) {
    return WeeklyReport(<ReportDay>[
      for (final String key in dateKeys)
        laps[key] == null ? ReportDay.empty(key) : ReportDay.fromLap(laps[key]!),
    ]);
  }

  /// Oldest first, so a bar chart is read left to right.
  final List<ReportDay> days;

  bool get isEmpty => days.isEmpty;

  int get activeDays => days.where((ReportDay d) => d.active).length;

  int get lapsCompleted => days.where((ReportDay d) => d.completed).length;

  int get totalXp => days.fold<int>(0, (int sum, ReportDay d) => sum + d.xp);

  int get totalCoins => days.fold<int>(0, (int sum, ReportDay d) => sum + d.coins);

  int get quizCorrect =>
      days.fold<int>(0, (int sum, ReportDay d) => sum + d.quizCorrect);

  int get quizTotal => days.fold<int>(0, (int sum, ReportDay d) => sum + d.quizTotal);

  int get gamesPlayed => days.fold<int>(0, (int sum, ReportDay d) => sum + d.games);

  /// 0.0–1.0. Zero questions asked means zero, not NaN.
  double get quizAccuracy => quizTotal == 0 ? 0 : quizCorrect / quizTotal;

  /// The best day, for the "your best day was Thursday" line. Ties go to the
  /// most recent day.
  ReportDay? get bestDay {
    ReportDay? best;
    for (final ReportDay day in days) {
      if (best == null || day.xp >= best.xp) best = day;
    }
    return (best == null || best.xp == 0) ? null : best;
  }

  /// The tallest bar is 100% — a chart with a fixed scale lies when the week is
  /// quiet, so the scale is the week's own best day.
  int get chartMax => days.fold<int>(1, (int max, ReportDay d) => d.xp > max ? d.xp : max);

  /// The `dateKey`s for the [count] days ending today (inclusive), oldest first.
  ///
  /// Day arithmetic goes through [LapDay] on purpose. With a **local**
  /// `DateTime(year, month, day)` the result follows the *device's* calendar, so
  /// a phone set to, say, UTC−8 gets yesterday's keys — and `day - i` also
  /// re-implements month rollover by hand (`day 2 - 6` = the 28th of the
  /// previous month is not what a builder means). [LapDay.addDays] is the one
  /// implementation the rest of the app already trusts.
  static List<String> lastDays(DateTime now, {int count = 7}) =>
      LapDay.windowEndingAt(LapDay.keyFor(now), count);
}
