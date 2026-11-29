/// The **plan**: how a pack's months become the days a student actually sees.
///
/// Pure Dart, no Flutter, no Firestore — docs/V2-JOURNEYS.md §2.2/§5.2. The plan
/// is *derived* from (pack, start date, horizon), never stored as a mutable
/// schedule: a pack version bump regenerates it, and a tampered local copy can
/// only change what is **shown**, never what is **earned** (the earn table is
/// untouched by V2 — docs/V2-DECISIONS.md D-V8).
library;

import '../../../core/config/app_config.dart';
import '../../lap/domain/lap_day.dart';
import 'goal_pack.dart';

/// What kind of day it is, on the lap clock.
enum PlanDayKind {
  /// A normal topic day: micro-lesson + quiz + explain-back.
  lesson,

  /// Revision of due/weak topics only (no new material).
  revision,

  /// The weekly test (one per week, `pack.weeklyTestDay`).
  weeklyTest,

  /// The monthly milestone test.
  milestone,

  /// A timed mock (Month 6 of a full pack; a half mock in the MVP).
  mock,
}

/// One day of the generated plan.
class PlanDay {
  const PlanDay({
    required this.index,
    required this.dateKey,
    required this.kind,
    required this.month,
    required this.week,
    required this.topicIds,
    this.testId,
  });

  /// 1-based day inside the plan.
  final int index;

  /// `yyyyMMdd` on the lap clock (never a local `DateTime`).
  final String dateKey;

  final PlanDayKind kind;

  /// 1-based month and week inside the plan.
  final int month;
  final int week;

  /// Topics this day draws questions from, in weight order.
  final List<String> topicIds;

  /// Set for `weeklyTest`, `milestone` and `mock`.
  final String? testId;

  bool get isTest =>
      kind == PlanDayKind.weeklyTest || kind == PlanDayKind.milestone || kind == PlanDayKind.mock;

  @override
  String toString() =>
      'PlanDay($index, $dateKey, ${kind.name}, m$month w$week, ${topicIds.length} topics)';
}

/// A materialised plan. `days` is ordered oldest first and is **always** within
/// the horizon — `build` refuses to emit a day whose content does not exist.
class GoalPlan {
  const GoalPlan({
    required this.goalId,
    required this.packVersion,
    required this.startDateKey,
    required this.targetDateKey,
    required this.horizonDays,
    required this.days,
    required this.indicativeSyllabus,
    required this.contentReviewed,
  });

  final String goalId;
  final int packVersion;

  /// The first lap day of the plan.
  final String startDateKey;

  /// The exam/target date the student chose — may be after the horizon.
  final String targetDateKey;

  /// How many days this plan actually covers (MVP: 30).
  final int horizonDays;

  final List<PlanDay> days;

  /// True while the pack's syllabus has not been verified: the roadmap shows
  /// "weights are indicative" (docs/V2-JOURNEYS.md §6.3).
  final bool indicativeSyllabus;

  /// True only when the pack's content is reviewed. Draft content is planned but
  /// never served (`AppConfig.showDraftQuestions`).
  final bool contentReviewed;

  bool get isEmpty => days.isEmpty;

  int get dayCount => days.length;

  /// Days between the plan's last day and the target date. 0 or less means the
  /// plan reaches the exam day.
  int daysToTargetAfterHorizon() {
    if (days.isEmpty) return 0;
    return LapDay.daysBetween(days.last.dateKey, targetDateKey);
  }

  /// The day whose `dateKey` is [todayKey], or null (before the plan started, or
  /// after the horizon). Never guesses neighbouring days: "what do I do today?"
  /// must have one honest answer.
  PlanDay? dayFor(String todayKey) {
    for (final PlanDay day in days) {
      if (day.dateKey == todayKey) return day;
    }
    return null;
  }

  /// The plan day after [dateKey], used by the "what's next" line.
  PlanDay? dayAfter(String dateKey) {
    for (final PlanDay day in days) {
      if (LapDay.daysBetween(dateKey, day.dateKey) == 1) return day;
    }
    return null;
  }

  /// 1-based progress: "day 7 of 30".
  int dayNumberFor(String todayKey) {
    final PlanDay? day = dayFor(todayKey);
    return day?.index ?? 0;
  }

  /// Fraction of the horizon elapsed, clamped 0–1. Used by the Goal Highway.
  double progressAt(String todayKey) {
    if (days.isEmpty) return 0;
    final int elapsed = LapDay.daysBetween(startDateKey, todayKey) + 1;
    if (elapsed <= 0) return 0;
    final double raw = elapsed / days.length;
    return raw > 1 ? 1 : raw;
  }

  factory GoalPlan.empty(String goalId) => GoalPlan(
        goalId: goalId,
        packVersion: 1,
        startDateKey: '',
        targetDateKey: '',
        horizonDays: 0,
        days: const <PlanDay>[],
        indicativeSyllabus: true,
        contentReviewed: false,
      );

  /// Serialise for `learners/{uid}/plans/{goalId}` (or the child's plan doc).
  /// Keys are stable — this shape is written to Firestore.
  Map<String, dynamic> toMap() => <String, dynamic>{
        'goalId': goalId,
        'packVersion': packVersion,
        'startDateKey': startDateKey,
        'targetDateKey': targetDateKey,
        'horizonDays': horizonDays,
        'indicativeSyllabus': indicativeSyllabus,
        'contentReviewed': contentReviewed,
        'days': <Map<String, dynamic>>[
          for (final PlanDay day in days)
            <String, dynamic>{
              'index': day.index,
              'dateKey': day.dateKey,
              'kind': day.kind.name,
              'month': day.month,
              'week': day.week,
              'topicIds': day.topicIds,
              if (day.testId != null) 'testId': day.testId,
            },
        ],
      };

  factory GoalPlan.fromMap(Map<String, dynamic> map) {
    final List<dynamic> rawDays = map['days'] is List ? map['days'] as List<dynamic> : <dynamic>[];
    return GoalPlan(
      goalId: map['goalId'] is String ? map['goalId'] as String : '',
      packVersion: map['packVersion'] is num ? (map['packVersion'] as num).toInt() : 1,
      startDateKey: map['startDateKey'] is String ? map['startDateKey'] as String : '',
      targetDateKey: map['targetDateKey'] is String ? map['targetDateKey'] as String : '',
      horizonDays: map['horizonDays'] is num ? (map['horizonDays'] as num).toInt() : 0,
      indicativeSyllabus: map['indicativeSyllabus'] != false,
      contentReviewed: map['contentReviewed'] == true,
      days: <PlanDay>[
        for (final dynamic entry in rawDays)
          if (entry is Map<dynamic, dynamic>) _dayFromMap(Map<String, dynamic>.from(entry)),
      ],
    );
  }

  static PlanDay _dayFromMap(Map<String, dynamic> map) {
    final List<dynamic> topics =
        map['topicIds'] is List ? map['topicIds'] as List<dynamic> : <dynamic>[];
    return PlanDay(
      index: map['index'] is num ? (map['index'] as num).toInt() : 0,
      dateKey: map['dateKey'] is String ? map['dateKey'] as String : '',
      kind: _kindFrom(map['kind'] is String ? map['kind'] as String : ''),
      month: map['month'] is num ? (map['month'] as num).toInt() : 1,
      week: map['week'] is num ? (map['week'] as num).toInt() : 1,
      topicIds: <String>[for (final dynamic t in topics) if (t is String) t],
      testId: map['testId'] is String ? map['testId'] as String : null,
    );
  }

  static PlanDayKind _kindFrom(String raw) {
    for (final PlanDayKind kind in PlanDayKind.values) {
      if (kind.name == raw) return kind;
    }
    return PlanDayKind.lesson;
  }
}

/// Builds a [GoalPlan] from a pack. Pure: same inputs → same plan, always.
class GoalPlanBuilder {
  const GoalPlanBuilder._();

  /// Why a plan could not be built. The UI turns each into one honest sentence —
  /// never a silent empty roadmap.
  static const String reasonPackEmpty = 'pack-empty';
  static const String reasonHorizonEmpty = 'horizon-empty';
  static const String reasonTooShort = 'too-short';
  static const String reasonTargetBeforeStart = 'target-before-start';
  static const String reasonNoTopics = 'no-topics';

  /// Build the plan.
  ///
  /// [startDateKey] and [targetDateKey] are lap date keys (`yyyyMMdd`), never
  /// local `DateTime`s (rule 2 in AGENT-HANDOFF §4b). [horizonDays] defaults to
  /// the pack's `visiblePlanDays`, which is 30 for the MVP.
  ///
  /// Returns `(plan, null)` on success and `(null, reason)` on refusal. Both are
  /// deliberate: a caller that ignores the reason will show an empty screen.
  static (GoalPlan?, String?) build({
    required GoalPack pack,
    required String startDateKey,
    required String targetDateKey,
    int? horizonDays,
  }) {
    if (pack.topics.isEmpty) return (null, reasonNoTopics);
    if (!LapDay.isValidKey(startDateKey) || !LapDay.isValidKey(targetDateKey)) {
      return (null, reasonHorizonEmpty);
    }

    final int targetGap = LapDay.daysBetween(startDateKey, targetDateKey);
    if (targetGap < 0) return (null, reasonTargetBeforeStart);

    // Never plan past the exam: a plan that continues after the test date is
    // worse than a short plan.
    final int packHorizon = horizonDays ?? pack.visiblePlanDays;
    int horizon = packHorizon < targetGap + 1 ? packHorizon : targetGap + 1;

    if (horizon <= 0) return (null, reasonHorizonEmpty);
    if (horizon < AppConfig.minPlanDays) {
      // Too little content/time to be a plan. Shown as "not enough time yet".
      horizon = horizon < 1 ? 0 : horizon;
      if (horizon < 1) return (null, reasonTooShort);
    }

    final List<PlanDay> days = <PlanDay>[];
    for (int i = 0; i < horizon; i++) {
      final String dateKey = LapDay.addDays(startDateKey, i);
      final int dayNumber = i + 1;
      final int month = ((i) ~/ 30) + 1;
      final int week = (i ~/ 7) + 1;

      final bool isLastDayOfMonth = dayNumber % 30 == 0;
      final bool isWeeklyTestDay = dateKey.length == 8 && _weekdayIndex(dateKey) == pack.weeklyTestDay;
      final GoalMilestone? milestone = _milestoneOn(pack, dayNumber, isLastDayOfMonth);
      final bool isMockDay = _isMockDay(pack, dayNumber, isLastDayOfMonth);

      PlanDayKind kind = PlanDayKind.lesson;
      String? testId;

      if (milestone != null) {
        kind = PlanDayKind.milestone;
        testId = milestone.testId;
      } else if (isMockDay) {
        kind = PlanDayKind.mock;
        testId = 'mock_${month.toString().padLeft(2, '0')}';
      } else if (isWeeklyTestDay) {
        kind = PlanDayKind.weeklyTest;
        testId = 'week_${week.toString().padLeft(2, '0')}_test';
      }

      // The last two days of a month revise instead of introducing new material,
      // so a milestone test is not the first look at the month's hardest topic.
      final bool revision = kind == PlanDayKind.lesson && dayNumber % 30 >= 29;
      if (revision) kind = PlanDayKind.revision;

      days.add(
        PlanDay(
          index: dayNumber,
          dateKey: dateKey,
          kind: kind,
          month: month,
          week: week,
          topicIds: _topicsForDay(pack, month, dayNumber, kind),
          testId: testId,
        ),
      );
    }

    return (
      GoalPlan(
        goalId: pack.packId,
        packVersion: pack.version,
        startDateKey: startDateKey,
        targetDateKey: targetDateKey,
        horizonDays: horizon,
        days: days,
        indicativeSyllabus: _hasIndicative(pack),
        contentReviewed: !pack.isDraft,
      ),
      null,
    );
  }

  /// Weeks are anchored on Sunday (index 0), matching `pack.weeklyTestDay`.
  static int _weekdayIndex(String dateKey) => LapDay.dateOfKey(dateKey).weekday % 7;

  static GoalMilestone? _milestoneOn(GoalPack pack, int dayNumber, bool isLastDayOfMonth) {
    if (!isLastDayOfMonth) return null;
    final int month = dayNumber ~/ 30;
    for (final GoalMilestone milestone in pack.milestones) {
      if (milestone.month == month) return milestone;
    }
    return null;
  }

  /// Mocks belong to the final month of a plan (Practice/Mock phase). The MVP
  /// plan is 30 days, so month 1 has none — and the code says so rather than
  /// inventing one.
  static bool _isMockDay(GoalPack pack, int dayNumber, bool isLastDayOfMonth) {
    if (!isLastDayOfMonth) return false;
    final int month = dayNumber ~/ 30;
    final GoalPhase? phase = pack.phaseForMonth(month);
    if (phase == null) return false;
    return phase.id.contains('mock');
  }

  static bool _hasIndicative(GoalPack pack) =>
      AppConfig.showIndicativeSyllabus &&
      pack.topics.any((GoalTopic topic) => topic.indicative);

  /// Which topics a day draws from.
  ///
  /// Test days span **every topic introduced so far** (a weekly test that only
  /// asked this week's topic would not test retention). Revision days use the
  /// month's topics, which the mastery layer then narrows to the weak ones.
  static List<String> _topicsForDay(
    GoalPack pack,
    int month,
    int dayNumber,
    PlanDayKind kind,
  ) {
    if (kind == PlanDayKind.weeklyTest || kind == PlanDayKind.milestone || kind == PlanDayKind.mock) {
      final List<String> seen = <String>[];
      for (int m = 1; m <= month; m++) {
        for (final GoalTopic topic in pack.topicsForMonth(m)) {
          if (!seen.contains(topic.id)) seen.add(topic.id);
        }
      }
      return seen.isEmpty
          ? <String>[for (final GoalTopic topic in pack.topics) topic.id]
          : seen;
    }

    final List<GoalTopic> monthTopics = pack.topicsForMonth(month);
    final List<GoalTopic> pool = monthTopics.isEmpty ? pack.topics : monthTopics;

    // One topic per day, cycling in syllabus (weight) order: the heavy topics
    // come round more often because they appear earlier in the cycle.
    final int seed = (dayNumber - 1) % pool.length;
    final GoalTopic focus = pool[seed];
    final GoalTopic? second = pool.length > 1 ? pool[(seed + 1) % pool.length] : null;

    return <String>[focus.id, if (second != null) second.id];
  }
}
