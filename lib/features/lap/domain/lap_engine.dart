import '../../../core/config/app_config.dart';
import '../../progress/domain/pit_stop_pass.dart';
import 'child_progress.dart';
import 'lap_state.dart';
import 'streak_rules.dart';

/// The result of "pay only what is not already in the ledger".
///
/// `awards` is what the engine *wants* to pay; [written] is what the ledger is
/// still missing. If a line already exists (a retried write, or a lap document
/// that was deleted and replayed), its XP and coins are taken back out of the
/// child totals and the lap counters — otherwise a delete-and-retry loop would
/// mint points with no ledger line to prove it.
class PayResult {
  const PayResult({required this.lap, required this.child, required this.written});

  final LapState lap;
  final ChildProgress child;
  final List<LapAward> written;
}

/// One line in the append-only points ledger (`pointEvents/{eventId}`).
///
/// The ledger exists so that a disputed day can be replayed line by line
/// ("Amma, I did finish it") and so that Phase 7 can reconcile
/// `sum(pointEvents.xp) == children.xp`. Amounts come from the earn table in
/// `docs/00-product-spec.md` §7.1 and are validated again in `firestore.rules`,
/// so a modified APK cannot invent a bigger award.
class LapAward {
  const LapAward({
    required this.kind,
    required this.refId,
    required this.xp,
    required this.coins,
  });

  static const String kindTask = 'task';
  static const String kindLapBonus = 'lap_bonus';
  static const String kindStreakBonus = 'streak_bonus';
  static const String kindQuizAnswer = 'quiz_answer';
  static const String kindQuizFinish = 'quiz_finish';
  static const String kindQuizPerfect = 'quiz_perfect';
  static const String kindGamePlayed = 'game_played';
  static const String kindPractice = 'practice';
  static const String kindPassPurchase = 'pass_purchase';

  /// `task` | `lap_bonus` | `streak_bonus` (quiz/game kinds arrive in Phase 3/4).
  final String kind;

  /// Task id, or the literal `lap` / `streak`.
  final String refId;

  final int xp;
  final int coins;

  /// 10 XP / 5 coins — earn table row "Daily task completed".
  const LapAward.task(String taskId)
      : kind = kindTask,
        refId = taskId,
        xp = AppConfig.taskXp,
        coins = AppConfig.taskCoins;

  /// 25 XP / 25 coins — earn table row "Lap complete bonus".
  const LapAward.lapBonus()
      : kind = kindLapBonus,
        refId = 'lap',
        xp = AppConfig.lapBonusXp,
        coins = AppConfig.lapBonusCoins;

  /// `+5 × min(streak, 7)` XP — earn table row "Streak bonus".
  const LapAward.streakBonus(int bonusXp)
      : kind = kindStreakBonus,
        refId = 'streak',
        xp = bonusXp,
        coins = 0;

  /// One correct quiz answer. The XP comes from `LadderRules` (10/20/40 by
  /// segment) — passed in so this file stays independent of the quiz feature.
  factory LapAward.quizAnswer({required String questionId, required int xp}) =>
      LapAward(
        kind: kindQuizAnswer,
        refId: questionId,
        xp: xp,
        coins: AppConfig.quizCoinsPerCorrect,
      );

  /// Finishing a ladder (banked, lost or won) — once per day.
  const LapAward.quizFinish()
      : kind = kindQuizFinish,
        refId = 'ladder',
        xp = AppConfig.quizFinishXp,
        coins = AppConfig.quizFinishCoins;

  /// 15/15 — once per day.
  const LapAward.quizPerfect()
      : kind = kindQuizPerfect,
        refId = 'perfect',
        xp = AppConfig.quizPerfectXp,
        coins = AppConfig.quizPerfectCoins;

  /// One paid game session (Phase 4): 15 XP / 10 coins, at most two a day and
  /// at most one per game kind. `gameId` is `memory` | `sequence` |
  /// `quick_maths`, which is also the ledger `refId`.
  factory LapAward.gamePlayed({required String gameId, required int xp}) =>
      LapAward(
        kind: kindGamePlayed,
        refId: gameId,
        xp: xp,
        coins: AppConfig.gameCoins,
      );

  /// One spaced-repetition card (Phase 5): 25% of a correct answer = 2 XP,
  /// never coins, capped at `AppConfig.practiceXpPerDay` by the lap document.
  const LapAward.practice(String cardId)
      : kind = kindPractice,
        refId = cardId,
        xp = AppConfig.practiceXpPerCard,
        coins = 0;

  /// Coin sink (Phase 6): a Pit Stop Pass costs 150 coins, so the ledger line
  /// is negative. Nothing else in the app may lower `child.coins`, and
  /// `firestore.rules` says the same thing.
  const LapAward.passPurchase()
      : kind = kindPassPurchase,
        refId = 'pitstop',
        xp = 0,
        coins = -150;

  /// Deterministic id (data-model decision D2) — a retried write hits the same
  /// document instead of paying twice.
  String eventId(String childId, String dateKey) =>
      '${childId}_${dateKey}_${kind}_$refId';

  Map<String, dynamic> toMap({
    required String parentUid,
    required String childId,
    required String dateKey,
    required int streakDay,
  }) =>
      <String, dynamic>{
        'eventId': eventId(childId, dateKey),
        'parentUid': parentUid,
        'childId': childId,
        'dateKey': dateKey,
        'kind': kind,
        'refId': refId,
        'xp': xp,
        'coins': coins,
        'streakDay': streakDay,
        'source': 'client_txn',
      };
}

/// What one call to the engine produced: the new lap, the new child totals and
/// the ledger lines to write. An empty [awards] list means "nothing to do"
/// (already done, or an unknown task) — the repository then writes nothing.
class LapTransition {
  const LapTransition({
    required this.lap,
    required this.child,
    required this.awards,
    required this.completedNow,
  });

  final LapState lap;
  final ChildProgress child;
  final List<LapAward> awards;

  /// True only on the call that finished the lap (used to stamp `completedAt`
  /// and to show the celebration once).
  final bool completedNow;

  bool get changed => awards.isNotEmpty;

  factory LapTransition.noop({
    required LapState lap,
    required ChildProgress child,
  }) =>
      LapTransition(
        lap: lap,
        child: child,
        awards: const <LapAward>[],
        completedNow: false,
      );
}

/// What one transaction wrote: the new lap, the new child totals and the ledger
/// lines. Used by the quiz as well as the lap, so both report awards the same way.
class LedgerWrite {
  const LedgerWrite({
    required this.lap,
    required this.child,
    required this.awards,
  });

  final LapState lap;
  final ChildProgress child;
  final List<LapAward> awards;

  bool get changed => awards.isNotEmpty;

  int get xp {
    int total = 0;
    for (final LapAward award in awards) {
      total += award.xp;
    }
    return total;
  }

  int get coins {
    int total = 0;
    for (final LapAward award in awards) {
      total += award.coins;
    }
    return total;
  }
}

/// The daily economy, as pure functions.
///
/// Everything that decides *how much* a child earns happens here, in one place,
/// and is unit-tested in `test/lap/lap_engine_test.dart`. The Firestore
/// repository only persists the result, and the security rules only check that
/// the persisted numbers match the earn table. Three independent layers, one
/// source of truth.
///
/// Daily caps are structural rather than counted:
/// * tasks — a task id can be marked once, and the lap only holds
///   `AppConfig.dailyTaskCount` ids
/// * lap bonus — `bonusAwarded` flips once; after that the lap is `complete`
/// * streak bonus — only paid on the transition into `complete`
///
/// That means "run the same call twice" can never pay twice, which is what
/// lets the whole thing be retried safely on a flaky 3G connection.
class LapEngine {
  const LapEngine._();

  /// Phase 2 finishes a lap with the 3 habits. Phase 3 (quiz) and Phase 4
  /// (games) tighten this to "all three components" by flipping
  /// `AppConfig.lapRequiresQuizAndGame` — see docs/PHASE2-LAP-ENGINE.md.
  static bool isLapComplete(LapState lap) {
    if (!lap.tasksComplete) return false;
    if (!AppConfig.lapRequiresQuizAndGame) return true;
    return lap.quizDone && lap.gameDone;
  }

  /// Mark one daily task done and pay for it (+ lap bonus + streak bonus when
  /// this is the task that completes the lap).
  static LapTransition completeTask({
    required LapState lap,
    required ChildProgress child,
    required String taskId,
  }) {
    if (!lap.hasTask(taskId) || lap.isTaskDone(taskId)) {
      return LapTransition.noop(lap: lap, child: child);
    }

    final List<LapAward> awards = <LapAward>[LapAward.task(taskId)];

    LapState nextLap = lap.copyWith(
      completedTaskIds: <String>[...lap.completedTaskIds, taskId],
    );
    ChildProgress nextChild = child
        .adding(xp: AppConfig.taskXp, coins: AppConfig.taskCoins)
        .withLastActive(lap.dateKey);

    int lapXp = lap.xpEarned + AppConfig.taskXp;
    int lapCoins = lap.coinsEarned + AppConfig.taskCoins;

    bool completedNow = false;
    if (!lap.isComplete && isLapComplete(nextLap)) {
      completedNow = true;

      // 1) Lap bonus (once per day, structurally).
      awards.add(const LapAward.lapBonus());
      lapXp += AppConfig.lapBonusXp;
      lapCoins += AppConfig.lapBonusCoins;
      nextChild = nextChild.adding(
        xp: AppConfig.lapBonusXp,
        coins: AppConfig.lapBonusCoins,
      );

      // 2) Streak (once per day, because the lap can only complete once).
      final StreakOutcome streak = StreakRules.onLapCompleted(
        current: nextChild.streakCurrent,
        longest: nextChild.streakLongest,
        lastLapDateKey: nextChild.lastLapDateKey,
        lapDateKey: lap.dateKey,
        passes: nextChild.passes,
      );
      if (streak.incremented) {
        // A 7-day streak hands over a free Pit Stop Pass (max 2 held).
        final int passesAfter = PitStopPass.earnsFreePass(streak.current)
            ? PitStopPass.capHeld(streak.passes + 1)
            : streak.passes;
        nextChild = nextChild
            .withStreak(
              current: streak.current,
              longest: streak.longest,
              lastLapDateKey: streak.lastLapDateKey,
              passes: passesAfter,
            )
            .withLapCounted();

        final int streakXp = StreakRules.bonusXp(streak.current);
        if (streakXp > 0) {
          awards.add(LapAward.streakBonus(streakXp));
          lapXp += streakXp;
          nextChild = nextChild.adding(xp: streakXp);
        }
      }

      nextLap = nextLap.copyWith(
        status: LapStatus.complete,
        bonusAwarded: true,
      );
    }

    nextLap = nextLap.copyWith(xpEarned: lapXp, coinsEarned: lapCoins);

    return LapTransition(
      lap: nextLap,
      child: nextChild,
      awards: awards,
      completedNow: completedNow,
    );
  }

  /// Keep only the awards the ledger does not already hold, and take the
  /// duplicates back out of the counters.
  ///
  /// This is the belt to the ledger's braces: even if a lap document is deleted
  /// and re-created (Phase 9 gives parents a real delete), replaying the same
  /// task or the same quiz answer pays **nothing**, because its deterministic
  /// event id already exists.
  static PayResult payOnlyNew({
    required LapState lap,
    required ChildProgress child,
    required List<LapAward> awards,
    required Set<String> existingEventIds,
    required String childId,
    required String dateKey,
  }) {
    int duplicateXp = 0;
    int duplicateCoins = 0;
    final List<LapAward> written = <LapAward>[];

    for (final LapAward award in awards) {
      if (existingEventIds.contains(award.eventId(childId, dateKey))) {
        duplicateXp += award.xp;
        duplicateCoins += award.coins;
      } else {
        written.add(award);
      }
    }

    if (duplicateXp == 0 && duplicateCoins == 0) {
      return PayResult(lap: lap, child: child, written: written);
    }

    return PayResult(
      lap: lap.copyWith(
        xpEarned: lap.xpEarned - duplicateXp,
        coinsEarned: lap.coinsEarned - duplicateCoins,
      ),
      child: child.adding(xp: -duplicateXp, coins: -duplicateCoins),
      written: written,
    );
  }
}
