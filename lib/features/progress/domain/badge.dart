import '../../lap/domain/child_progress.dart';

/// Which counter a badge watches. Every badge is **derived** from data the app
/// already stores, so there is no `badges` collection to forge, no write to
/// retry, and a hand-edited document cannot invent a badge.
enum BadgeMetric { laps, streak, quizzes, games, xp }

/// The badge catalogue (Phase 6).
enum BadgeId {
  firstLap,
  lap7,
  lap30,
  streak3,
  streak7,
  streak30,
  quiz10,
  quiz50,
  game10,
  xp1000,
  xp5000,
}

/// One badge: a metric, a target, and nothing else.
class Badge {
  const Badge({required this.id, required this.metric, required this.target});

  final BadgeId id;
  final BadgeMetric metric;
  final int target;
}

/// A snapshot of the counters a badge can look at.
class BadgeSnapshot {
  const BadgeSnapshot({
    required this.lapCount,
    required this.streakLongest,
    required this.quizzesCompleted,
    required this.gamesPlayed,
    required this.xp,
  });

  factory BadgeSnapshot.fromChild(ChildProgress child) => BadgeSnapshot(
        lapCount: child.lapCount,
        streakLongest: child.streakLongest,
        quizzesCompleted: child.quizzesCompleted,
        gamesPlayed: child.gamesPlayed,
        xp: child.xp,
      );

  static const BadgeSnapshot empty = BadgeSnapshot(
    lapCount: 0,
    streakLongest: 0,
    quizzesCompleted: 0,
    gamesPlayed: 0,
    xp: 0,
  );

  final int lapCount;
  final int streakLongest;
  final int quizzesCompleted;
  final int gamesPlayed;
  final int xp;
}

class Badges {
  const Badges._();

  /// Eleven badges is enough to feel collected, few enough to read on a phone.
  static const List<Badge> all = <Badge>[
    Badge(id: BadgeId.firstLap, metric: BadgeMetric.laps, target: 1),
    Badge(id: BadgeId.lap7, metric: BadgeMetric.laps, target: 7),
    Badge(id: BadgeId.lap30, metric: BadgeMetric.laps, target: 30),
    Badge(id: BadgeId.streak3, metric: BadgeMetric.streak, target: 3),
    Badge(id: BadgeId.streak7, metric: BadgeMetric.streak, target: 7),
    Badge(id: BadgeId.streak30, metric: BadgeMetric.streak, target: 30),
    Badge(id: BadgeId.quiz10, metric: BadgeMetric.quizzes, target: 10),
    Badge(id: BadgeId.quiz50, metric: BadgeMetric.quizzes, target: 50),
    Badge(id: BadgeId.game10, metric: BadgeMetric.games, target: 10),
    Badge(id: BadgeId.xp1000, metric: BadgeMetric.xp, target: 1000),
    Badge(id: BadgeId.xp5000, metric: BadgeMetric.xp, target: 5000),
  ];

  static int valueOf(BadgeMetric metric, BadgeSnapshot snapshot) {
    switch (metric) {
      case BadgeMetric.laps:
        return snapshot.lapCount;
      case BadgeMetric.streak:
        return snapshot.streakLongest;
      case BadgeMetric.quizzes:
        return snapshot.quizzesCompleted;
      case BadgeMetric.games:
        return snapshot.gamesPlayed;
      case BadgeMetric.xp:
        return snapshot.xp;
    }
  }

  static bool isEarned(Badge badge, BadgeSnapshot snapshot) =>
      valueOf(badge.metric, snapshot) >= badge.target;

  static Set<BadgeId> earned(BadgeSnapshot snapshot) => <BadgeId>{
        for (final Badge badge in all)
          if (isEarned(badge, snapshot)) badge.id,
      };

  static int earnedCount(BadgeSnapshot snapshot) => earned(snapshot).length;

  /// 0.0 – 1.0 towards a badge, for the little progress ring on the grid.
  static double progress(Badge badge, BadgeSnapshot snapshot) {
    if (badge.target <= 0) return 1;
    final double value = valueOf(badge.metric, snapshot) / badge.target;
    return value.clamp(0.0, 1.0);
  }

  static Badge byId(BadgeId id) =>
      all.firstWhere((Badge badge) => badge.id == id);
}
