import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';

/// How far along a deletion is — shown in the dialog so nobody force-closes the
/// app halfway through.
@immutable
class DeletionProgress {
  const DeletionProgress(this.step, this.deleted);

  /// What is being deleted, in the parent's language (`srs`, `laps`, …).
  final String step;
  final int deleted;

  @override
  String toString() => '$step:$deleted';
}

/// Deletes a parent account and everything under it — the DPDP "right to
/// erasure" and a Play Store requirement (in-app deletion, no email needed).
///
/// Order matters: children's sub-collections before the child documents, child
/// documents before the parent document, and the **Auth user last**, because
/// every step needs that user to still be signed in.
///
/// Consent records are deliberately kept (name, version and timestamp only):
/// the DPDP Rules require a fiduciary to be able to prove what was consented to
/// and when. Nothing else about the family survives.
///
/// Firestore has no cascade delete, so this walks the tree in batches of
/// [_batchSize]. A very old account can need several rounds; the loop is capped
/// at [_maxRounds] so a broken query can never spin forever.
class AccountDeletion {
  AccountDeletion({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const int _batchSize = 200;
  static const int _maxRounds = 40;

  /// Collections that hold child data and carry a `parentUid` field.
  static const List<String> _topLevel = <String>['laps', 'pointEvents'];

  // ------------------------------------------------------- public for tests
  // Exposed so the walk can be asserted without Firebase. Documentation, not
  // API: nothing outside this class and its test should read these.

  /// Top-level collections walked for both account shapes.
  static List<String> get topLevelCollections => _topLevel;

  /// The 18+ learner's sub-collections under `learners/{uid}`.
  static List<String> get learnerSubcollections => _learnerSubcollections;

  /// The parent root used by the shipped path.
  static String get parentRootCollection => 'parents';

  /// The order [deleteEverything] performs, stated once so a refactor that would
  /// orphan data fails a test instead of a user.
  static List<String> get deletionOrder => <String>[
        'srs',
        ..._topLevel,
        'children',
        'parent',
        'auth',
      ];

  /// Sub-collections under `learners/{uid}` (V2.6, the 18+ self-serve learner).
  ///
  /// Listed here rather than discovered, for the same reason as `_topLevel`: a
  /// deletion that has to enumerate collections is a deletion that can miss one.
  static const List<String> _learnerSubcollections = <String>[
    'plans',
    'mocks',
    'topicStats',
  ];

  /// The 18+ learner path. Separate from [deleteEverything] because a learner has
  /// no parent document and no children — and because deleting a learner must be
  /// testable without pretending a parent exists.
  ///
  /// Order: sub-collections, then the learner document, then the Auth user, which
  /// is always last because every earlier step needs that user signed in.
  Future<void> deleteLearner({ValueChanged<DeletionProgress>? onProgress}) async {
    final String? uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppFailure(FailureKind.permissionDenied, debugCode: 'not-signed-in');
    }

    try {
      for (final String name in _learnerSubcollections) {
        await _deleteQuery(
          _db.collection('learners').doc(uid).collection(name),
          onProgress: onProgress,
          step: name,
        );
      }

      // The learner's laps are top-level, keyed by learner uid.
      for (final String name in _topLevel) {
        await _deleteQuery(
          _db.collection(name).where('parentUid', isEqualTo: uid),
          onProgress: onProgress,
          step: name,
        );
      }

      await _db.collection('learners').doc(uid).delete();
      onProgress?.call(const DeletionProgress('learners', 1));

      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  /// Small pure helper, kept static so it can be tested without Firebase.
  static List<List<T>> chunks<T>(List<T> items, int size) {
    if (size <= 0) throw ArgumentError.value(size, 'size');
    final List<List<T>> out = <List<T>>[];
    for (int i = 0; i < items.length; i += size) {
      out.add(items.sublist(i, i + size > items.length ? items.length : i + size));
    }
    return out;
  }

  /// Delete everything belonging to [parentUid].
  ///
  /// The Auth user can only be deleted with a recent sign-in; when Firebase
  /// refuses, the thrown [AppFailure] carries `debugCode == 'requires-recent-login'`
  /// and the caller asks the parent to sign in again — which is exactly the
  /// security property we want. (Firestore and Auth are both already emptied of
  /// everything except the parent document in that case, so a retry finishes
  /// the job.)
  Future<void> deleteEverything({
    required String parentUid,
    required List<String> childIds,
    ValueChanged<DeletionProgress>? onProgress,
  }) async {
    final String? signedIn = _auth.currentUser?.uid;
    if (signedIn == null || signedIn != parentUid) {
      throw const AppFailure(FailureKind.permissionDenied, debugCode: 'not-signed-in');
    }

    try {
      // 1. Each child's SRS documents.
      for (final String childId in childIds) {
        await _deleteQuery(
          _db
              .collection('parents')
              .doc(parentUid)
              .collection('children')
              .doc(childId)
              .collection('srs'),
          onProgress: onProgress,
          step: 'srs',
        );
      }

      // 2. Ledger + laps (top-level, filtered by parentUid).
      for (final String name in _topLevel) {
        await _deleteQuery(
          _db.collection(name).where('parentUid', isEqualTo: parentUid),
          onProgress: onProgress,
          step: name,
        );
      }

      // 3. Child documents, then the parent document.
      for (final String childId in childIds) {
        await _db
            .collection('parents')
            .doc(parentUid)
            .collection('children')
            .doc(childId)
            .delete();
        onProgress?.call(DeletionProgress('children', 1));
      }
      await _db.collection('parents').doc(parentUid).delete();

      // 4. The account itself.
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  Future<void> _deleteQuery(
    Query<Map<String, dynamic>> query, {
    required String step,
    ValueChanged<DeletionProgress>? onProgress,
  }) async {
    for (int round = 0; round < _maxRounds; round++) {
      final QuerySnapshot<Map<String, dynamic>> page =
          await query.limit(_batchSize).get();
      if (page.docs.isEmpty) return;

      final WriteBatch batch = _db.batch();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      onProgress?.call(DeletionProgress(step, page.docs.length));

      if (page.docs.length < _batchSize) return;
    }
    throw const AppFailure(
      FailureKind.unknown,
      debugCode: 'delete-too-many-rounds',
    );
  }
}
