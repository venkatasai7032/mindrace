import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/lap_state.dart';
import 'package:mindrace/features/progress/domain/weekly_report.dart';
import 'package:mindrace/features/teacher/domain/teacher_class_report.dart';

WeeklyReport _week({required List<int> xpPerDay, required int tasksDone}) {
  final List<String> keys = <String>[
    for (int i = 0; i < xpPerDay.length; i++) '2026112${i + 1}',
  ];
  return WeeklyReport.fromLaps(
    dateKeys: keys,
    laps: <String, LapState?>{
      for (int i = 0; i < keys.length; i++)
        keys[i]: xpPerDay[i] == 0
            ? null
            : LapState.fromMap(<String, dynamic>{
                'parentUid': 'p1',
                'childId': 'c1',
                'dateKey': keys[i],
                'classLevel': 8,
                'medium': 'te',
                'tasks': <String, dynamic>{
                  'ids': const <String>['t1', 't2', 't3'],
                  'completedIds': <String>['t1', 't2', 't3'].take(tasksDone).toList(),
                },
                'status': tasksDone >= 3 ? 'complete' : 'open',
                'xpEarned': xpPerDay[i],
              }),
    },
  );
}

void main() {
  group('TeacherClassReport', () {
    test('an empty class reports zero without dividing by zero', () {
      final TeacherClassReport report = TeacherClassReport.empty(8);

      expect(report.isEmpty, isTrue);
      expect(report.students, 0);
      expect(report.lapsTotal, 0);
      expect(report.participationRate, 0);
    });

    test('counts students, active racers and laps', () {
      final TeacherClassReport report = TeacherClassReport(
        classLevel: 8,
        entries: <TeacherRosterEntry>[
          TeacherRosterEntry(
            childId: 'c1',
            alias: 'Racer 1',
            classLevel: 8,
            week: _week(xpPerDay: <int>[60, 60, 0], tasksDone: 3),
          ),
          TeacherRosterEntry(
            childId: 'c2',
            alias: 'Racer 2',
            classLevel: 8,
            week: _week(xpPerDay: <int>[0, 0, 0], tasksDone: 0),
          ),
        ],
      );

      expect(report.students, 2);
      expect(report.activeThisWeek, 1);
      expect(report.lapsTotal, 2); // two completed days for c1
      expect(report.participationRate, 0.5);
    });

    test('attentionFirst puts the least active child first, ties by alias', () {
      final TeacherClassReport report = TeacherClassReport(
        classLevel: 7,
        entries: <TeacherRosterEntry>[
          TeacherRosterEntry(
            childId: 'c1',
            alias: 'Racer 1',
            classLevel: 7,
            week: _week(xpPerDay: <int>[60, 60, 60], tasksDone: 3),
          ),
          TeacherRosterEntry(
            childId: 'c2',
            alias: 'Zara',
            classLevel: 7,
            week: _week(xpPerDay: <int>[0, 0, 0], tasksDone: 0),
          ),
          TeacherRosterEntry(
            childId: 'c3',
            alias: 'Aarav',
            classLevel: 7,
            week: _week(xpPerDay: <int>[0, 0, 0], tasksDone: 0),
          ),
        ],
      );

      expect(
        report.attentionFirst.map((TeacherRosterEntry e) => e.alias),
        <String>['Aarav', 'Zara', 'Racer 1'],
      );
    });

    test('needsAttention is true at two active days or fewer', () {
      TeacherRosterEntry entry(WeeklyReport week) => TeacherRosterEntry(
            childId: 'c',
            alias: 'Racer',
            classLevel: 8,
            week: week,
          );

      expect(entry(_week(xpPerDay: <int>[0, 0, 0], tasksDone: 0)).needsAttention, isTrue);
      expect(entry(_week(xpPerDay: <int>[60, 60, 0], tasksDone: 3)).needsAttention, isTrue);
      expect(entry(_week(xpPerDay: <int>[60, 60, 60], tasksDone: 3)).needsAttention, isFalse);
    });
  });
}
