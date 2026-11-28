import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/session_provider.dart';
import '../../lap/data/lap_repository.dart';
import '../../lap/presentation/lap_providers.dart';
import '../../../core/providers/app_providers.dart';
import '../data/weekly_report_repository.dart';
import '../domain/badge.dart';
import '../domain/weekly_report.dart';

/// Buy a Pit Stop Pass (150 coins, max 2). Returns the result so the screen can
/// tell the child whether it went through — no silent failures.
typedef BuyPass = Future<PassPurchase> Function();

final Provider<BuyPass> buyPassProvider = Provider<BuyPass>((ref) {
  return () async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    if (target == null || dateKey == null) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'shop-not-ready');
    }
    return ref.read(lapRepositoryProvider).buyPitStopPass(
          parentUid: target.parentUid,
          childId: target.childId,
          dateKey: dateKey,
        );
  };
});

/// Badges are derived from the child's counters, never stored — so this is just
/// a mapping over [activeChildProvider].
final Provider<BadgeSnapshot> badgeSnapshotProvider = Provider<BadgeSnapshot>((ref) {
  final ChildProfile? child = ref.watch(activeChildProvider);
  if (child == null) return BadgeSnapshot.empty;
  return BadgeSnapshot(
    lapCount: child.laps,
    streakLongest: child.streakLongest,
    quizzesCompleted: child.quizzesCompleted,
    gamesPlayed: child.gamesPlayed,
    xp: child.xp,
  );
});

final Provider<WeeklyReportRepository> weeklyReportRepositoryProvider =
    Provider<WeeklyReportRepository>(
  (ref) => WeeklyReportRepository(ref.watch(firestoreProvider)),
);

/// The last seven lap days for a child, oldest first. Keyed by `childId` so the
/// parent can look at either racer without re-fetching the other's week.
final weeklyReportProvider =
    FutureProvider.family<WeeklyReport, String>((ref, String childId) {
  final DateTime now = ref.watch(clockProvider)();
  return ref.watch(weeklyReportRepositoryProvider).load(
        childId: childId,
        dateKeys: WeeklyReport.lastDays(now),
      );
});
