import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../goal/domain/goal_pack.dart';
import '../domain/mastery.dart';

/// Writes per-topic counters to `learners/{uid}/topicStats/{topicId}`.
///
/// Gated twice, on purpose:
///   1. [AppConfig.selfServeLearnerEnabled] — the 18+ path is off, so the shipped
///      build never writes here at all;
///   2. the Firestore rules — forward-only, `correct <= attempts`, owner only.
///
/// WHY THIS IS NOT THE DEFAULT YET: a parent-managed child lives under
/// `parents/{uid}/children/{cid}`, so a child's counters cannot live in
/// `learners/**` without inventing a second collection and a second rules block.
/// The parent path therefore keeps the device-local store (`TopicAttemptStore`)
/// and this repository is what the learner path uses when its flag is on.
///
/// Writes are INCREMENTAL by contract: the rules refuse to let a counter shrink,
/// and an absolute write would be rejected the moment two devices disagree.
class TopicStatsRepository {
  TopicStatsRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String collection = 'topicStats';

  bool get isAvailable => AppConfig.selfServeLearnerEnabled;

  DocumentReference<Map<String, dynamic>> _ref(String uid, String topicId) =>
      _db.collection('learners').doc(uid).collection(collection).doc(topicId);

  /// One answer. Returns false when the path is off, so a caller can tell
  /// "not written because disabled" from "written".
  Future<bool> record({
    required String uid,
    required String topicId,
    required bool correct,
  }) async {
    if (!isAvailable || uid.isEmpty || topicId.isEmpty) return false;
    try {
      await _ref(uid, topicId).set(
        <String, dynamic>{
          'attempts': FieldValue.increment(1),
          // ALWAYS written, incrementing by 0 for a wrong answer. Two reasons:
          // the rules demand `correct` on every write (an absent field would be
          // evaluated as the sentinel, not as 0), and a field that exists from the
          // first answer keeps reads uniform.
          'correct': FieldValue.increment(correct ? 1 : 0),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      return true;
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  /// The learner's stored counters, joined with the pack's weights.
  ///
  /// A topic with no document is not measured; weights always come from the PACK,
  /// so a learner cannot edit the readiness denominator.
  Future<List<TopicAttempts>> load({
    required String uid,
    required List<GoalTopic> topics,
  }) async {
    if (!isAvailable || uid.isEmpty) return _emptyFor(topics);
    try {
      final QuerySnapshot<Map<String, dynamic>> snapshot =
          await _db.collection('learners').doc(uid).collection(collection).get();
      final Map<String, Map<String, dynamic>> stored =
          <String, Map<String, dynamic>>{};
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in snapshot.docs) {
        stored[doc.id] = doc.data();
      }
      return <TopicAttempts>[
        for (final GoalTopic topic in topics) join(topic, stored[topic.id]),
      ];
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  static List<TopicAttempts> _emptyFor(List<GoalTopic> topics) => <TopicAttempts>[
        for (final GoalTopic topic in topics)
          TopicAttempts(
            topicId: topic.id,
            weightPct: topic.weightPct.round(),
            attempts: 0,
            correct: 0,
          ),
      ];

  /// One document -> one `TopicAttempts`, with the same clamps the local store
  /// applies so a hand-edited document cannot produce >100% accuracy. Static and
  /// pure so it can be tested without Firestore.
  static TopicAttempts join(GoalTopic topic, Map<String, dynamic>? data) {
    final Object? rawAttempts = data?['attempts'];
    final Object? rawCorrect = data?['correct'];
    final int attempts = rawAttempts is int && rawAttempts > 0 ? rawAttempts : 0;
    final int correct = rawCorrect is int && rawCorrect > 0 ? rawCorrect : 0;
    return TopicAttempts(
      topicId: topic.id,
      weightPct: topic.weightPct.round(),
      attempts: attempts,
      correct: correct > attempts ? attempts : correct,
    );
  }
}
