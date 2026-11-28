import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/data/daily_task_catalog.dart';

/// Reads the real bundled asset from disk (no Flutter bindings needed), so a
/// broken JSON file fails `flutter test` instead of the app on a child's phone.
void main() {
  final DailyTaskCatalog catalog = DailyTaskCatalog.fromJsonString(
    File('assets/content/daily_tasks.json').readAsStringSync(),
  );

  group('content file', () {
    test('has ten unique habits', () {
      expect(catalog.tasks.length, 10);
      final Set<String> ids = catalog.tasks
          .map((DailyTask task) => task.id)
          .toSet();
      expect(ids.length, 10, reason: 'duplicate task ids would break the ledger');
    });

    test('every habit has both languages and an emoji', () {
      for (final DailyTask task in catalog.tasks) {
        expect(task.titleEn, isNotEmpty, reason: task.id);
        expect(task.whyEn, isNotEmpty, reason: task.id);
        expect(task.titleTe, isNotEmpty, reason: '${task.id} needs Telugu');
        expect(task.whyTe, isNotEmpty, reason: '${task.id} needs Telugu');
        expect(task.emoji, isNotEmpty, reason: task.id);
      }
    });

    test('Telugu is real Telugu, not a copy of the English string', () {
      // Catches the classic "translator left the English in place" bug.
      for (final DailyTask task in catalog.tasks) {
        expect(task.titleTe, isNot(task.titleEn), reason: task.id);
      }
    });

    test('broken JSON is rejected early', () {
      expect(
        () => DailyTaskCatalog.fromJsonString('{"tasks": []}'),
        throwsFormatException,
      );
      expect(
        () => DailyTaskCatalog.fromJsonString('not json'),
        throwsFormatException,
      );
    });
  });

  group('deterministic picker', () {
    test('three distinct tasks for the day', () {
      final List<DailyTask> picked =
          catalog.pick(childId: 'c1', dateKey: '20261128');
      expect(picked.length, 3);
      expect(picked.map((DailyTask t) => t.id).toSet().length, 3);
    });

    test('same child + same day always gives the same three tasks', () {
      final List<String> first = catalog
          .pick(childId: 'c1', dateKey: '20261128')
          .map((DailyTask t) => t.id)
          .toList();
      final List<String> second = catalog
          .pick(childId: 'c1', dateKey: '20261128')
          .map((DailyTask t) => t.id)
          .toList();
      expect(second, first);
    });

    test('the algorithm is locked (golden values)', () {
      // If this fails after a refactor, every child's streak day would suddenly
      // show different habits — and any lap already in progress would no longer
      // match its own task ids. Change the algorithm only with a migration.
      expect(
        catalog
            .pick(childId: 'c1', dateKey: '20261128')
            .map((DailyTask t) => t.id)
            .toList(),
        <String>['task_teach', 'task_fruit', 'task_revise'],
      );
    });

    test('a different day, or a different child, can rotate the set', () {
      final List<String> today = catalog
          .pick(childId: 'c1', dateKey: '20261128')
          .map((DailyTask t) => t.id)
          .toList();
      final List<String> nextWeek = catalog
          .pick(childId: 'c1', dateKey: '20261205')
          .map((DailyTask t) => t.id)
          .toList();
      final List<String> sibling = catalog
          .pick(childId: 'c2', dateKey: '20261128')
          .map((DailyTask t) => t.id)
          .toList();

      expect(nextWeek, isNot(equals(today)));
      expect(sibling, isNot(equals(today)));
    });

    test('every habit appears within ten days (no dead content)', () {
      final Set<String> seen = <String>{};
      for (int day = 10; day < 20; day++) {
        seen.addAll(
          catalog
              .pick(childId: 'c1', dateKey: '202611$day')
              .map((DailyTask t) => t.id),
        );
      }
      expect(seen.length, catalog.tasks.length);
    });
  });
}
