import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/utils/stable_random.dart';
import '../../lap/data/daily_task_catalog.dart';
import '../../lap/domain/lap_engine.dart';
import '../../lap/presentation/lap_providers.dart';
import '../domain/game_kind.dart';

/// Writes one finished session (paid or practice) to the lap + ledger.
typedef CompleteGame = Future<LedgerWrite> Function({
  required String gameId,
  required int score,
});

final Provider<CompleteGame> completeGameProvider = Provider<CompleteGame>((ref) {
  return ({required String gameId, required int score}) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    final List<DailyTask> tasks = ref.read(todayTasksProvider);
    if (target == null || dateKey == null) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'game-not-ready');
    }

    return ref.read(lapRepositoryProvider).completeGame(
          parentUid: target.parentUid,
          childId: target.childId,
          dateKey: dateKey,
          taskIds: tasks.map((DailyTask task) => task.id).toList(growable: false),
          classLevel: target.classLevel,
          medium: target.medium,
          gameId: gameId,
          score: score,
        );
  };
});

/// Deterministic daily seed per game: the same child gets the same board on a
/// reinstall, and a different board tomorrow.
final gameSeedProvider = Provider.family<int, GameKind>((ref, GameKind kind) {
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;
  if (target == null || dateKey == null) return 1;
  return stableHash('${target.childId}|$dateKey|game|${kind.id}');
});

/// How many paid sessions are left today (0–2) and whether this kind already
/// paid — the hub uses both to say "practice only" honestly.
final Provider<int> paidSessionsLeftProvider = Provider<int>((ref) {
  final int paid = ref.watch(todayLapProvider).value?.gamePaidKinds.length ?? 0;
  final int left = 2 - paid;
  return left < 0 ? 0 : left;
});
