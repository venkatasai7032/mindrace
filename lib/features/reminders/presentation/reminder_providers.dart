import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/prefs_service.dart';
import '../../lap/presentation/lap_providers.dart';
import '../data/reminder_scheduler.dart';
import '../domain/reminder_plan.dart';

/// The OS adapter. `NoopReminderScheduler` by default — see the long comment in
/// reminder_scheduler.dart for why no plugin is bundled yet.
final Provider<ReminderScheduler> reminderSchedulerProvider =
    Provider<ReminderScheduler>((ref) => const NoopReminderScheduler());

/// On/off, device-local, default OFF.
///
/// A reminder is a notification: consent first, and the parent's device is the
/// one that buzzes. Defaulting to on would be exactly the dark pattern
/// docs/PHASE10-GROWTH.md bans.
class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.lastScheduledKey});

  final bool enabled;

  /// The IST day key the reminder was last queued for, so the app does not
  /// re-queue on every launch (and does not let a pending pair stack up).
  final String? lastScheduledKey;
}

final StateNotifierProvider<ReminderController, ReminderSettings>
    reminderSettingsProvider =
    StateNotifierProvider<ReminderController, ReminderSettings>((ref) {
  return ReminderController(
    ref.watch(prefsServiceProvider),
    ref.watch(reminderSchedulerProvider),
  );
});

class ReminderController extends StateNotifier<ReminderSettings> {
  ReminderController(this._prefs, this._scheduler)
      : super(ReminderSettings(
          enabled: _prefs.remindersEnabled,
          lastScheduledKey: _prefs.reminderScheduledKey,
        ));

  final PrefsService _prefs;
  final ReminderScheduler _scheduler;

  /// Turns reminders on and queues the next slot. Returns false when the platform
  /// refused, in which case the toggle stays OFF — a switch that shows "on" with
  /// nothing queued is a lie the user only discovers by missing a day.
  Future<bool> enable(DateTime nowUtc, {int componentsLeft = 3, bool lapDone = false}) async {
    if (!AppConfig.remindersEnabled) return false;
    final bool ok = await _queue(nowUtc, componentsLeft: componentsLeft, lapDone: lapDone);
    if (!ok) return false;
    await _prefs.setRemindersEnabled(true);
    state = ReminderSettings(enabled: true, lastScheduledKey: state.lastScheduledKey);
    return true;
  }

  Future<void> disable() async {
    await _scheduler.cancelAll();
    await _prefs.setRemindersEnabled(false);
    // Removed, not written as '': `reminderScheduledKey` reads null for "never
    // scheduled", and an empty string is a second representation of the same
    // fact (the test asserts the null so the two cannot drift apart).
    await _prefs.clearReminderScheduledKey();
    state = const ReminderSettings(enabled: false, lastScheduledKey: null);
  }

  /// Queue today's slots. Safe to call on every launch: ids replace, and a day
  /// already scheduled is skipped.
  Future<bool> refresh(
    DateTime nowUtc, {
    int componentsLeft = 3,
    bool lapDone = false,
  }) async {
    if (!state.enabled) return false;
    return _queue(nowUtc, componentsLeft: componentsLeft, lapDone: lapDone);
  }

  Future<bool> _queue(
    DateTime nowUtc, {
    required int componentsLeft,
    required bool lapDone,
  }) async {
    final ReminderSlot morning = ReminderPlan.morning(nowUtc);
    final bool ok = await _scheduler.schedule(morning);

    final ReminderSlot? lastCall = ReminderPlan.lastCall(
      nowUtc: nowUtc,
      componentsLeft: componentsLeft,
      lapDone: lapDone,
    );
    if (lastCall == null) {
      // A stale last-call from a previous day would fire for a finished lap.
      await _scheduler.cancel(ReminderSlot.idLastCall);
    } else {
      await _scheduler.schedule(lastCall);
    }

    if (ok) {
      final String key = ReminderPlan.istDayKey(morning.atUtc);
      await _prefs.setReminderScheduledKey(key);
      state = ReminderSettings(enabled: state.enabled, lastScheduledKey: key);
    }
    return ok;
  }
}

/// Components still open today, for the last-call decision.
final Provider<({int left, bool done})> reminderLapStateProvider =
    Provider<({int left, bool done})>((ref) {
  final int done = ref.watch(todayLapProvider).value?.completedTaskIds.length ?? 0;
  final int total = ref.watch(todayTasksProvider).length;
  // An EMPTY catalog is "unknown", not "nothing left": the catalog loads async, so
  // a cold start has total == 0. Reporting done: true there would cancel the
  // pending 20:30 nudge on every launch, which is the one bug this provider must
  // not have.
  if (total <= 0) return (left: AppConfig.dailyTaskCount, done: false);
  final int left = total - done;
  return (left: left < 0 ? 0 : left, done: left <= 0);
});
