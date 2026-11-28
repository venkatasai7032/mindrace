import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/srs_review.dart';

/// Spaced-repetition state: `parents/{uid}/children/{cid}/srs/{cardId}`.
///
/// One document per studied card (the data model said "per deck"; per card is
/// the same thing without a map write per review, so two phones reviewing two
/// different cards never fight over one document).
///
/// No transaction is needed: a review touches exactly one document and the last
/// write wins — unlike points, losing a review stamp cannot cost a child money.
class SrsRepository {
  SrsRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _collection(
    String parentUid,
    String childId,
  ) =>
      _db
          .collection('parents')
          .doc(parentUid)
          .collection('children')
          .doc(childId)
          .collection('srs');

  /// Live map of `cardId → state` for the child.
  Stream<Map<String, SrsReview>> watchReviews({
    required String parentUid,
    required String childId,
  }) {
    return _collection(parentUid, childId).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) {
        final Map<String, SrsReview> reviews = <String, SrsReview>{};
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snapshot.docs) {
          reviews[doc.id] =
              SrsReview.fromMap(doc.id, doc.data());
        }
        return reviews;
      },
    );
  }

  Future<void> saveReview({
    required String parentUid,
    required String childId,
    required SrsReview review,
  }) async {
    try {
      await _collection(parentUid, childId)
          .doc(review.cardId)
          .set(<String, dynamic>{
        ...review.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
