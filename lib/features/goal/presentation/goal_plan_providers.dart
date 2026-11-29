import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/prefs_service.dart';
import '../../lap/domain/lap_day.dart';
import '../../lap/presentation/lap_providers.dart';
import '../domain/goal_pack.dart';
import '../domain/goal_plan.dart';
import '../domain/placement.dart';
import 'goal_providers.dart';

/// The learner's chosen goal, read from device storage.
///
/// Deliberately device-local: there is no `learners/{uid}` document until V2.6,
/// so this build never writes a new Firestore collection — a goal is cheap to
/// re-pick and a lost preference is not data loss (docs/V2-JOURNEYS.md §3.3).
class GoalSelection {
  const GoalSelection({
    this.goalId,
    this.startDateKey,
    this.targetDateKey,
    this.placementLevel,
    this.placementDateKey,
  });

  final String? goalId;
  final String? startDateKey;
  final String? targetDateKey;
  final PlacementLevel? placementLevel;
  final String? placementDateKey;

  bool get hasGoal => (goalId ?? '').isNotEmpty;

  bool get hasTarget => (targetDateKey ?? '').isNotEmpty;

  /// A goal without a target date cannot produce a plan yet.
  bool get needsTarget => hasGoal && !hasTarget;

  /// Placement is once per lap day, so the level cannot be farmed by retaking
  /// it until a high score appears (docs/V2-JOURNEYS.md §4.1).
  bool takenPlacementOn(String dateKey) =>
      placementLevel != null && placementDateKey == dateKey;
}

/// Reads and writes [PrefsService]. A plain class so a unit test can build one
/// without a ProviderContainer.
class GoalSelectionStore {
  const GoalSelectionStore(this._prefs);

  final PrefsService _prefs;

  GoalSelection read() {
    final String? rawLevel = _prefs.goalPlacementLevel;
    return GoalSelection(
      goalId: _prefs.goalId,
      startDateKey: _prefs.goalStartKey,
      targetDateKey: _prefs.goalTargetKey,
      placementLevel:
          rawLevel == null || rawLevel.isEmpty ? null : PlacementLevelX.fromKey(rawLevel),
      placementDateKey: _prefs.goalPlacementKey,
    );
  }

  /// Choosing a (new) goal resets its target and its placement: a plan for goal
  /// B must never inherit goal A's exam date or level.
  Future<void> setGoal(String goalId, String startDateKey) async {
    await _prefs.clearGoal();
    await _prefs.setGoalId(goalId);
    await _prefs.setGoalStartKey(startDateKey);
  }

  Future<void> setTarget(String targetDateKey) =>
      _prefs.setGoalTargetKey(targetDateKey);

  Future<void> setPlacement(PlacementLevel level, String dateKey) async {
    await _prefs.setGoalPlacementLevel(level.key);
    await _prefs.setGoalPlacementKey(dateKey);
  }

  Future<void> clear() => _prefs.clearGoal();
}

class GoalSelectionController extends StateNotifier<GoalSelection> {
  GoalSelectionController(this._store, this._todayKey) : super(_store.read());

  final GoalSelectionStore _store;
  final String _todayKey;

  Future<void> chooseGoal(String goalId) async {
    await _store.setGoal(goalId, _todayKey);
    state = _store.read();
  }

  Future<void> chooseTarget(String targetDateKey) async {
    await _store.setTarget(targetDateKey);
    state = _store.read();
  }

  Future<void> recordPlacement(PlacementLevel level) async {
    await _store.setPlacement(level, _todayKey);
    state = _store.read();
  }

  Future<void> reset() async {
    await _store.clear();
    state = _store.read();
  }
}

final Provider<GoalSelectionStore> goalSelectionStoreProvider =
    Provider<GoalSelectionStore>((ref) {
  return GoalSelectionStore(ref.watch(prefsServiceProvider));
});

/// Today's lap key, synchronous: a goal screen must not flicker while a stream
/// warms up. The key only changes at the 04:00 IST boundary, and the screens are
/// rebuilt whenever they are opened.
final Provider<String> goalTodayKeyProvider = Provider<String>((ref) {
  final DateTime Function() clock = ref.watch(clockProvider);
  return LapDay.keyFor(clock());
});

final StateNotifierProvider<GoalSelectionController, GoalSelection>
    goalSelectionProvider =
    StateNotifierProvider<GoalSelectionController, GoalSelection>((ref) {
  return GoalSelectionController(
    ref.watch(goalSelectionStoreProvider),
    ref.watch(goalTodayKeyProvider),
  );
});

/// The plan for the chosen goal, or a specific reason it cannot be built.
///
/// Derived, never stored: opening the app on day 12 recomputes the same plan
/// from (start, target, pack), so a cached plan can never disagree with the
/// pack's content.
final FutureProvider<GoalPlanResult> goalPlanProvider =
    FutureProvider<GoalPlanResult>((ref) async {
  if (!AppConfig.goalPacksEnabled) {
    return const GoalPlanResult.pleaseChoose();
  }
  final GoalSelection selection = ref.watch(goalSelectionProvider);
  if (!selection.hasGoal) return const GoalPlanResult.pleaseChoose();
  if (selection.needsTarget) return const GoalPlanResult.pleaseSetTarget();

  final String goalId = selection.goalId!;
  final GoalPack? pack = await ref.watch(goalPackProvider(goalId).future);
  if (pack == null) {
    return const GoalPlanResult(reason: GoalPlanResult.reasonPackMissing);
  }

  final (GoalPlan? plan, String? reason) = GoalPlanBuilder.build(
    pack: pack,
    startDateKey: selection.startDateKey ?? '',
    targetDateKey: selection.targetDateKey ?? '',
  );
  return GoalPlanResult(plan: plan, reason: reason);
});

/// What the plan screen renders: a plan, or the reason to show a specific copy.
class GoalPlanResult {
  const GoalPlanResult({this.plan, this.reason});

  const GoalPlanResult.pleaseChoose()
      : plan = null,
        reason = reasonNoGoal;

  const GoalPlanResult.pleaseSetTarget()
      : plan = null,
        reason = reasonNeedTarget;

  static const String reasonNoGoal = 'no-goal';
  static const String reasonNeedTarget = 'need-target';
  static const String reasonPackMissing = 'pack-missing';

  final GoalPlan? plan;
  final String? reason;

  bool get hasPlan => plan != null;
}
