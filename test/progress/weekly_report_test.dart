import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/lap/domain/lap_state.dart';
import 'package:mindrace/features/progress/domain/weekly_report.dart';

void main() {
  LapState lap({
    required String dateKey,
    int tasksDone = 0,
    int correct = 0,
    bool settled = false,
    int games = 0,
    int xp = 0,
    int coins = 0,
    bool complete = false,
  }) =>
      LapState.fromMap(<String, dynamic>{
        'parentUid': 'p1',
        'childId': 'c1',
        'dateKey': dateKey,
        'classLevel': 7,
        'medium': 'en',
        'tasks': <String, dynamic>{
          'ids': const <String>['t1', 't2', 't3'],
          'completedIds': <String>['t1', 't2', 't3'].take(tasksDone).toList(),
        },
        'quiz': <String, dynamic>{
          'status': settled ? 'finished' : 'not_started',
          'correctCount': correct,
          'settled': settled,
        },
        'game': <String, dynamic>{'status': games > 0 ? 'done' : 'not_started', 'sessions': games},
        'status': complete ? 'complete' : 'open',
        'xpEarned': xp,
        'coinsEarned': coins,
      });

  group('lastDays', () {
    // Every instant is a **UTC** DateTime: `DateTime(2026, 11, 28)` is local to
    // whatever machine runs the suite, and `LapDay` correctly reads an instant
    // as "UTC + 5:30, minus the 04:00 boundary". A local literal therefore means
    // 18:30 IST in IST and 11:30 IST on a UTC machine — same test, two answers.
    //
    // 2026-11-28 04:00 IST == 2026-11-27T22:30Z, so these two are the same lap
    // day on the boundary's two sides.

    test('returns seven keys, oldest first, ending today', () {
      final List<String> keys =
          WeeklyReport.lastDays(DateTime.utc(2026, 11, 28, 4));
      expect(keys, hasLength(7));
      expect(keys.last, '20261128');
      expect(keys.first, '20261122');
      expect(keys, isNot(contains('20261130')));
    });

    test('before 04:00 IST the week still ends on the previous lap day', () {
      // 03:59:59 IST on the 28th is still the 27th's lap.
      final List<String> keys =
          WeeklyReport.lastDays(DateTime.utc(2026, 11, 27, 22, 29, 59));
      expect(keys.last, '20261127');
      expect(keys.first, '20261121');
    });

    test('crosses a month boundary backwards', () {
      final List<String> keys =
          WeeklyReport.lastDays(DateTime.utc(2026, 12, 2, 4));
      expect(keys.first, '20261126');
      expect(keys, contains('20261130'));
      expect(keys.last, '20261202');
    });

    test('crosses a year boundary backwards', () {
      final List<String> keys =
          WeeklyReport.lastDays(DateTime.utc(2027, 1, 2, 4));
      expect(keys.first, '20261227');
      expect(keys.last, '20270102');
    });

    test('the window is calendar arithmetic, not offset arithmetic', () {
      // A device in UTC-8 asks at 20:00 on the 27th local, which is 12:00 IST on
      // the 28th: the answer is IST's lap day, the same as any other device.
      final List<String> keys =
          WeeklyReport.lastDays(DateTime.utc(2026, 11, 28, 6, 30));
      expect(keys.last, '20261128');
      expect(keys, hasLength(7));
    });
  });

  group('aggregation', () {
    test('a missing document becomes an empty day, in the right place', () {
      final WeeklyReport week = WeeklyReport.fromLaps(
        dateKeys: const <String>['20261126', '20261127', '20261128'],
        laps: <String, LapState?>{
          '20261127': lap(dateKey: '20261127', tasksDone: 3, complete: true, xp: 60, coins: 6),
        },
      );

      expect(week.days.map((ReportDay d) => d.dateKey), <String>['20261126', '20261127', '20261128']);
      expect(week.days[0].active, isFalse);
      expect(week.activeDays, 1);
      expect(week.lapsCompleted, 1);
      expect(week.totalXp, 60);
      expect(week.totalCoins, 6);
    });

    test('accuracy counts only finished ladders', () {
      final WeeklyReport week = WeeklyReport.fromLaps(
        dateKeys: const <String>['20261127', '20261128'],
        laps: <String, LapState?>{
          '20261127': lap(dateKey: '20261127', correct: 12, settled: true),
          '20261128': lap(dateKey: '20261128', correct: 4), // not finished
        },
      );

      expect(week.quizTotal, AppConfig.quizLadderSize);
      expect(week.quizCorrect, 12);
      expect(week.quizAccuracy, closeTo(12 / 15, 0.0001));
    });

    test('a week with no quizzes reports zero accuracy, never NaN', () {
      final WeeklyReport week = WeeklyReport.fromLaps(
        dateKeys: const <String>['20261128'],
        laps: <String, LapState?>{'20261128': lap(dateKey: '20261128')},
      );

      expect(week.quizAccuracy, 0);
      expect(week.bestDay, isNull);
    });

    test('best day is the highest XP, most recent wins a tie', () {
      final WeeklyReport week = WeeklyReport.fromLaps(
        dateKeys: const <String>['20261126', '20261127', '20261128'],
        laps: <String, LapState?>{
          '20261126': lap(dateKey: '20261126', xp: 40),
          '20261127': lap(dateKey: '20261127', xp: 90),
          '20261128': lap(dateKey: '20261128', xp: 90),
        },
      );

      expect(week.bestDay!.dateKey, '20261128');
      expect(week.chartMax, 90);
    });

    test('game sessions add up across the week', () {
      final WeeklyReport week = WeeklyReport.fromLaps(
        dateKeys: const <String>['20261127', '20261128'],
        laps: <String, LapState?>{
          '20261127': lap(dateKey: '20261127', games: 2),
          '20261128': lap(dateKey: '20261128', games: 1),
        },
      );

      expect(week.gamesPlayed, 3);
      expect(week.activeDays, 2);
    });
  });
}
