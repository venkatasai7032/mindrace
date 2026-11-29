import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/profile/data/account_deletion.dart';

/// Account deletion is a DPDP right-to-erasure obligation and a Play requirement,
/// so "which collections are walked" is not an implementation detail — a missed
/// collection is a compliance bug, not a bug report.
///
/// These tests read the class's declared collection lists via the public
/// constants that exist for exactly this reason. They do not touch Firebase.
void main() {
  group('self-serve learner path', () {
    test('the flag is OFF in the shipped build', () {
      // The 18+ path is built but not switched on: legal + Play review pending.
      // If this flips without the review, it is a release blocker, not a test fix.
      expect(AppConfig.selfServeLearnerEnabled, isFalse);
    });

    test('the learner walk covers every learner sub-collection', () {
      // V2 writes plans (roadmap), mocks (results) and topicStats (readiness
      // counters). A learner whose topicStats survive deletion has not been
      // deleted, whatever the UI says.
      expect(
        AccountDeletion.learnerSubcollections,
        containsAll(<String>['plans', 'mocks', 'topicStats']),
      );
    });

    test('the learner walk also covers the top-level ledgers', () {
      // `laps` and `pointEvents` are top-level and carry parentUid; a learner's
      // laps are keyed by the learner uid, so the same walk applies.
      expect(AccountDeletion.topLevelCollections, containsAll(<String>['laps', 'pointEvents']));
    });
  });

  group('parent path is unchanged', () {
    test('the parent walk still starts from parents/{uid}', () {
      expect(AccountDeletion.parentRootCollection, 'parents');
    });

    test('children are deleted before the parent document', () {
      // Ordering is documented behaviour: sub-collections, then child docs, then
      // the parent doc, then Auth. Asserting the sequence is how we notice a
      // refactor that would orphan data.
      expect(
        AccountDeletion.deletionOrder,
        <String>['srs', 'laps', 'pointEvents', 'children', 'parent', 'auth'],
      );
    });
  });

  group('chunking', () {
    test('splits into batches and keeps every item', () {
      final List<List<int>> chunks =
          AccountDeletion.chunks<int>(List<int>.generate(450, (int i) => i), 200);

      expect(chunks.map((List<int> c) => c.length), <int>[200, 200, 50]);
      expect(chunks.expand((List<int> c) => c).length, 450);
    });

    test('a size of zero is a programming error, not a silent no-op', () {
      expect(() => AccountDeletion.chunks<int>(<int>[1], 0), throwsArgumentError);
    });
  });
}
