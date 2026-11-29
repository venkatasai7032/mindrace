import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/goal/domain/goal_pack.dart';

/// Hand-written fixtures, mirroring `assets/content/goals/police_constable`.
/// Numbers are asserted against the validator's rules, not against the app.
Map<String, dynamic> _packJson({
  int planHorizonDays = 30,
  int durationDays = 180,
  String reviewStatus = 'draft',
  List<Map<String, dynamic>>? topics,
}) =>
    <String, dynamic>{
      'schemaVersion': 1,
      'packId': 'police_constable',
      'version': 3,
      'reviewStatus': reviewStatus,
      'defaultLang': 'te',
      'durationDays': durationDays,
      'planHorizonDays': planHorizonDays,
      'subjects': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'reasoning'},
        <String, dynamic>{'id': 'arithmetic'},
      ],
      'topics': topics ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'reason_series',
              'subject': 'reasoning',
              'name': <String, String>{'en': 'Series', 'te': 'శ్రేణి'},
              'weightPct': 15,
              'indicative': true,
              'placementBucket': 1,
            },
            <String, dynamic>{
              'id': 'arith_basic',
              'subject': 'arithmetic',
              'name': <String, String>{'en': 'Numbers', 'te': 'సంఖ్యలు'},
              'weightPct': 15,
              'indicative': true,
              'placementBucket': 1,
            },
          ],
      'phases': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'foundation',
          'months': <int>[1, 2],
          'topics': <String>['reason_series', 'arith_basic'],
        },
      ],
      'milestones': <Map<String, dynamic>>[
        <String, dynamic>{'month': 1, 'nameKey': 'phase_foundation', 'testId': 'milestone_01'},
      ],
      'rubricIds': <String>['rb_reasoning_why'],
      'quizPerDay': 10,
      'weeklyTestDay': 0,
    };

void main() {
  group('GoalPack parsing', () {
    test('parses the shipped shape', () {
      final GoalPack pack = GoalPack.fromMap(_packJson());

      expect(pack.packId, 'police_constable');
      expect(pack.version, 3);
      expect(pack.isDraft, isTrue);
      expect(pack.defaultLang, 'te');
      expect(pack.topics, hasLength(2));
      expect(pack.quizPerDay, 10);
      expect(pack.topics.first.weightPct, 15);
      expect(pack.topics.first.indicative, isTrue);
    });

    test('a missing reviewStatus defaults to draft, never to reviewed', () {
      final Map<String, dynamic> raw = _packJson()..remove('reviewStatus');
      final GoalPack pack = GoalPack.fromMap(raw);

      // Defaulting to "reviewed" would let unreviewed content reach a child.
      expect(pack.reviewStatus, 'draft');
      expect(pack.isDraft, isTrue);
    });

    test('visiblePlanDays is the SHORTER of horizon and duration', () {
      expect(GoalPack.fromMap(_packJson(planHorizonDays: 30, durationDays: 180)).visiblePlanDays, 30);
      expect(GoalPack.fromMap(_packJson(planHorizonDays: 90, durationDays: 60)).visiblePlanDays, 60);
    });

    test('junk values degrade instead of throwing', () {
      final GoalPack pack = GoalPack.fromMap(<String, dynamic>{
        'packId': 7,
        'topics': 'not a list',
        'durationDays': null,
      });

      expect(pack.packId, '');
      expect(pack.topics, isEmpty);
      expect(pack.durationDays, 30); // fallback
      expect(pack.isDraft, isTrue);
    });

    test('topicsForMonth expands __all__ to every topic', () {
      final GoalPack pack = GoalPack.fromMap(_packJson(
        topics: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 't1', 'subject': 'reasoning',
            'name': <String, String>{'en': 'A', 'te': 'అ'}, 'weightPct': 50, 'indicative': true,
          },
        ],
      )..['phases'] = <Map<String, dynamic>>[
          <String, dynamic>{'id': 'practice', 'months': <int>[1, 1], 'topics': <String>['__all__']},
        ]);

      expect(pack.topicsForMonth(1).map((GoalTopic t) => t.id), <String>['t1']);
      expect(pack.topicsForMonth(9), isEmpty); // no phase covers month 9
    });
  });

  group('GoalCatalogue', () {
    Map<String, dynamic> index() => <String, dynamic>{
          'schemaVersion': 1,
          'goals': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'police_constable',
              'name': <String, String>{'en': 'Police Constable', 'te': 'పోలీస్'},
              'blurb': <String, String>{'en': 'Reasoning and maths', 'te': 'రీజనింగ్'},
              'state': 'active',
              'minDays': 30,
              'packVersion': 3,
              'syllabusVerifiedOn': '',
            },
            <String, dynamic>{
              'id': 'group2',
              'name': <String, String>{'en': 'Group II', 'te': 'గ్రూప్ II'},
              'state': 'coming_soon',
              'minDays': 60,
              'expectedBy': '2027-Q1',
            },
            <String, dynamic>{
              'id': 'old_goal',
              'name': <String, String>{'en': 'Old', 'te': 'పాత'},
              'state': 'retired',
              'minDays': 30,
            },
          ],
        };

    test('splits selectable from coming-soon and hides retired', () {
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(index());

      expect(catalogue.goals, hasLength(3));
      expect(catalogue.selectable.map((GoalSummary g) => g.id), <String>['police_constable']);
      expect(catalogue.comingSoon.map((GoalSummary g) => g.id), <String>['group2']);
      expect(catalogue.byId('old_goal')!.isSelectable, isFalse);
      expect(catalogue.byId('old_goal')!.isComingSoon, isFalse);
    });

    test('an empty syllabusVerifiedOn means NOT verified', () {
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(index());

      // This drives the "weights are indicative" banner. A truthy empty string
      // would silently hide the disclaimer from a parent.
      expect(catalogue.byId('police_constable')!.isSyllabusVerified, isFalse);
      expect(catalogue.byId('group2')!.isSyllabusVerified, isFalse);
    });

    test('a verified date is recognised', () {
      final Map<String, dynamic> raw = index();
      (raw['goals'] as List<dynamic>).first['syllabusVerifiedOn'] = '2026-11-20';
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(raw);

      expect(catalogue.byId('police_constable')!.isSyllabusVerified, isTrue);
    });

    test('selectable: false holds a valid pack back without deleting it', () {
      // Pack 2 is active but must not be offered: its shared bank is not merged
      // at runtime, so 3 of 4 topics would be empty. The flag lives in
      // index.json, so lifting it is a content edit.
      final Map<String, dynamic> raw = index();
      final List<dynamic> goals = raw['goals'] as List<dynamic>;
      (goals[0] as Map<String, dynamic>)['selectable'] = false;
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(raw);

      // Not offered...
      expect(catalogue.selectable.map((GoalSummary g) => g.id), isEmpty);
      // ...and not advertised as "coming soon" either: it is waiting on us, not
      // on a date, and a coming-soon badge would be a promise we cannot date.
      expect(catalogue.comingSoon, isEmpty);
      expect(catalogue.heldBack.map((GoalSummary g) => g.id), <String>['police_constable']);
      expect(catalogue.byId('police_constable')!.isSelectable, isFalse);
    });

    test('a missing selectable flag means selectable (backwards compatible)', () {
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(index());

      expect(catalogue.byId('police_constable')!.selectable, isTrue);
      expect(catalogue.heldBack, isEmpty);
    });

    test('names switch language and fall back to English', () {
      final GoalCatalogue catalogue = GoalCatalogue.fromMap(index());
      final GoalSummary goal = catalogue.byId('police_constable')!;

      expect(goal.name('te'), 'పోలీస్');
      expect(goal.name('en'), 'Police Constable');
      expect(goal.name('hi'), 'Police Constable');
    });
  });
}
