import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/goal/domain/goal_pack.dart';
import 'package:mindrace/features/goal/domain/goal_plan.dart';
import 'package:mindrace/features/lap/domain/lap_day.dart';

/// Every date below is a **lap date key** (`yyyyMMdd`), never a local DateTime,
/// so this file is timezone-independent (AGENT-HANDOFF §4b).
/// 2026-11-28 is a Saturday, so 2026-11-29 is a Sunday = `weeklyTestDay: 0`.

GoalPack pack({
  int planHorizonDays = 30,
  int durationDays = 180,
  String reviewStatus = 'draft',
  int weeklyTestDay = 0,
}) =>
    GoalPack.fromMap(<String, dynamic>{
      'schemaVersion': 1,
      'packId': 'police_constable',
      'version': 3,
      'reviewStatus': reviewStatus,
      'durationDays': durationDays,
      'planHorizonDays': planHorizonDays,
      'subjects': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'reasoning'},
        <String, dynamic>{'id': 'arithmetic'},
      ],
      'topics': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'reason_series', 'subject': 'reasoning',
          'name': <String, String>{'en': 'Series', 'te': 'శ్రేణి'},
          'weightPct': 15, 'indicative': true,
        },
        <String, dynamic>{
          'id': 'arith_basic', 'subject': 'arithmetic',
          'name': <String, String>{'en': 'Numbers', 'te': 'సంఖ్యలు'},
          'weightPct': 15, 'indicative': true,
        },
      ],
      'phases': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'foundation', 'months': <int>[1, 2],
          'topics': <String>['reason_series', 'arith_basic'],
        },
      ],
      'milestones': <Map<String, dynamic>>[
        <String, dynamic>{'month': 1, 'nameKey': 'phase_foundation', 'testId': 'milestone_01'},
      ],
      'rubricIds': <String>[],
      'quizPerDay': 10,
      'weeklyTestDay': weeklyTestDay,
    });

void main() {
  group('GoalPlanBuilder.build', () {
    test('a 30-day horizon from 2026-11-28 ends on 2026-12-27', () {
      final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
        pack: pack(),
        startDateKey: '20261128',
        targetDateKey: '20270601', // far away: the horizon wins
      );

      expect(reason, isNull);
      expect(plan, isNotNull);
      expect(plan!.dayCount, 30);
      expect(plan.horizonDays, 30);
      expect(plan.days.first.dateKey, '20261128');
      // 30 days from 28 Nov = 27 Dec (Nov has 30 days: 28,29,30 then Dec 1..27).
      expect(plan.days.last.dateKey, '20261227');
      expect(plan.days.first.index, 1);
      expect(plan.days.last.index, 30);
    });

    test('never plans past the exam date', () {
      final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
        pack: pack(),
        startDateKey: '20261128',
        targetDateKey: '20261212', // 15 days inclusive
      );

      expect(reason, isNull);
      // 28 Nov .. 12 Dec inclusive = 15 days, and the plan must stop there.
      expect(plan!.dayCount, 15);
      expect(plan.days.last.dateKey, '20261212');
    });

    test('a target before the start is refused, not silently flipped', () {
      final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
        pack: pack(),
        startDateKey: '20261128',
        targetDateKey: '20261120',
      );

      expect(plan, isNull);
      expect(reason, GoalPlanBuilder.reasonTargetBeforeStart);
    });

    test('invalid date keys are refused', () {
      final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
        pack: pack(),
        startDateKey: '2026-11-28', // wrong format: keys are yyyyMMdd
        targetDateKey: '20270601',
      );

      expect(plan, isNull);
      expect(reason, GoalPlanBuilder.reasonHorizonEmpty);
    });

    test('a pack with no topics is refused', () {
      final GoalPack empty = GoalPack.fromMap(<String, dynamic>{
        'packId': 'x',
        'topics': <Map<String, dynamic>>[],
      });
      final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
        pack: empty,
        startDateKey: '20261128',
        targetDateKey: '20270601',
      );

      expect(plan, isNull);
      expect(reason, GoalPlanBuilder.reasonNoTopics);
    });

    test('is deterministic: same inputs, identical plans', () {
      final (GoalPlan? a, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');
      final (GoalPlan? b, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      expect(a!.toMap(), b!.toMap());
    });

    test('marks the syllabus indicative and the content unreviewed', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      expect(plan!.indicativeSyllabus, isTrue);
      expect(plan.contentReviewed, isFalse);

      final (GoalPlan? reviewed, _) = GoalPlanBuilder.build(
        pack: pack(reviewStatus: 'reviewed'),
        startDateKey: '20261128',
        targetDateKey: '20270601',
      );
      // A reviewed pack still shows indicative weights while the syllabus is
      // unverified: the two flags are independent on purpose.
      expect(reviewed!.contentReviewed, isTrue);
      expect(reviewed.indicativeSyllabus, isTrue);
    });
  });

  group('day kinds', () {
    test('Sunday is the weekly test day when weeklyTestDay is 0', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final PlanDay sunday = plan!.dayFor('20261129')!;
      expect(sunday.kind, PlanDayKind.weeklyTest);
      expect(sunday.testId, 'week_01_test');

      final PlanDay monday = plan.dayFor('20261130')!;
      expect(monday.kind, PlanDayKind.lesson);
    });

    test('day 30 of the plan is the month-1 milestone, not a lesson', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final PlanDay last = plan!.days.last;
      expect(last.index, 30);
      expect(last.kind, PlanDayKind.milestone);
      expect(last.testId, 'milestone_01');
    });

    test('the two days before a milestone revise instead of teaching', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final PlanDay day28 = plan!.days[27];
      final PlanDay day29 = plan.days[28];
      expect(day28.kind, PlanDayKind.revision);
      expect(day29.kind, PlanDayKind.revision);
    });

    test('week and month numbers are 1-based and advance correctly', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      expect(plan!.days[0].week, 1);
      expect(plan.days[6].week, 1); // days 1..7
      expect(plan.days[7].week, 2); // day 8
      expect(plan.days[0].month, 1);
    });

    test('a lesson day draws two distinct topics', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final PlanDay lesson = plan!.dayFor('20261130')!;
      expect(lesson.topicIds, hasLength(2));
      expect(lesson.topicIds.toSet(), hasLength(2));
      expect(lesson.topicIds, everyElement(isNot(isEmpty)));
    });

    test('a test day covers every topic introduced so far', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final PlanDay test = plan!.days.last; // milestone
      expect(test.topicIds.toSet(), <String>{'reason_series', 'arith_basic'});
    });
  });

  group('progress helpers', () {
    test('dayNumberFor and progressAt use the plan, not a guess', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      expect(plan!.dayNumberFor('20261128'), 1);
      expect(plan.dayNumberFor('20261204'), 7);
      expect(plan.dayNumberFor('20270115'), 0); // outside the horizon
      expect(plan.progressAt('20261128'), closeTo(1 / 30, 0.0001));
      expect(plan.progressAt('20261227'), 1.0);
      expect(plan.progressAt('20270601'), 1.0); // clamped, never > 1
      expect(plan.progressAt('20261101'), 0.0); // before the start
    });

    test('daysToTargetAfterHorizon is honest about the gap', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      // Last plan day 2026-12-27 -> 2027-06-01.
      expect(plan!.daysToTargetAfterHorizon(), LapDay.daysBetween('20261227', '20270601'));
      expect(plan.daysToTargetAfterHorizon(), greaterThan(150));
    });

    test('dayFor returns null outside the plan instead of guessing', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      expect(plan!.dayFor('20261127'), isNull);
      expect(plan.dayFor('20261228'), isNull);
    });
  });

  group('serialisation', () {
    test('round-trips through toMap/fromMap', () {
      final (GoalPlan? plan, _) = GoalPlanBuilder.build(
        pack: pack(), startDateKey: '20261128', targetDateKey: '20270601');

      final GoalPlan copy = GoalPlan.fromMap(plan!.toMap());

      expect(copy.goalId, plan.goalId);
      expect(copy.dayCount, plan.dayCount);
      expect(copy.horizonDays, plan.horizonDays);
      expect(copy.startDateKey, '20261128');
      expect(copy.targetDateKey, '20270601');
      expect(copy.indicativeSyllabus, isTrue);
      expect(copy.contentReviewed, isFalse);
      expect(copy.days[0].dateKey, plan.days[0].dateKey);
      expect(copy.days.last.kind, PlanDayKind.milestone);
      expect(copy.days.last.testId, 'milestone_01');
    });

    test('an empty or junk map degrades to an empty plan', () {
      final GoalPlan junk = GoalPlan.fromMap(<String, dynamic>{'days': 'nope'});

      expect(junk.isEmpty, isTrue);
      expect(junk.dayCount, 0);
      expect(junk.dayNumberFor('20261128'), 0);
      expect(junk.progressAt('20261128'), 0);
    });
  });

  group('config', () {
    test('the MVP horizon matches the shipped decision', () {
      // D-V2: Month 1 only. If someone raises this, the roadmap stops being
      // honest about content that does not exist yet.
      expect(AppConfig.planHorizonDays, 30);
      expect(GoalPack.fromMap(<String, dynamic>{
        'packId': 'p',
        'durationDays': 180,
        'planHorizonDays': 30,
      }).visiblePlanDays, AppConfig.planHorizonDays);
    });
  });
}
