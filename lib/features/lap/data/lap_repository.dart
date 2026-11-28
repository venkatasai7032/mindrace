import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/child_progress.dart';
import '../domain/lap_engine.dart';
import '../domain/lap_state.dart';

/// Firestore side of the lap engine.
///
/// Phase 2 has **no Cloud Functions** (no Blaze plan), so the reward maths runs
/// on the client inside a Firestore transaction and the security rules verify
/// the result. The three layers:
///
/// | Layer | Owns | Tested by |
/// |---|---|---|
/// | `LapEngine` (pure Dart) | how much is earned, caps, streak | `flutter test` |
/// | this file | atomic write of lap + ledger + child | `flutter test`, device |
/// | `firestore.rules` | "the numbers match the earn table" | Rules Playground |
///
/// Moving to Functions later is a small job: port `LapEngine` to TypeScript,
/// call it from a callable, and flip `pointEvents` / `laps` to
/// `allow write: if false`. The document shapes stay identical, so no client
/// data has to be migrated (see docs/PHASE2-LAP-ENGINE.md §6).
class LapRepository {
  LapRepository(this._db);

  final FirebaseFirestore _db;

  static String lapDocId(String childId, String dateKey) => '${childId}_$dateKey';

  /// Live view of today's lap. A missing document is **not** an error: the
  /// screen shows 0/3 from the catalog and nothing is written until the child
  /// ticks a task (saves one write per app open).
  Stream<LapState> watchLap({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
  }) {
    final DocumentReference<Map<String, dynamic>> lapRef =
        _db.collection('laps').doc(lapDocId(childId, dateKey));

    return lapRef.snapshots().map((DocumentSnapshot<Map<String, dynamic>> snap) {
      if (!snap.exists) {
        return LapState.empty(
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );
      }
      return LapState.fromMap(snap.data() ?? <String, dynamic>{});
    });
  }

  /// Tick one task. One transaction writes up to three things atomically:
  ///
  /// 1. `laps/{childId}_{dateKey}` — the day's read model
  /// 2. `pointEvents/{childId}_{dateKey}_{kind}_{refId}` — append-only ledger
  /// 3. `parents/{uid}/children/{cid}` — the cached totals the UI shows
  ///
  /// Either all three land or none do; a retry after a dropped connection
  /// re-reads the lap, sees the task is already done, and returns
  /// `changed == false` instead of paying twice.
  ///
  /// ⚠️ A Firestore transaction needs the network. Offline the call fails with
  /// `unavailable` and the UI asks the child to retry — deliberate: an offline
  /// queue that replays later could pay for a task twice on two devices.
  Future<LapTransition> completeTask({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required String taskId,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef =
        _db.collection('laps').doc(lapDocId(childId, dateKey));
    final DocumentReference<Map<String, dynamic>> childRef = _db
        .collection('parents')
        .doc(parentUid)
        .collection('children')
        .doc(childId);

    try {
      return await _db.runTransaction<LapTransition>((Transaction transaction) async {
        // ---- 1. reads (Firestore requires every read before the first write)
        final DocumentSnapshot<Map<String, dynamic>> lapSnap =
            await transaction.get(lapRef);
        final DocumentSnapshot<Map<String, dynamic>> childSnap =
            await transaction.get(childRef);

        if (!childSnap.exists) {
          throw const AppFailure(FailureKind.unknown, debugCode: 'child-missing');
        }

        final ChildProgress child =
            ChildProgress.fromMap(childSnap.data() ?? <String, dynamic>{});
        final LapState current = lapSnap.exists
            ? LapState.fromMap(lapSnap.data() ?? <String, dynamic>{})
            : LapState.empty(
                parentUid: parentUid,
                childId: childId,
                dateKey: dateKey,
                taskIds: taskIds,
                classLevel: classLevel,
                medium: medium,
              );

        final LapTransition transition =
            LapEngine.completeTask(lap: current, child: child, taskId: taskId);

        if (!transition.changed) {
          return transition;
        }

        // Ledger rows can already exist if a previous attempt committed the
        // events but the client lost the response. Read them all up-front.
        final Map<String, DocumentReference<Map<String, dynamic>>> eventRefs =
            <String, DocumentReference<Map<String, dynamic>>>{};
        final Map<String, bool> eventExists = <String, bool>{};
        for (final LapAward award in transition.awards) {
          final String eventId = award.eventId(childId, dateKey);
          final DocumentReference<Map<String, dynamic>> eventRef =
              _db.collection('pointEvents').doc(eventId);
          eventRefs[eventId] = eventRef;
          eventExists[eventId] = (await transaction.get(eventRef)).exists;
        }

        // ---- 2. writes
        for (final LapAward award in transition.awards) {
          final String eventId = award.eventId(childId, dateKey);
          if (eventExists[eventId] ?? true) continue;
          final Map<String, dynamic> event = award.toMap(
            parentUid: parentUid,
            childId: childId,
            dateKey: dateKey,
            streakDay: transition.child.streakCurrent,
          );
          event['createdAt'] = FieldValue.serverTimestamp();
          transaction.set(eventRefs[eventId]!, event);
        }

        final Map<String, dynamic> lapData = transition.lap.toMap();
        lapData['updatedAt'] = FieldValue.serverTimestamp();
        if (!lapSnap.exists) {
          lapData['createdAt'] = FieldValue.serverTimestamp();
        }
        if (transition.completedNow) {
          lapData['completedAt'] = FieldValue.serverTimestamp();
        }
        // merge: true keeps `createdAt` (and anything a later phase adds) intact
        // when this is an update instead of a create.
        transaction.set(lapRef, lapData, SetOptions(merge: true));

        final Map<String, dynamic> childData = transition.child.toMap();
        childData['updatedAt'] = FieldValue.serverTimestamp();
        transaction.update(childRef, childData);

        return transition;
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
