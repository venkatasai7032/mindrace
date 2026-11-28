import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/avatars.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/child_profile.dart';

/// Reads/writes `parents/{uid}/children/{childId}`.
class ChildRepository {
  ChildRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _children(String uid) =>
      _db.collection('parents').doc(uid).collection('children');

  Stream<List<ChildProfile>> watchChildren(String uid) {
    return _children(uid)
        .orderBy('createdAt')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
            .map(ChildProfile.fromDoc)
            .toList(growable: false));
  }

  /// Creates the racer and links it to the parent in a single batch.
  ///
  /// The rules refuse any create where xp / coins / level are not the defaults,
  /// so this write is also the proof that progress starts at zero.
  Future<String> createChild({
    required String parentUid,
    required String nickname,
    required int classLevel,
    required String medium,
    String avatarId = Avatars.defaultId,
  }) async {
    final DocumentReference<Map<String, dynamic>> childRef = _children(parentUid).doc();
    final DocumentReference<Map<String, dynamic>> parentRef =
        _db.collection('parents').doc(parentUid);

    // Read the current list rather than using arrayUnion: security rules then see a
    // plain array they can validate (and we can enforce the 3-child limit here).
    final DocumentSnapshot<Map<String, dynamic>> parentSnap = await parentRef.get();
    final List<String> existing = ((parentSnap.data()?['childIds'] as List<dynamic>?) ??
            const <dynamic>[])
        .whereType<String>()
        .toList();
    if (existing.length >= 3) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'child-limit-reached');
    }

    final WriteBatch batch = _db.batch();
    batch.set(childRef, <String, dynamic>{
      'parentUid': parentUid,
      'nickname': nickname.trim(),
      'classLevel': classLevel,
      'medium': medium,
      'avatarId': avatarId,
      'xp': 0,
      'coins': 0,
      'level': 1,
      'streak': <String, dynamic>{
        'current': 0,
        'longest': 0,
        'lastLapDateKey': null,
        'passes': 0,
      },
      'stats': <String, dynamic>{'laps': 0, 'quizzesCompleted': 0, 'gamesPlayed': 0},
      'badgeIds': <String>[],
      'leaderboardOptIn': true,
      'notificationsOptIn': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(parentRef, <String, dynamic>{
      'childIds': <String>[...existing, childRef.id],
      'activeChildId': childRef.id,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      await batch.commit();
      return childRef.id;
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
