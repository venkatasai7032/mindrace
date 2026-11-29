import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/goal/data/goal_interest_repository.dart';

void main() {
  group('GoalInterestRepository.docId', () {
    test('is deterministic — the same parent and goal give the same document', () {
      // This is what makes a second tap harmless: it addresses the document that
      // already exists, so the create-only rule refuses it instead of counting
      // the same parent twice.
      expect(
        GoalInterestRepository.docId(parentUid: 'p1', goalId: 'group2'),
        GoalInterestRepository.docId(parentUid: 'p1', goalId: 'group2'),
      );
    });

    test('separates parents and goals', () {
      final String a =
          GoalInterestRepository.docId(parentUid: 'p1', goalId: 'group2');
      final String b =
          GoalInterestRepository.docId(parentUid: 'p2', goalId: 'group2');
      final String c =
          GoalInterestRepository.docId(parentUid: 'p1', goalId: 'ssc_gd');

      expect(a, isNot(b));
      expect(a, isNot(c));
      expect(<String>{a, b, c}.length, 3);
    });

    test('carries no personal data in the id beyond the uid', () {
      // A doc id is visible in the console; it must not leak a child's nickname.
      expect(
        GoalInterestRepository.docId(parentUid: 'p1', goalId: 'group2'),
        'p1_group2',
      );
    });
  });
}
