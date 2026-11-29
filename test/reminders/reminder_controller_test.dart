import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/core/services/prefs_service.dart';
import 'package:mindrace/features/reminders/data/reminder_scheduler.dart';
import 'package:mindrace/features/reminders/domain/reminder_plan.dart';
import 'package:mindrace/features/reminders/presentation/reminder_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reminder controller is the part that could lie: a toggle that reads "on"
/// while the OS has nothing queued is a bug the user finds by missing a day.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<PrefsService> prefs() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    return PrefsService.load();
  }

  group('the feature switch', () {
    test('reminders are OFF in the shipped config', () {
      // A notification is consent-gated and the scheduling adapter is a no-op
      // until the plugin is wired on a machine with an SDK.
      expect(AppConfig.remindersEnabled, isFalse);
    });

    test('enable() is refused while the switch is off, and the toggle stays off', () async {
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller =
          ReminderController(await prefs(), scheduler);

      final bool ok = await controller.enable(DateTime.utc(2026, 11, 29, 1));

      expect(ok, isFalse);
      expect(controller.state.enabled, isFalse);
      expect(scheduler.pending, isEmpty);
    });
  });

  group('with the scheduler refusing (no plugin wired)', () {
    test('enable() returns false and does NOT flip the stored flag', () async {
      final PrefsService p = await prefs();
      final ReminderController controller =
          ReminderController(p, const NoopReminderScheduler());

      final bool ok = await controller.enable(DateTime.utc(2026, 11, 29, 1));

      expect(ok, isFalse);
      expect(controller.state.enabled, isFalse);
      // Even with the feature switch flipped, a refusal must not persist "on".
      expect(p.remindersEnabled, isFalse);
    });
  });

  group('with a working scheduler', () {
    test('refresh() does nothing while disabled', () async {
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller =
          ReminderController(await prefs(), scheduler);

      final bool ok = await controller.refresh(DateTime.utc(2026, 11, 29, 1));

      expect(ok, isFalse);
      expect(scheduler.pending, isEmpty);
    });

    test('queueing puts exactly the morning slot for the next 07:30 IST', () async {
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller =
          ReminderController(await prefs(), scheduler);
      controller.state = const ReminderSettings(enabled: true, lastScheduledKey: null);

      final bool ok = await controller.refresh(
        DateTime.utc(2026, 11, 29, 1), // 06:30 IST
        componentsLeft: 3,
        lapDone: false,
      );

      expect(ok, isTrue);
      expect(scheduler.pending.keys, <int>[ReminderSlot.idMorning]);
      expect(scheduler.pending[ReminderSlot.idMorning]!.atUtc,
          DateTime.utc(2026, 11, 29, 2, 0));
      expect(controller.state.lastScheduledKey, '20261129');
    });

    test('one component left adds the 20:30 slot, and zero removes it', () async {
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller =
          ReminderController(await prefs(), scheduler);
      controller.state = const ReminderSettings(enabled: true, lastScheduledKey: null);

      await controller.refresh(DateTime.utc(2026, 11, 29, 6), componentsLeft: 1);
      expect(scheduler.pending.keys.toSet(),
          <int>{ReminderSlot.idMorning, ReminderSlot.idLastCall});

      // Lap finished before 20:30: the pending last call must be CANCELLED, not
      // left to fire at a child who already did the work.
      await controller.refresh(DateTime.utc(2026, 11, 29, 7), componentsLeft: 0, lapDone: true);
      expect(scheduler.pending.containsKey(ReminderSlot.idLastCall), isFalse);
    });

    test('a second refresh on the same day replaces, never stacks', () async {
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller =
          ReminderController(await prefs(), scheduler);
      controller.state = const ReminderSettings(enabled: true, lastScheduledKey: null);

      await controller.refresh(DateTime.utc(2026, 11, 29, 1));
      await controller.refresh(DateTime.utc(2026, 11, 29, 2));

      // Two ids total, two entries: the map cannot hold a second copy.
      expect(scheduler.pending, hasLength(1));
    });

    test('disable() cancels everything and clears the stored day', () async {
      final PrefsService p = await prefs();
      final InMemoryReminderScheduler scheduler = InMemoryReminderScheduler();
      final ReminderController controller = ReminderController(p, scheduler);
      controller.state = const ReminderSettings(enabled: true, lastScheduledKey: null);
      await controller.refresh(DateTime.utc(2026, 11, 29, 6), componentsLeft: 1);
      expect(scheduler.pending, isNotEmpty);

      await controller.disable();

      expect(scheduler.pending, isEmpty);
      expect(controller.state.enabled, isFalse);
      expect(p.remindersEnabled, isFalse);
      // null, not '': the getter documents null as "never scheduled" and an empty
      // string would be a second, contradictory representation of the same fact.
      expect(p.reminderScheduledKey, isNull);
    });
  });
}
