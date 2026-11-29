import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';

/// "Tell me when this is ready" — the only counter in the app with no money and
/// no XP behind it.
///
/// DESIGN: one document per (parent, goal), created once, never updated. So:
///   * tapping twice cannot inflate the demand figure (the doc id is derived, and
///     create-only rules refuse an overwrite), and
///   * nothing personal is stored — no name, no child, no timestamp beyond the
///     server's `request.time`. The founder learns "12 parents want group2", not
///     who they are.
///
/// The document is the ONLY thing written; there is no rollup and no counter
/// document to keep consistent. A missing rollup is a decision, not an omission:
/// an aggregate document would need a trigger (Blaze) and would be the one place
/// where this data could drift silently.
class GoalInterestRepository {
  GoalInterestRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String collection = 'goalInterests';

  /// Deterministic id, so a second tap from the same parent on the same goal is
  /// the same document and the rules can refuse it.
  static String docId({required String parentUid, required String goalId}) =>
      '${parentUid}_$goalId';

  /// Returns false when this parent already registered interest (a normal second
  /// tap, not an error).
  Future<bool> register({
    required String parentUid,
    required String goalId,
  }) async {
    if (parentUid.isEmpty || goalId.isEmpty) return false;
    try {
      final DocumentReference<Map<String, dynamic>> ref =
          _db.collection(collection).doc(docId(parentUid: parentUid, goalId: goalId));
      final DocumentSnapshot<Map<String, dynamic>> existing = await ref.get();
      if (existing.exists) return false;
      await ref.set(<String, dynamic>{
        'parentUid': parentUid,
        'goalId': goalId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
