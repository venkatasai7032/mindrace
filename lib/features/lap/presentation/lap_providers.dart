import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/app_providers.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/session_provider.dart';
import '../data/daily_task_catalog.dart';
import '../data/lap_repository.dart';
import '../domain/lap_day.dart';
import '../domain/lap_engine.dart';
import '../domain/lap_state.dart';

/// Firestore gateway for the lap engine.
final Provider<LapRepository> lapRepositoryProvider = Provider<LapRepository>(
  (ref) => LapRepository(ref.watch(firestoreProvider)),
);

/// Injectable clock. Tests override it to sit at 03:59:59 IST and prove the day
/// does not flip; on a device it is just `DateTime.now`.
final Provider<DateTime Function()> clockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// The 10-habit pool (bundled JSON today, CDN in Phase 8).
final FutureProvider<DailyTaskCatalog> dailyTaskCatalogProvider =
    FutureProvider<DailyTaskCatalog>(
  (ref) => DailyTaskCatalog.load(remote: ref.watch(contentSourceProvider)),
);

/// Today's lap day (`yyyyMMdd` on the 04:00 IST clock).
///
/// Emits immediately, then re-emits at the next 04:00 boundary, so a phone left
/// open overnight rolls over to the new lap by itself.
final StreamProvider<String> todayKeyProvider = StreamProvider<String>((ref) {
  final DateTime Function() clock = ref.watch(clockProvider);

  Stream<String> lapDays() async* {
    yield LapDay.keyFor(clock());
    while (true) {
      await Future<void>.delayed(LapDay.untilNextLap(clock()));
      yield LapDay.keyFor(clock());
    }
  }

  return lapDays();
});

/// The four child fields the lap documents depend on.
///
/// Returned as a **record** on purpose: records compare structurally, so an XP
/// or streak change (which rewrites the child document and therefore rebuilds
/// this provider) produces an equal value, and Riverpod does not notify the
/// dependents. Result: ticking a task does not tear down and rebuild the lap
/// listener, which would otherwise flicker the ring back to 0/3 every time.
typedef LapTarget = ({String childId, String parentUid, int classLevel, String medium});

final Provider<LapTarget?> lapTargetProvider = Provider<LapTarget?>((ref) {
  final ChildProfile? child = ref.watch(activeChildProvider);
  if (child == null) return null;
  return (
    childId: child.childId,
    parentUid: child.parentUid,
    classLevel: child.classLevel,
    medium: child.medium,
  );
});

/// Today's three habits for the active racer (deterministic per child + day).
final Provider<List<DailyTask>> todayTasksProvider = Provider<List<DailyTask>>((ref) {
  final DailyTaskCatalog? catalog = ref.watch(dailyTaskCatalogProvider).value;
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;

  if (catalog == null || target == null || dateKey == null) {
    return const <DailyTask>[];
  }
  return catalog.pick(childId: target.childId, dateKey: dateKey);
});

/// Today's lap document (or an empty lap when nothing has been written yet).
final StreamProvider<LapState?> todayLapProvider = StreamProvider<LapState?>((ref) {
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;
  final List<DailyTask> tasks = ref.watch(todayTasksProvider);

  if (target == null || dateKey == null || tasks.isEmpty) {
    return Stream<LapState?>.value(null);
  }

  return ref.watch(lapRepositoryProvider).watchLap(
        parentUid: target.parentUid,
        childId: target.childId,
        dateKey: dateKey,
        taskIds: tasks.map((DailyTask task) => task.id).toList(growable: false),
        classLevel: target.classLevel,
        medium: target.medium,
      );
});

/// Call `completeTask(taskId)` from a button. Returns the transition so the
/// caller can celebrate the lap bonus; throws `AppFailure` on network errors.
typedef CompleteTaskAction = Future<LapTransition> Function(String taskId);

final Provider<CompleteTaskAction> completeTaskProvider =
    Provider<CompleteTaskAction>((ref) {
  return (String taskId) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    final List<DailyTask> tasks = ref.read(todayTasksProvider);

    if (target == null || dateKey == null || tasks.isEmpty) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'lap-not-ready');
    }

    return ref.read(lapRepositoryProvider).completeTask(
          parentUid: target.parentUid,
          childId: target.childId,
          dateKey: dateKey,
          taskIds: tasks.map((DailyTask task) => task.id).toList(growable: false),
          classLevel: target.classLevel,
          medium: target.medium,
          taskId: taskId,
        );
  };
});
