import '../../progress/domain/weekly_report.dart';

/// One child's line in a class report, as a **teacher** would see it.
///
/// Deliberately the smallest possible view: an alias, the class, and a week of
/// numbers. No real name, no email, no parent contact, no per-minute timeline —
/// a teacher does not need any of that to know who needs help this week, and
/// collecting it would create a second store of child data under a second
/// consent (docs/PHASE11-TEACHER.md §3).
class TeacherRosterEntry {
  const TeacherRosterEntry({
    required this.childId,
    required this.alias,
    required this.classLevel,
    required this.week,
  });

  /// The child document id. Stable, opaque, not a name.
  final String childId;

  /// The racer nickname the parent chose, or `Racer 3` when the parent has not
  /// allowed nickname sharing.
  final String alias;

  final int classLevel;
  final WeeklyReport week;

  int get laps => week.lapsCompleted;
  int get activeDays => week.activeDays;
  bool get needsAttention => activeDays <= 2;
}

/// A class, summarised. Pure: built from the same weekly aggregation the parent
/// sees, so a teacher and a parent can never be told different numbers.
class TeacherClassReport {
  const TeacherClassReport({required this.classLevel, required this.entries});

  factory TeacherClassReport.empty(int classLevel) =>
      TeacherClassReport(classLevel: classLevel, entries: const <TeacherRosterEntry>[]);

  final int classLevel;
  final List<TeacherRosterEntry> entries;

  bool get isEmpty => entries.isEmpty;
  int get students => entries.length;

  int get activeThisWeek => entries.where((TeacherRosterEntry e) => e.activeDays > 0).length;

  int get lapsTotal =>
      entries.fold<int>(0, (int sum, TeacherRosterEntry e) => sum + e.laps);

  /// Anonymous aggregate for a school report: no aliases leave this object.
  double get participationRate =>
      students == 0 ? 0 : activeThisWeek / students;

  /// The children a teacher should ask about, least active first. Aliases only.
  List<TeacherRosterEntry> get attentionFirst {
    final List<TeacherRosterEntry> sorted = List<TeacherRosterEntry>.of(entries)
      ..sort((TeacherRosterEntry a, TeacherRosterEntry b) {
        final int byActivity = a.activeDays.compareTo(b.activeDays);
        return byActivity != 0 ? byActivity : a.alias.compareTo(b.alias);
      });
    return List<TeacherRosterEntry>.unmodifiable(sorted);
  }
}
