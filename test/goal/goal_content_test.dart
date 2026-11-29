import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/goal/domain/goal_content.dart';
import 'package:mindrace/features/quiz/domain/quiz_question.dart';

Map<String, dynamic> rubricJson(int level3Xp) => <String, dynamic>{
      'title': <String, String>{'en': 'Did you say why?', 'te': 'ఎందుకు చెప్పారా?'},
      'levels': <Map<String, dynamic>>[
        <String, dynamic>{
          'n': 1,
          'label': <String, String>{'en': 'Answer only', 'te': 'జవాబు మాత్రమే'},
          'copy': <String, String>{'en': 'Try again.', 'te': 'మళ్లీ ప్రయత్నించండి.'},
          'xp': 0,
        },
        <String, dynamic>{
          'n': 2,
          'label': <String, String>{'en': 'Steps', 'te': 'స్టెప్పులు'},
          'copy': <String, String>{'en': 'Good.', 'te': 'బాగుంది.'},
          'xp': 1,
        },
        <String, dynamic>{
          'n': 3,
          'label': <String, String>{'en': 'Steps and rule', 'te': 'స్టెప్పులు, నియమం'},
          'copy': <String, String>{'en': 'Topper level.', 'te': 'టాపర్ స్థాయి.'},
          'xp': level3Xp,
        },
      ],
      'checklist': <Map<String, String>>[
        <String, String>{'en': 'What is given', 'te': 'ఇచ్చినది'},
      ],
    };

Map<String, dynamic> questionJson({
  String id = 'police_q0001',
  int difficulty = 2,
  String reviewStatus = 'draft',
}) =>
    <String, dynamic>{
      'id': id,
      'subject': 'arithmetic',
      'topic': 'arith_percent',
      'difficulty': difficulty,
      'q': <String, String>{'en': 'What is 10% of 200?', 'te': '200 లో 10% ఎంత?'},
      'options': <String, List<String>>{
        'en': <String>['20', '10', '30', '40'],
        'te': <String>['20', '10', '30', '40'],
      },
      'correct': 0,
      'explain': <String, String>{'en': '200 ÷ 10 = 20.', 'te': '200 ÷ 10 = 20.'},
      'hint': <String, String>{'en': 'Move a digit.', 'te': 'అంకె జరపండి.'},
      'reviewStatus': reviewStatus,
    };

void main() {
  group('ExplainBackRubric XP', () {
    test('pays the level XP', () {
      final ExplainBackRubric rubric =
          ExplainBackRubric.fromMap('rb_test', rubricJson(2));

      expect(rubric.xpForLevel(1), 0);
      expect(rubric.xpForLevel(2), 1);
      expect(rubric.xpForLevel(3), 2);
    });

    test('a pack that asks for more than the cap is clamped to it', () {
      // A reviewer cannot raise the `practice` ledger amount by editing content:
      // the clash would be with the earn table, which this build must not change.
      final ExplainBackRubric greedy =
          ExplainBackRubric.fromMap('rb_test', rubricJson(50));

      expect(greedy.xpForLevel(3), AppConfig.explainBackMaxXp);
      expect(greedy.xpForLevel(3), lessThanOrEqualTo(AppConfig.practiceXpPerCard));
    });

    test('an unknown level pays nothing', () {
      final ExplainBackRubric rubric =
          ExplainBackRubric.fromMap('rb_test', rubricJson(2));

      expect(rubric.xpForLevel(0), 0);
      expect(rubric.xpForLevel(9), 0);
    });

    test('all three levels are present and numbered 1..3', () {
      final ExplainBackRubric rubric =
          ExplainBackRubric.fromMap('rb_test', rubricJson(2));

      expect(rubric.levels.map((RubricLevel l) => l.n), <int>[1, 2, 3]);
    });

    test('copy switches language', () {
      final ExplainBackRubric rubric =
          ExplainBackRubric.fromMap('rb_test', rubricJson(2));

      expect(rubric.title('te'), 'ఎందుకు చెప్పారా?');
      expect(rubric.title('en'), 'Did you say why?');
      expect(rubric.checklist('te'), <String>['ఇచ్చినది']);
    });
  });

  group('GoalQuestion bridge', () {
    test('carries topic and difficulty into the quiz engine', () {
      final GoalQuestion question = GoalQuestion.fromMap(questionJson());
      final Question bridged = question.toQuizQuestion();

      expect(bridged.id, 'police_q0001');
      expect(bridged.topic, 'arith_percent');
      expect(bridged.difficulty, 2);
      // Goal questions are not class-shaped; 10 is above every band the quiz
      // engine filters on, so the bridge never hides a goal question by class.
      expect(bridged.classLevel, 10);
      expect(bridged.options, hasLength(4));
      expect(bridged.correctIndex, 0);
    });

    test('a draft stays draft across the bridge', () {
      final Question draft =
          GoalQuestion.fromMap(questionJson(reviewStatus: 'draft')).toQuizQuestion();
      final Question reviewed = GoalQuestion.fromMap(
        questionJson(reviewStatus: 'reviewed'),
      ).toQuizQuestion();

      expect(draft.isDraft, isTrue);
      expect(reviewed.isDraft, isFalse);
    });

    test('difficulty outside 1..3 is clamped, not trusted', () {
      expect(GoalQuestion.fromMap(questionJson(difficulty: 0)).difficulty, 1);
      expect(GoalQuestion.fromMap(questionJson(difficulty: 99)).difficulty, 3);
    });

    test('text and options switch language', () {
      final GoalQuestion question = GoalQuestion.fromMap(questionJson());

      expect(question.text('te'), '200 లో 10% ఎంత?');
      expect(question.options('en'), <String>['20', '10', '30', '40']);
    });

    test('junk input degrades to an unusable but non-throwing question', () {
      final GoalQuestion question = GoalQuestion.fromMap(<String, dynamic>{
        'id': 5,
        'difficulty': 'hard',
        'options': 'nope',
      });

      expect(question.id, '');
      expect(question.difficulty, 1);
      expect(question.options('en'), isEmpty);
      expect(question.isDraft, isTrue); // unknown review status is never reviewed
    });
  });

  group('GoalContent', () {
    test('filters per topic and per difficulty', () {
      final GoalContent content = GoalContent(
        questions: <GoalQuestion>[
          GoalQuestion.fromMap(questionJson(id: 'police_q0001', difficulty: 1)),
          GoalQuestion.fromMap(questionJson(id: 'police_q0002', difficulty: 2)),
          GoalQuestion.fromMap(questionJson(id: 'police_q0003', difficulty: 2)),
        ],
        lessons: const <GoalLesson>[],
        rubrics: const <String, ExplainBackRubric>{},
        placement: const PlacementPaper(questions: <GoalQuestion>[]),
        draftQuestionCount: 3,
        reviewedQuestionCount: 0,
      );

      expect(content.forTopic('arith_percent'), hasLength(3));
      expect(content.forTopic('unknown'), isEmpty);
      expect(
        content
            .forTopic('arith_percent')
            .where((GoalQuestion q) => q.difficulty == 2)
            .length,
        2,
      );
    });

    test('isEmpty is true when there are no questions and no placement', () {
      const GoalContent empty = GoalContent(
        questions: <GoalQuestion>[],
        lessons: <GoalLesson>[],
        rubrics: <String, ExplainBackRubric>{},
        placement: PlacementPaper(questions: <GoalQuestion>[]),
        draftQuestionCount: 0,
        reviewedQuestionCount: 0,
      );

      expect(empty.isEmpty, isTrue);
    });
  });
}
