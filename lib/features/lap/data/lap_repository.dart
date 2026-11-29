import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/config/app_config.dart';
import '../../games/domain/game_rules.dart';
import '../../progress/domain/pit_stop_pass.dart';
import '../domain/child_progress.dart';
import '../domain/lap_engine.dart';
import '../domain/lap_state.dart';

/// Firestore side of the day's economy: habits, quiz and (Phase 4) games.
///
/// Phase 2/3 have **no Cloud Functions** (no Blaze plan), so the reward maths
/// runs on the client inside a Firestore transaction and the security rules
/// verify the result. The three layers:
///
/// | Layer | Owns | Tested by |
/// |---|---|---|
/// | `LapEngine` / `LadderRules` (pure Dart) | how much is earned, caps | `flutter test` |
/// | this file | atomic write of lap + ledger + child | `flutter test`, device |
/// | `firestore.rules` | "the numbers match the earn table" | Rules Playground |
///
/// Moving to Functions later is a small job: port the engines to TypeScript,
/// call them from a callable, and flip `pointEvents` / `laps` to
/// `allow write: if false`. Document shapes stay identical, so no client data
/// has to be migrated (docs/PHASE2-LAP-ENGINE.md §6).
class LapRepository {
  LapRepository(this._db);

  final FirebaseFirestore _db;

  static String lapDocId(String childId, String dateKey) => '${childId}_$dateKey';

  DocumentReference<Map<String, dynamic>> _lapRef(String childId, String dateKey) =>
      _db.collection('laps').doc(lapDocId(childId, dateKey));

  DocumentReference<Map<String, dynamic>> _childRef(String parentUid, String childId) =>
      _db.collection('parents').doc(parentUid).collection('children').doc(childId);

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
    return _lapRef(childId, dateKey).snapshots().map((DocumentSnapshot<Map<String, dynamic>> snap) {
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

  /// "Is the lap I am showing from the cache?" — metadata only.
  ///
  /// WHY A SECOND LISTENER: [watchLap] maps the snapshot to a `LapState` and
  /// throws `SnapshotMetadata` away, which is exactly the field the offline notice
  /// needs. Rewriting `watchLap` to return a record would have touched every caller
  /// and every lap test to serve one banner, so this listens to the same document
  /// and returns one bool. Cost: one extra snapshot listener while the home screen
  /// is mounted, no extra reads (same document, same cache).
  ///
  /// `includeMetadataChanges: true` matters: without it Firestore only reports a
  /// new snapshot when the DATA changes, so going offline would stay invisible
  /// until the next write — and the flag would be stale exactly when it is shown.
  Stream<bool> watchLapFromCache({
    required String childId,
    required String dateKey,
  }) {
    return _lapRef(childId, dateKey)
        .snapshots(includeMetadataChanges: true)
        .map((DocumentSnapshot<Map<String, dynamic>> snap) => snap.metadata.isFromCache);
  }

  // ------------------------------------------------------------------ habits

  /// Tick one task. One transaction writes up to three things atomically:
  /// `laps/{id}`, `pointEvents/{eventId}` (append-only) and the child totals.
  /// A retry after a dropped connection re-reads the lap, sees the task is
  /// already done, and returns `changed == false` instead of paying twice.
  Future<LapTransition> completeTask({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required String taskId,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef = _lapRef(childId, dateKey);
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);

    try {
      return await _db.runTransaction<LapTransition>((Transaction transaction) async {
        final LapDaySnapshot day = await _read(
          transaction: transaction,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );

        final LapTransition transition =
            LapEngine.completeTask(lap: day.lap, child: day.child, taskId: taskId);
        if (!transition.changed) return transition;

        final PayResult paid = await _commit(
          transaction: transaction,
          creating: day.creating,
          lapRef: lapRef,
          childRef: childRef,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          lap: transition.lap,
          child: transition.child,
          awards: transition.awards,
          completedNow: transition.completedNow,
        );
        return LapTransition(
          lap: paid.lap,
          child: paid.child,
          awards: paid.written,
          completedNow: transition.completedNow && paid.written.isNotEmpty,
        );
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  // -------------------------------------------------------------------- quiz

  /// Record one correct answer (10/20/40 XP + 2 coins) and move the lap's quiz
  /// counters forward. Called right after the child taps, in the background —
  /// the UI never waits for it.
  ///
  /// `score` / `correctCount` are the ladder's running totals; the transaction
  /// only ever moves them forward, so a duplicated call cannot double-count.
  Future<LedgerWrite> submitQuizAnswer({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required String questionId,
    required int xp,
    required int score,
    required int correctCount,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef = _lapRef(childId, dateKey);
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);

    try {
      return await _db.runTransaction<LedgerWrite>((Transaction transaction) async {
        final LapDaySnapshot day = await _read(
          transaction: transaction,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );

        // One rewarded ladder per day: after settling, answers pay nothing.
        if (day.lap.quizSettled) {
          return LedgerWrite(
            lap: day.lap,
            child: day.child,
            awards: const <LapAward>[],
          );
        }

        final LapAward award = LapAward.quizAnswer(questionId: questionId, xp: xp);
        final LapState next = day.lap.copyWith(
          quizScore: _atLeast(day.lap.quizScore, score),
          quizCorrectCount: _atLeast(day.lap.quizCorrectCount, correctCount),
          xpEarned: day.lap.xpEarned + award.xp,
          coinsEarned: day.lap.coinsEarned + award.coins,
        );
        final ChildProgress child = day.child
            .adding(xp: award.xp, coins: award.coins)
            .withLastActive(dateKey);

        final PayResult paid = await _commit(
          transaction: transaction,
          creating: day.creating,
          lapRef: lapRef,
          childRef: childRef,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          lap: next,
          child: child,
          awards: <LapAward>[award],
          completedNow: false,
        );
        return LedgerWrite(lap: paid.lap, child: paid.child, awards: paid.written);
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  /// Close today's ladder: pay the finish bonus (+ perfect bonus on 15/15) and
  /// mark the quiz settled so no second ladder can be rewarded today.
  /// Idempotent — a second call pays nothing.
  Future<LedgerWrite> settleQuiz({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required int score,
    required int correctCount,
    required bool perfect,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef = _lapRef(childId, dateKey);
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);

    try {
      return await _db.runTransaction<LedgerWrite>((Transaction transaction) async {
        final LapDaySnapshot day = await _read(
          transaction: transaction,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );

        if (day.lap.quizSettled) {
          return LedgerWrite(
            lap: day.lap,
            child: day.child,
            awards: const <LapAward>[],
          );
        }

        final List<LapAward> awards = <LapAward>[
          const LapAward.quizFinish(),
          if (perfect) const LapAward.quizPerfect(),
        ];

        int xp = 0;
        int coins = 0;
        for (final LapAward award in awards) {
          xp += award.xp;
          coins += award.coins;
        }

        final LapState next = day.lap.copyWith(
          quizDone: true,
          quizSettled: true,
          quizScore: _atLeast(day.lap.quizScore, score),
          quizCorrectCount: _atLeast(day.lap.quizCorrectCount, correctCount),
          xpEarned: day.lap.xpEarned + xp,
          coinsEarned: day.lap.coinsEarned + coins,
        );
        final ChildProgress child = day.child
            .adding(xp: xp, coins: coins)
            .withQuizCompleted()
            .withLastActive(dateKey);

        final PayResult paid = await _commit(
          transaction: transaction,
          creating: day.creating,
          lapRef: lapRef,
          childRef: childRef,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          lap: next,
          child: child,
          awards: awards,
          completedNow: false,
        );
        return LedgerWrite(lap: paid.lap, child: paid.child, awards: paid.written);
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  // ------------------------------------------------------------------- games

  /// Record one finished game session (Phase 4).
  ///
  /// Money is decided here, not by the UI: the first two *distinct* game kinds
  /// of the lap day pay 15 XP / 10 coins each (`GameRules`), everything after
  /// that is practice — it still bumps `game.sessions` (so the parent and the
  /// Brain Score see the effort) but pays nothing and writes no ledger line.
  Future<LedgerWrite> completeGame({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required String gameId,
    required int score,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef = _lapRef(childId, dateKey);
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);

    try {
      return await _db.runTransaction<LedgerWrite>((Transaction transaction) async {
        final LapDaySnapshot day = await _read(
          transaction: transaction,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );

        final bool alreadyPaidKind = day.lap.gamePaidKinds.contains(gameId);
        final int paidToday = day.lap.gamePaidKinds.length;
        final int xp = GameRules.xpFor(
          paidToday: paidToday,
          alreadyPaidKind: alreadyPaidKind,
        );
        final int coins = GameRules.coinsFor(
          paidToday: paidToday,
          alreadyPaidKind: alreadyPaidKind,
        );

        final List<LapAward> awards = <LapAward>[
          if (xp > 0) LapAward.gamePlayed(gameId: gameId, xp: xp),
        ];

        final int sessions = day.lap.gameSessions + 1;
        final int best =
            score > day.lap.gameBestScore ? score : day.lap.gameBestScore;
        final LapState next = day.lap.copyWith(
          gameDone: true,
          gameSessions: sessions > GameRules.maxSessionsPerDay
              ? GameRules.maxSessionsPerDay
              : sessions,
          gamePaidKinds: xp > 0
              ? List<String>.unmodifiable(<String>[...day.lap.gamePaidKinds, gameId])
              : day.lap.gamePaidKinds,
          gameBestScore: best,
          xpEarned: day.lap.xpEarned + xp,
          coinsEarned: day.lap.coinsEarned + coins,
        );
        final ChildProgress child = day.child
            .adding(xp: xp, coins: coins)
            .withGamePlayed()
            .withLastActive(dateKey);

        final PayResult paid = await _commit(
          transaction: transaction,
          creating: day.creating,
          lapRef: lapRef,
          childRef: childRef,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          lap: next,
          child: child,
          awards: awards,
          completedNow: false,
        );
        return LedgerWrite(lap: paid.lap, child: paid.child, awards: paid.written);
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  // --------------------------------------------------------------- practice

  /// One spaced-repetition card (Phase 5): 2 XP, no coins, at most
  /// `AppConfig.practiceXpPerDay` a day. The ledger id contains the card id, so
  /// re-reviewing the same card the same day pays once.
  Future<LedgerWrite> awardPractice({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
    required String cardId,
  }) async {
    final DocumentReference<Map<String, dynamic>> lapRef = _lapRef(childId, dateKey);
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);

    try {
      return await _db.runTransaction<LedgerWrite>((Transaction transaction) async {
        final LapDaySnapshot day = await _read(
          transaction: transaction,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          taskIds: taskIds,
          classLevel: classLevel,
          medium: medium,
        );

        if (day.lap.practiceXp >= AppConfig.practiceXpPerDay) {
          return LedgerWrite(
            lap: day.lap,
            child: day.child,
            awards: const <LapAward>[],
          );
        }

        final LapAward award = LapAward.practice(cardId);
        final LapState next = day.lap.copyWith(
          practiceXp: day.lap.practiceXp + award.xp,
          xpEarned: day.lap.xpEarned + award.xp,
        );
        final ChildProgress child = day.child
            .adding(xp: award.xp)
            .withLastActive(dateKey);

        final PayResult paid = await _commit(
          transaction: transaction,
          creating: day.creating,
          lapRef: lapRef,
          childRef: childRef,
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          lap: next,
          child: child,
          awards: <LapAward>[award],
          completedNow: false,
        );
        return LedgerWrite(lap: paid.lap, child: paid.child, awards: paid.written);
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  // ------------------------------------------------------------ coin sink

  /// Buy one Pit Stop Pass: 150 coins, max two held (Phase 6, the only
  /// functional coin sink in the game). One transaction, one ledger line, and a
  /// second tap on the same day cannot buy twice.
  Future<PassPurchase> buyPitStopPass({
    required String parentUid,
    required String childId,
    required String dateKey,
  }) async {
    final DocumentReference<Map<String, dynamic>> childRef = _childRef(parentUid, childId);
    final LapAward award = const LapAward.passPurchase();
    final DocumentReference<Map<String, dynamic>> eventRef =
        _db.collection('pointEvents').doc(award.eventId(childId, dateKey));

    try {
      return await _db.runTransaction<PassPurchase>((Transaction transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> childSnap =
            await transaction.get(childRef);
        final DocumentSnapshot<Map<String, dynamic>> eventSnap =
            await transaction.get(eventRef);

        if (!childSnap.exists) {
          throw const AppFailure(FailureKind.unknown, debugCode: 'child-missing');
        }

        final ChildProgress child =
            ChildProgress.fromMap(childSnap.data() ?? <String, dynamic>{});

        if (eventSnap.exists ||
            !PitStopPass.canBuy(coins: child.coins, held: child.passes)) {
          return PassPurchase(child: child, bought: false);
        }

        final ChildProgress next = child
            .adding(coins: -PitStopPass.priceCoins)
            .withPasses(child.passes + 1)
            .withLastActive(dateKey);

        final Map<String, dynamic> event = award.toMap(
          parentUid: parentUid,
          childId: childId,
          dateKey: dateKey,
          streakDay: child.streakCurrent,
        );
        event['createdAt'] = FieldValue.serverTimestamp();
        transaction.set(eventRef, event);

        final Map<String, dynamic> childData = next.toMap();
        childData['updatedAt'] = FieldValue.serverTimestamp();
        transaction.update(childRef, childData);

        return PassPurchase(child: next, bought: true);
      });
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }

  // ------------------------------------------------------------------ shared

  /// Reads both documents the transaction needs and rebuilds the day.
  Future<LapDaySnapshot> _read({
    required Transaction transaction,
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
  }) async {
    final DocumentSnapshot<Map<String, dynamic>> lapSnap =
        await transaction.get(_lapRef(childId, dateKey));
    final DocumentSnapshot<Map<String, dynamic>> childSnap =
        await transaction.get(_childRef(parentUid, childId));

    if (!childSnap.exists) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'child-missing');
    }

    final ChildProgress child =
        ChildProgress.fromMap(childSnap.data() ?? <String, dynamic>{});
    final LapState lap = lapSnap.exists
        ? LapState.fromMap(lapSnap.data() ?? <String, dynamic>{})
        : LapState.empty(
            parentUid: parentUid,
            childId: childId,
            dateKey: dateKey,
            taskIds: taskIds,
            classLevel: classLevel,
            medium: medium,
          );

    return LapDaySnapshot(lap: lap, child: child, creating: !lapSnap.exists);
  }

  /// Writes ledger lines + lap + child. **Every read happens before this call**,
  /// because Firestore transactions forbid a read after the first write.
  /// Write the ledger, the lap and the child — paying only for awards the
  /// ledger does not already hold.
  ///
  /// Returns the **effective** state: when a line already existed (a retried
  /// write, or a lap that was deleted and replayed) its points are removed from
  /// the child and the lap counters, so a duplicate can never mint XP without a
  /// ledger line to prove it.
  Future<PayResult> _commit({
    required Transaction transaction,
    required bool creating,
    required DocumentReference<Map<String, dynamic>> lapRef,
    required DocumentReference<Map<String, dynamic>> childRef,
    required String parentUid,
    required String childId,
    required String dateKey,
    required LapState lap,
    required ChildProgress child,
    required List<LapAward> awards,
    required bool completedNow,
  }) async {
    // Ledger rows can already exist if a previous attempt committed but the
    // client lost the response. Read them all up-front.
    final Map<String, DocumentReference<Map<String, dynamic>>> eventRefs =
        <String, DocumentReference<Map<String, dynamic>>>{};
    final Map<String, bool> eventExists = <String, bool>{};
    for (final LapAward award in awards) {
      final String eventId = award.eventId(childId, dateKey);
      final DocumentReference<Map<String, dynamic>> ref =
          _db.collection('pointEvents').doc(eventId);
      eventRefs[eventId] = ref;
      eventExists[eventId] = (await transaction.get(ref)).exists;
    }

    final PayResult paid = LapEngine.payOnlyNew(
      lap: lap,
      child: child,
      awards: awards,
      existingEventIds: <String>{
        for (final MapEntry<String, bool> entry in eventExists.entries)
          if (entry.value) entry.key,
      },
      childId: childId,
      dateKey: dateKey,
    );

    for (final LapAward award in paid.written) {
      final String eventId = award.eventId(childId, dateKey);
      final Map<String, dynamic> event = award.toMap(
        parentUid: parentUid,
        childId: childId,
        dateKey: dateKey,
        streakDay: paid.child.streakCurrent,
      );
      event['createdAt'] = FieldValue.serverTimestamp();
      transaction.set(eventRefs[eventId]!, event);
    }

    final bool stampCompleted = completedNow && paid.written.isNotEmpty;
    final Map<String, dynamic> lapData = paid.lap.toMap();
    lapData['updatedAt'] = FieldValue.serverTimestamp();
    if (creating) {
      lapData['createdAt'] = FieldValue.serverTimestamp();
    }
    if (stampCompleted) {
      lapData['completedAt'] = FieldValue.serverTimestamp();
    }
    // merge: true keeps `createdAt` (and anything a later phase adds) intact
    // when this is an update instead of a create.
    transaction.set(lapRef, lapData, SetOptions(merge: true));

    final Map<String, dynamic> childData = paid.child.toMap();
    childData['updatedAt'] = FieldValue.serverTimestamp();
    transaction.update(childRef, childData);

    return paid;
  }

  static int _atLeast(int a, int b) => a > b ? a : b;
}

/// Result of a shop purchase: the updated child and whether it went through.
class PassPurchase {
  const PassPurchase({required this.child, required this.bought});

  final ChildProgress child;
  final bool bought;
}

/// The two documents one transaction works with, plus whether the lap exists.
class LapDaySnapshot {
  const LapDaySnapshot({
    required this.lap,
    required this.child,
    required this.creating,
  });

  final LapState lap;
  final ChildProgress child;
  final bool creating;
}
