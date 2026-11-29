import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/reminders/domain/reminder_plan.dart';

/// Every expectation is worked by hand in IST and written as the UTC instant that
/// corresponds to it. IST is a fixed +05:30 with no DST, so no hour is ambiguous —
/// which is exactly why the reminder clock is pinned to IST, not the device zone.
///
/// 07:30 IST = 02:00 UTC. 20:30 IST = 15:00 UTC. 05:30 IST = 00:00 UTC.
void main() {
  group('nextAtIst', () {
    test('from 05:30 IST, 07:30 IST is the same morning', () {
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 29, 0, 0), 7 * 60 + 30),
        DateTime.utc(2026, 11, 29, 2, 0),
      );
    });

    test('exactly at 07:30 IST it moves to tomorrow (strictly after)', () {
      // Otherwise re-scheduling at the boundary would fire instantly.
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 29, 2, 0), 7 * 60 + 30),
        DateTime.utc(2026, 11, 30, 2, 0),
      );
    });

    test('one minute after 07:30 IST it is tomorrow', () {
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 29, 2, 1), 7 * 60 + 30),
        DateTime.utc(2026, 11, 30, 2, 0),
      );
    });

    test('late evening IST rolls over the calendar day', () {
      // 2026-11-29T18:00Z = 23:30 IST on the 29th -> 02:00Z on the 30th.
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 29, 18, 0), 7 * 60 + 30),
        DateTime.utc(2026, 11, 30, 2, 0),
      );
    });

    test('across a month boundary', () {
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 30, 18, 0), 7 * 60 + 30),
        DateTime.utc(2026, 12, 1, 2, 0),
      );
    });

    test('across a leap day', () {
      // 2028 is a leap year: 28 Feb 23:30 IST -> 29 Feb 07:30 IST.
      expect(
        ReminderPlan.nextAtIst(DateTime.utc(2028, 2, 28, 18, 0), 7 * 60 + 30),
        DateTime.utc(2028, 2, 29, 2, 0),
      );
    });

    test('the result is always in the future', () {
      for (int hour = 0; hour < 24; hour++) {
        final DateTime now = DateTime.utc(2026, 11, 29, hour);
        expect(ReminderPlan.nextAtIst(now, 7 * 60 + 30).isAfter(now), isTrue,
            reason: 'hour $hour');
      }
    });

    test('the result is always 07:30 on the IST wall clock', () {
      for (int hour = 0; hour < 24; hour++) {
        final DateTime next =
            ReminderPlan.nextAtIst(DateTime.utc(2026, 11, 29, hour), 7 * 60 + 30);
        final DateTime ist = next.add(ReminderPlan.ist);
        expect(ist.hour, 7, reason: 'hour $hour');
        expect(ist.minute, 30, reason: 'hour $hour');
      }
    });
  });

  group('morning slot', () {
    test('carries a stable id so re-scheduling replaces, not stacks', () {
      final ReminderSlot slot = ReminderPlan.morning(DateTime.utc(2026, 11, 29, 1));
      expect(slot.id, ReminderSlot.idMorning);
      expect(slot.kind, ReminderSlot.kindMorning);
      expect(slot.atUtc, DateTime.utc(2026, 11, 29, 2, 0));
    });
  });

  group('lastCall slot', () {
    test('exists only when exactly one component is left', () {
      // 2026-11-29T06:00Z = 11:30 IST, same lap day.
      final DateTime now = DateTime.utc(2026, 11, 29, 6, 0);
      expect(
        ReminderPlan.lastCall(nowUtc: now, componentsLeft: 1, lapDone: false)!.atUtc,
        DateTime.utc(2026, 11, 29, 15, 0), // 20:30 IST
      );
      expect(ReminderPlan.lastCall(nowUtc: now, componentsLeft: 0, lapDone: false), isNull);
      expect(ReminderPlan.lastCall(nowUtc: now, componentsLeft: 2, lapDone: false), isNull);
      expect(ReminderPlan.lastCall(nowUtc: now, componentsLeft: 3, lapDone: false), isNull);
    });

    test('never fires when the lap is already done', () {
      expect(
        ReminderPlan.lastCall(
          nowUtc: DateTime.utc(2026, 11, 29, 6, 0),
          componentsLeft: 1,
          lapDone: true,
        ),
        isNull,
      );
    });

    test('is skipped once 20:30 IST has passed for this lap day', () {
      // 2026-11-29T16:00Z = 21:30 IST: the next 20:30 belongs to tomorrow's lap.
      expect(
        ReminderPlan.lastCall(
          nowUtc: DateTime.utc(2026, 11, 29, 16, 0),
          componentsLeft: 1,
          lapDone: false,
        ),
        isNull,
      );
    });

    test('at exactly 20:30 IST it is skipped, not fired immediately', () {
      expect(
        ReminderPlan.lastCall(
          nowUtc: DateTime.utc(2026, 11, 29, 15, 0),
          componentsLeft: 1,
          lapDone: false,
        ),
        isNull,
      );
    });

    test('it uses its own id, so a last call cannot replace the morning nudge', () {
      expect(ReminderSlot.idLastCall, isNot(ReminderSlot.idMorning));
    });
  });

  group('istDayKey', () {
    test('uses the IST date, not the UTC date', () {
      expect(ReminderPlan.istDayKey(DateTime.utc(2026, 11, 28, 19, 0)), '20261129');
      expect(ReminderPlan.istDayKey(DateTime.utc(2026, 11, 28, 18, 0)), '20261128');
    });

    test('pads single-digit months and days', () {
      expect(ReminderPlan.istDayKey(DateTime.utc(2027, 1, 4, 6, 0)), '20270104');
    });
  });
}
