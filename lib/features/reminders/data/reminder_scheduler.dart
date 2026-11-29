import '../domain/reminder_plan.dart';

/// What the app asks of the OS. Deliberately tiny: two schedule calls and a
/// cancel, all keyed by a stable id.
///
/// There is NO plugin behind this yet, on purpose. `flutter_local_notifications`
/// is a native dependency: adding it changes the Android manifest, needs a
/// `POST_NOTIFICATIONS` permission request on Android 13+, and cannot be verified
/// in an environment that has no Flutter SDK. Shipping a half-wired plugin would
/// turn a compile error into a runtime crash on first launch.
///
/// So the SHAPE ships, tested, and the plugin arrives as one class behind this
/// interface — see docs/RELEASE-BUILD.md §4 for the exact wiring and manifest.
abstract class ReminderScheduler {
  /// Replace any pending reminder for [slot.id]. Returns false when the platform
  /// refused (permission denied, notifications off), so the UI can say so instead
  /// of pretending a reminder was set.
  Future<bool> schedule(ReminderSlot slot);

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// The default: holds nothing, claims nothing.
///
/// `schedule` returns **false** rather than true, because returning true would
/// let Settings render "reminder on" while the OS has nothing queued. A false
/// here is the honest answer and the UI is written to handle it.
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<bool> schedule(ReminderSlot slot) async => false;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

/// Remembers what the app WANTED to schedule, so the wiring can be tested and so
/// Settings can show the intent even when the OS refuses.
class InMemoryReminderScheduler implements ReminderScheduler {
  final Map<int, ReminderSlot> pending = <int, ReminderSlot>{};
  bool refuse = false;

  @override
  Future<bool> schedule(ReminderSlot slot) async {
    if (refuse) return false;
    pending[slot.id] = slot;
    return true;
  }

  @override
  Future<void> cancel(int id) async => pending.remove(id);

  @override
  Future<void> cancelAll() async => pending.clear();
}
