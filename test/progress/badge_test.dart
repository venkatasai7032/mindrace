import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/lap/domain/child_progress.dart';
import 'package:mindrace/features/progress/domain/badge.dart';

BadgeSnapshot _snapshot({
  int laps = 0,
  int streak = 0,
  int quizzes = 0,
  int games = 0,
  int xp = 0,
}) =>
    BadgeSnapshot(
      lapCount: laps,
      streakLongest: streak,
      quizzesCompleted: quizzes,
      gamesPlayed: games,
      xp: xp,
    );

void main() {
  group('catalogue', () {
    test('has eleven badges with unique ids and positive targets', () {
      final Set<BadgeId> ids = Badges.all.map((Badge b) => b.id).toSet();

      expect(Badges.all, hasLength(11));
      expect(ids, hasLength(11));
      for (final Badge badge in Badges.all) {
        expect(badge.target, greaterThan(0));
      }
    });

    test('byId finds every badge', () {
      for (final Badge badge in Badges.all) {
        expect(Badges.byId(badge.id).id, badge.id);
      }
    });
  });

  group('earned', () {
    test('a brand new racer has nothing', () {
      expect(Badges.earned(BadgeSnapshot.empty), isEmpty);
      expect(Badges.earnedCount(BadgeSnapshot.empty), 0);
    });

    test('the first lap unlocks exactly one badge', () {
      final Set<BadgeId> earned = Badges.earned(_snapshot(laps: 1));

      expect(earned, <BadgeId>{BadgeId.firstLap});
    });

    test('counters unlock every badge they cross', () {
      final Set<BadgeId> earned = Badges.earned(
        _snapshot(laps: 7, streak: 3, quizzes: 10, games: 4, xp: 1000),
      );

      expect(earned, containsAll(<BadgeId>[
        BadgeId.firstLap,
        BadgeId.lap7,
        BadgeId.streak3,
        BadgeId.quiz10,
        BadgeId.xp1000,
      ]));
      expect(earned, isNot(contains(BadgeId.lap30)));
      expect(earned, isNot(contains(BadgeId.game10)));
    });

    test('streak badges use the longest streak, not the current one', () {
      final BadgeSnapshot snapshot = _snapshot(streak: 30, laps: 30, xp: 5000);

      expect(
        Badges.earned(snapshot),
        containsAll(<BadgeId>[
          BadgeId.streak7,
          BadgeId.streak30,
          BadgeId.lap30,
          BadgeId.xp5000,
        ]),
      );
    });
  });

  group('progress', () {
    test('runs 0 → 1 and clamps', () {
      final Badge firstLap = Badges.byId(BadgeId.firstLap);

      expect(Badges.progress(firstLap, BadgeSnapshot.empty), 0);
      expect(Badges.progress(firstLap, _snapshot(laps: 1)), 1);
      expect(Badges.progress(firstLap, _snapshot(laps: 9)), 1);
    });

    test('half way reads as 0.5', () {
      final Badge streak30 = Badges.byId(BadgeId.streak30);
      expect(Badges.progress(streak30, _snapshot(streak: 15)), 0.5);
    });
  });

  group('fromChild', () {
    test('copies the four counters and the XP total', () {
      const ChildProgress child = ChildProgress(
        xp: 1234,
        coins: 55,
        streakCurrent: 4,
        streakLongest: 9,
        lastLapDateKey: '20261127',
        lapCount: 12,
        quizzesCompleted: 3,
        gamesPlayed: 2,
      );
      final BadgeSnapshot snapshot = BadgeSnapshot.fromChild(child);

      expect(snapshot.lapCount, 12);
      expect(snapshot.streakLongest, 9);
      expect(snapshot.quizzesCompleted, 3);
      expect(snapshot.gamesPlayed, 2);
      expect(snapshot.xp, 1234);
    });
  });
}
