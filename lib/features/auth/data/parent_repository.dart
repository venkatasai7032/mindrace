import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/parent_profile.dart';

/// Reads/writes `parents/{uid}` and the append-only `consents` collection.
class ParentRepository {
  ParentRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> docRef(String uid) =>
      _db.collection('parents').doc(uid);

  Stream<ParentProfile?> watch(String uid) {
    return docRef(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> snap) =>
              snap.exists ? ParentProfile.fromDoc(snap) : null,
        );
  }

  /// Called once, after the adult check. Creates the document with only the
  /// fields the security rules expect on create.
  Future<void> createProfile({
    required String uid,
    required String email,
    required String displayName,
    required int birthYear,
  }) async {
    try {
      // Idempotent: a double tap (or a retry after a flaky network) must not turn
      // into a confusing permission-denied on the create rules.
      final DocumentSnapshot<Map<String, dynamic>> existing = await docRef(uid).get();
      if (existing.exists) {
        await docRef(uid).update(<String, dynamic>{
          'displayName': displayName.trim(),
          'birthYear': birthYear,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return;
      }

      await docRef(uid).set(<String, dynamic>{
        'uid': uid,
        'email': email,
        'displayName': displayName.trim(),
        'birthYear': birthYear,
        'childIds': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  /// Writes the DPDP consent record **and** flips the parent doc in one batch:
  /// either both exist or neither does, so we can never have consent without a
  /// record (or a record the parent never agreed to).
  Future<void> recordConsent({
    required String uid,
    required String noticeLanguage,
    required bool leaderboard,
    required bool notifications,
    required bool crashReports,
    required String appVersion,
  }) async {
    final DocumentReference<Map<String, dynamic>> consentRef =
        _db.collection('consents').doc();

    final WriteBatch batch = _db.batch();
    batch.set(consentRef, <String, dynamic>{
      'parentUid': uid,
      'consentVersion': AppConfig.consentVersion,
      'noticeLanguage': noticeLanguage,
      'accepted': <String, dynamic>{
        'core': true,
        'leaderboard': leaderboard,
        'notifications': notifications,
        'crashReports': crashReports,
      },
      'method': 'self_declared_otp',
      'acceptedAt': FieldValue.serverTimestamp(),
      'withdrawnAt': null,
      'appVersion': appVersion,
    });
    batch.update(docRef(uid), <String, dynamic>{
      'consentVersion': AppConfig.consentVersion,
      'consentAt': FieldValue.serverTimestamp(),
      'consentId': consentRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      await batch.commit();
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  Future<void> markPinSet(String uid) async {
    try {
      await docRef(uid).update(<String, dynamic>{
        'pinSet': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  Future<void> setActiveChild({required String uid, required String childId}) async {
    try {
      await docRef(uid).update(<String, dynamic>{
        'activeChildId': childId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  Future<void> updateLanguage({required String uid, required String languageCode}) async {
    try {
      await docRef(uid).update(<String, dynamic>{
        'settings': <String, dynamic>{'language': languageCode},
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
