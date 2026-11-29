import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/goal/domain/goal_content.dart';
import 'package:mindrace/features/mock/domain/mock_paper.dart';

/// Validator rule V16 lets a placement paper, a weekly test or a mock carry
/// `{"ref": "<bank id>"}` instead of a copy. The Python gate resolves refs; so
/// must the Dart loader, or every paper would load empty while the gate stayed
/// green — the worst kind of agreement.
Map<String, dynamic> question(String id, {String topic = 'arith_basic'}) =>
    <String, dynamic>{
      'id': id,
      'subject': 'arithmetic',
      'topic': topic,
      'difficulty': 2,
      'q': <String, String>{'en': 'stem $id', 'te': 'ప్ర $id'},
      'options': <String, List<String>>{
        'en': <String>['a', 'b', 'c', 'd'],
        'te': <String>['అ', 'బ', 'స', 'ద'],
      },
      'correct': 1,
      'explain': <String, String>{'en': 'because', 'te': 'ఎందుకంటే'},
      'hint': <String, String>{'en': 'hint', 'te': 'సూచన'},
      'reviewStatus': 'draft',
    };

void main() {
  final Map<String, GoalQuestion> bank = <String, GoalQuestion>{
    for (final String id in <String>['police_q0001', 'police_q0002', 'police_q0003'])
      id: GoalQuestion.fromMap(question(id)),
  };

  group('PlacementPaper refs', () {
    test('refs resolve to the bank question, in order', () {
      final PlacementPaper paper = PlacementPaper.fromMapWithBank(<String, dynamic>{
        'questions': <Map<String, dynamic>>[
          <String, dynamic>{'ref': 'police_q0002'},
          <String, dynamic>{'ref': 'police_q0001'},
          <String, dynamic>{'ref': 'police_q0003'},
        ],
      }, bank);

      expect(paper.questions.map((GoalQuestion q) => q.id),
          <String>['police_q0002', 'police_q0001', 'police_q0003']);
      // A resolved question is the real one, not a placeholder.
      expect(paper.questions.first.options('en'), hasLength(4));
      expect(paper.questions.first.correctIndex, 1);
    });

    test('a dangling ref is dropped, never parsed as a blank question', () {
      final PlacementPaper paper = PlacementPaper.fromMapWithBank(<String, dynamic>{
        'questions': <Map<String, dynamic>>[
          <String, dynamic>{'ref': 'police_q0001'},
          <String, dynamic>{'ref': 'does_not_exist'},
        ],
      }, bank);

      // A blank item would silently score every child wrong on that question.
      expect(paper.questions, hasLength(1));
      expect(paper.questions.single.id, 'police_q0001');
    });

    test('an inline question still works (placement may be self-contained)', () {
      final PlacementPaper paper = PlacementPaper.fromMapWithBank(<String, dynamic>{
        'questions': <Map<String, dynamic>>[question('police_inline')],
      }, bank);

      expect(paper.questions.single.id, 'police_inline');
    });
  });

  group('MockPaper refs', () {
    test('refs resolve and the draft flag follows the bank', () {
      final MockPaper mock = MockPaper.fromMapWithBank(
        <String, dynamic>{
          'id': 'mock_01',
          'title': <String, String>{'en': 'Half mock', 'te': 'హాఫ్ మాక్'},
          'questionCount': 3,
          'secondsPerQuestion': 45,
          'questions': <Map<String, dynamic>>[
            <String, dynamic>{'ref': 'police_q0001'},
            <String, dynamic>{'ref': 'police_q0002'},
            <String, dynamic>{'ref': 'police_q0003'},
          ],
        },
        fullLength: 100,
        bank: bank,
      );

      expect(mock.questions, hasLength(3));
      expect(mock.rules.questionCount, 3);
      expect(mock.rules.totalSeconds, 135);
      expect(mock.isHalfMock, isTrue); // 3 < 100
      expect(mock.isDraft, isTrue); // every bank question is a draft
    });

    test('dangling refs make the paper shorter, and the rules still say the truth', () {
      final MockPaper mock = MockPaper.fromMapWithBank(
        <String, dynamic>{
          'id': 'mock_01',
          'questionCount': 3,
          'questions': <Map<String, dynamic>>[
            <String, dynamic>{'ref': 'police_q0001'},
            <String, dynamic>{'ref': 'gone'},
            <String, dynamic>{'ref': 'police_q0002'},
          ],
        },
        fullLength: 0,
        bank: bank,
      );

      // 2 questions resolved but 3 declared: the screen must be able to notice.
      expect(mock.questions, hasLength(2));
      expect(mock.rules.questionCount, 3);
    });

    test('a mock with one draft question is a draft mock', () {
      final Map<String, GoalQuestion> mixed = <String, GoalQuestion>{
        'reviewed_one': GoalQuestion.fromMap(
          <String, dynamic>{...question('reviewed_one'), 'reviewStatus': 'reviewed'},
        ),
        'draft_one': GoalQuestion.fromMap(question('draft_one')),
      };

      final MockPaper mock = MockPaper.fromMapWithBank(
        <String, dynamic>{
          'questionCount': 2,
          'questions': <Map<String, dynamic>>[
            <String, dynamic>{'ref': 'reviewed_one'},
            <String, dynamic>{'ref': 'draft_one'},
          ],
        },
        fullLength: 0,
        bank: mixed,
      );

      // A paper is one unit: one unreviewed item makes the whole paper draft.
      expect(mock.isDraft, isTrue);
    });
  });
}
