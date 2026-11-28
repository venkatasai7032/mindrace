import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/lap_day.dart';

/// Builds the UTC instant for a given **IST wall-clock** time.
/// India is UTC+05:30 all year, so this is exact.
DateTime ist(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).subtract(LapDay.istOffset);

void main() {
  group('lap day boundary (04:00 IST)', () {
    test('03:59 IST still belongs to yesterday', () {
      expect(LapDay.keyFor(ist(2026, 11, 28, 3, 59)), '20261127');
    });

    test('04:00 IST starts the new lap day', () {
      expect(LapDay.keyFor(ist(2026, 11, 28, 4, 0)), '20261128');
    });

    test('a 00:30 study session counts for the previous day', () {
      // The whole point of the 04:00 rule: late-night students are not punished.
      expect(LapDay.keyFor(ist(2026, 11, 28, 0, 30)), '20261127');
    });

    test('23:30 IST is still the same day', () {
      expect(LapDay.keyFor(ist(2026, 11, 28, 23, 30)), '20261128');
    });

    test('UTC input is converted to IST before the shift', () {
      // 19:00 UTC on the 28th == 00:30 IST on the 29th == lap day 28.
      expect(LapDay.keyFor(DateTime.utc(2026, 11, 28, 19, 0)), '20261128');
      // 22:45 UTC on the 28th == 04:15 IST on the 29th == lap day 29.
      expect(LapDay.keyFor(DateTime.utc(2026, 11, 28, 22, 45)), '20261129');
    });

    test('single-digit months and days are zero padded', () {
      expect(LapDay.keyFor(ist(2027, 1, 5, 10, 0)), '20270105');
    });
  });

  group('day arithmetic', () {
    test('next-day detection (used by the streak)', () {
      expect(LapDay.isNextDay('20261128', '20261129'), isTrue);
      expect(LapDay.isNextDay('20261130', '20261201'), isTrue); // month rollover
      expect(LapDay.isNextDay('20261231', '20270101'), isTrue); // year rollover
      expect(LapDay.isNextDay('20261128', '20261128'), isFalse);
      expect(LapDay.isNextDay('20261128', '20261130'), isFalse);
    });

    test('addDays crosses month and year boundaries', () {
      expect(LapDay.addDays('20261130', 1), '20261201');
      expect(LapDay.addDays('20261231', 1), '20270101');
      expect(LapDay.addDays('20261201', -1), '20261130');
    });

    test('windowEndingAt returns consecutive keys, newest last', () {
      expect(
        LapDay.windowEndingAt('20261201', 3),
        <String>['20261129', '20261130', '20261201'],
      );
      expect(LapDay.windowEndingAt('20261201', 0), isEmpty);
    });

    test('invalid keys are rejected instead of silently producing garbage', () {
      expect(LapDay.isValidKey('20261128'), isTrue);
      expect(LapDay.isValidKey('2026-11-28'), isFalse);
      expect(() => LapDay.dateOfKey('abc'), throwsArgumentError);
    });
  });

  group('countdown to the next lap', () {
    test('one minute before the boundary', () {
      expect(
        LapDay.untilNextLap(ist(2026, 11, 28, 3, 59)),
        const Duration(minutes: 1),
      );
    });

    test('exactly at the boundary waits a full day', () {
      expect(
        LapDay.untilNextLap(ist(2026, 11, 28, 4, 0)),
        const Duration(days: 1),
      );
    });

    test('evening countdown', () {
      expect(
        LapDay.untilNextLap(ist(2026, 11, 28, 23, 0)),
        const Duration(hours: 5),
      );
    });

    test('countdown from UTC input matches IST wall clock', () {
      // 18:30 UTC == 00:00 IST -> 4 hours to the 04:00 boundary.
      expect(
        LapDay.untilNextLap(DateTime.utc(2026, 11, 28, 18, 30)),
        const Duration(hours: 4),
      );
    });
  });
}
