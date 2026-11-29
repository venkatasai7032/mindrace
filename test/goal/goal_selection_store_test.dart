import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/services/prefs_service.dart';
import 'package:mindrace/features/goal/domain/placement.dart';
import 'package:mindrace/features/goal/presentation/goal_plan_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The goal selection is device-local state that survives restarts, so its
/// reset rules are the part that can silently break a learner's plan.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<PrefsService> emptyPrefs() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    return PrefsService.load();
  }

  group('GoalSelectionStore', () {
    test('an empty store has no goal and no target', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      final GoalSelection selection = store.read();

      expect(selection.hasGoal, isFalse);
      expect(selection.needsTarget, isFalse);
      expect(selection.placementLevel, isNull);
      expect(selection.takenPlacementOn('20261128'), isFalse);
    });

    test('choosing a goal stores it with the start day and sets needsTarget', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());

      await store.setGoal('police_constable', '20261128');
      final GoalSelection selection = store.read();

      expect(selection.goalId, 'police_constable');
      expect(selection.startDateKey, '20261128');
      expect(selection.hasGoal, isTrue);
      expect(selection.needsTarget, isTrue);
    });

    test('setting a target clears needsTarget', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      await store.setGoal('police_constable', '20261128');

      await store.setTarget('20270601');
      final GoalSelection selection = store.read();

      expect(selection.targetDateKey, '20270601');
      expect(selection.needsTarget, isFalse);
      expect(selection.hasTarget, isTrue);
    });

    test('switching goals drops the previous target and placement', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      await store.setGoal('police_constable', '20261101');
      await store.setTarget('20270601');
      await store.setPlacement(PlacementLevel.advanced, '20261101');

      await store.setGoal('group2', '20261128');
      final GoalSelection selection = store.read();

      // A plan for Group II must never inherit the Police exam date or level.
      expect(selection.goalId, 'group2');
      expect(selection.startDateKey, '20261128');
      expect(selection.targetDateKey, isNull);
      expect(selection.placementLevel, isNull);
      expect(selection.placementDateKey, isNull);
    });

    test('placement records its level and the day it was taken', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      await store.setGoal('police_constable', '20261128');

      await store.setPlacement(PlacementLevel.intermediate, '20261128');
      final GoalSelection selection = store.read();

      expect(selection.placementLevel, PlacementLevel.intermediate);
      expect(selection.placementDateKey, '20261128');
      // Once per lap day: today is used up, tomorrow is not.
      expect(selection.takenPlacementOn('20261128'), isTrue);
      expect(selection.takenPlacementOn('20261129'), isFalse);
    });

    test('an unknown stored level degrades to beginner, not a crash', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'goal.id': 'police_constable',
        'goal.placement_level': 'expert',
      });
      final GoalSelection selection =
          GoalSelectionStore(await PrefsService.load()).read();

      expect(selection.placementLevel, PlacementLevel.beginner);
    });

    test('clear() wipes everything', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      await store.setGoal('police_constable', '20261128');
      await store.setTarget('20270601');
      await store.setPlacement(PlacementLevel.beginner, '20261128');

      await store.clear();
      final GoalSelection selection = store.read();

      expect(selection.hasGoal, isFalse);
      expect(selection.targetDateKey, isNull);
      expect(selection.placementLevel, isNull);
    });
  });

  group('GoalSelectionController', () {
    test('chooseGoal, chooseTarget and recordPlacement refresh state', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      final GoalSelectionController controller =
          GoalSelectionController(store, '20261128');

      expect(controller.state.hasGoal, isFalse);

      await controller.chooseGoal('police_constable');
      expect(controller.state.hasGoal, isTrue);
      expect(controller.state.startDateKey, '20261128'); // the injected today
      expect(controller.state.needsTarget, isTrue);

      await controller.chooseTarget('20270601');
      expect(controller.state.hasTarget, isTrue);

      await controller.recordPlacement(PlacementLevel.advanced);
      expect(controller.state.placementLevel, PlacementLevel.advanced);
      expect(controller.state.takenPlacementOn('20261128'), isTrue);
    });

    test('reset() returns to a blank selection', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      final GoalSelectionController controller =
          GoalSelectionController(store, '20261128');
      await controller.chooseGoal('police_constable');
      await controller.chooseTarget('20270601');

      await controller.reset();

      expect(controller.state.hasGoal, isFalse);
      expect(controller.state.targetDateKey, isNull);
    });

    test('a second chooseGoal on the same day restarts the start key', () async {
      final GoalSelectionStore store = GoalSelectionStore(await emptyPrefs());
      final GoalSelectionController day1 =
          GoalSelectionController(store, '20261128');
      await day1.chooseGoal('police_constable');

      final GoalSelectionController day5 =
          GoalSelectionController(store, '20261202');
      await day5.chooseGoal('police_constable');

      // Re-choosing restarts the 30-day horizon from today, so the roadmap does
      // not begin in the past.
      expect(day5.state.startDateKey, '20261202');
    });
  });
}
