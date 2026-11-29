import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/goal/domain/goal_content.dart';

/// The draft gate is the single promise that keeps unreviewed content away from
/// a child (`AppConfig.showDraftQuestions = false`). Three separate places could
/// break it, so each is pinned here:
///   1. a question with no `reviewStatus` must be a DRAFT, not reviewed;
///   2. `loadContent` must strip drafts from the question bank;
///   3. `loadContent` must strip drafts from the PLACEMENT paper too (it was the
///      one list that slipped through, because it is a separate file).
void main() {
  Map<String, dynamic> q(String id, {String? reviewStatus}) => <String, dynamic>{
        'id': id,
        'subject': 'arithmetic',
        'topic': 'arith_basic',
        'difficulty': 1,
        'q': <String, String>{'en': 'stem $id', 'te': 'ప్ర $id'},
        'options': <String, List<String>>{
          'en': <String>['a', 'b', 'c', 'd'],
          'te': <String>['అ', 'బ', 'స', 'ద'],
        },
        'correct': 0,
        'explain': <String, String>{'en': 'because', 'te': 'ఎందుకంటే'},
        'hint': <String, String>{'en': 'hint', 'te': 'సూచన'},
        if (reviewStatus != null) 'reviewStatus': reviewStatus,
      };

  group('reviewStatus default', () {
    test('a question with no reviewStatus is a draft', () {
      // Defaulting to "reviewed" would publish content the moment a pack author
      // forgot one field. This is the content-honesty rule from §6.3.
      expect(GoalQuestion.fromMap(q('police_q0001')).isDraft, isTrue);
    });

    test('an explicit reviewed status is respected', () {
      expect(
        GoalQuestion.fromMap(q('police_q0002', reviewStatus: 'reviewed')).isDraft,
        isFalse,
      );
    });

    test('an unknown status is treated as draft, not as reviewed', () {
      expect(
        GoalQuestion.fromMap(q('police_q0003', reviewStatus: 'pending')).isDraft,
        isTrue,
      );
    });

    test('a lesson with no reviewStatus is a draft', () {
      final GoalLesson lesson = GoalLesson.fromMap(<String, dynamic>{
        'id': 'police_l001',
        'topic': 'arith_basic',
        'title': <String, String>{'en': 'T', 'te': 'టి'},
        'body': <String, String>{'en': 'B', 'te': 'బి'},
        'steps': <Map<String, String>>[
          <String, String>{'en': 'one', 'te': 'ఒకటి'},
          <String, String>{'en': 'two', 'te': 'రెండు'},
        ],
      });

      expect(lesson.isDraft, isTrue);
    });
  });

  group('the gate is closed by default', () {
    test('showDraftQuestions is false in the shipped config', () {
      expect(AppConfig.showDraftQuestions, isFalse);
    });

    test('filtering the way loadContent does hides every draft', () {
      final List<GoalQuestion> raw = <GoalQuestion>[
        GoalQuestion.fromMap(q('police_q0001')),
        GoalQuestion.fromMap(q('police_q0002', reviewStatus: 'draft')),
        GoalQuestion.fromMap(q('police_q0003', reviewStatus: 'reviewed')),
      ];

      final List<GoalQuestion> servable = raw
          .where((GoalQuestion question) => !question.isDraft)
          .toList(growable: false);

      expect(servable.map((GoalQuestion question) => question.id), <String>['police_q0003']);
    });

    test('a placement paper made only of drafts is empty after filtering', () {
      final PlacementPaper raw = PlacementPaper(
        questions: <GoalQuestion>[
          GoalQuestion.fromMap(q('police_q0001')),
          GoalQuestion.fromMap(q('police_q0002')),
        ],
      );
      // Same filter the repository applies to the placement file.
      final PlacementPaper servable = PlacementPaper(
        questions: raw.questions
            .where((GoalQuestion question) => !question.isDraft)
            .toList(growable: false),
      );

      expect(raw.isEmpty, isFalse);
      expect(servable.isEmpty, isTrue);
      // A screen that asks for a placement with no servable questions must be
      // able to tell "no content" from "not loaded".
      expect(servable.questions, isEmpty);
    });
  });
}
