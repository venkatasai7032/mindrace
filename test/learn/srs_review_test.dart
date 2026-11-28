import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/learn/domain/srs_review.dart';

const String _today = '20261128';

SrsReview _fresh() => SrsReview.fresh('m1', _today);

void main() {
  group('fresh state', () {
    test('is new, due today and has the SM-2 starting ease', () {
      final SrsReview state = _fresh();

      expect(state.isNew, isTrue);
      // `isDue(todayKey)` = "due on or before that day". A card that has never
      // been studied is due *today* and overdue tomorrow — but on the 27th it
      // is not due yet. (This assertion used to say `isTrue` for '20261127',
      // which contradicted both `SrsReview.fresh` and the queue in
      // `study_queue.dart`. No clock involved: three date keys, no DateTime.)
      expect(state.isDue(_today), isTrue);
      expect(state.isDue('20261129'), isTrue);
      expect(state.isDue('20261127'), isFalse);
      expect(state.intervalDays, 0);
      expect(state.reps, 0);
      expect(state.lapses, 0);
      expect(state.ease, 2.5);
    });
  });

  group('addDays', () {
    test('walks across a month boundary', () {
      expect(SrsScheduler.addDays('20261128', 1), '20261129');
      expect(SrsScheduler.addDays('20261130', 1), '20261201');
    });

    test('walks across a year boundary and into a leap day', () {
      expect(SrsScheduler.addDays('20261231', 1), '20270101');
      expect(SrsScheduler.addDays('20240228', 1), '20240229');
      expect(SrsScheduler.addDays('20240228', 2), '20240301');
    });
  });

  group('review', () {
    test('again brings the card back tomorrow and costs ease', () {
      final SrsReview next = SrsScheduler.review(
        state: _fresh(),
        rating: SrsRating.again,
        todayKey: _today,
      );

      expect(next.intervalDays, 1);
      expect(next.dueDateKey, '20261129');
      expect(next.lapses, 1);
      expect(next.reps, 1);
      expect(next.ease, lessThan(2.5));
    });

    test('good on a new card says tomorrow', () {
      final SrsReview next = SrsScheduler.review(
        state: _fresh(),
        rating: SrsRating.good,
        todayKey: _today,
      );

      expect(next.intervalDays, 1);
      expect(next.dueDateKey, '20261129');
      expect(next.reps, 1);
      expect(next.isNew, isFalse);
      expect(next.ease, 2.5);
    });

    test('easy on a new card jumps to three days', () {
      final SrsReview next = SrsScheduler.review(
        state: _fresh(),
        rating: SrsRating.easy,
        todayKey: _today,
      );

      expect(next.intervalDays, 3);
      expect(next.dueDateKey, '20261201');
      expect(next.ease, greaterThan(2.5));
    });

    test('repeated good ratings stretch the interval', () {
      SrsReview state = _fresh();
      final List<int> intervals = <int>[];
      for (int i = 0; i < 4; i++) {
        state = SrsScheduler.review(
          state: state,
          rating: SrsRating.good,
          todayKey: state.dueDateKey,
        );
        intervals.add(state.intervalDays);
      }

      expect(intervals.first, 1);
      for (int i = 1; i < intervals.length; i++) {
        expect(intervals[i], greaterThan(intervals[i - 1]));
      }
      expect(state.reps, 4);
    });

    test('the interval is capped at 120 days', () {
      SrsReview state = _fresh();
      for (int i = 0; i < 20; i++) {
        state = SrsScheduler.review(
          state: state,
          rating: SrsRating.easy,
          todayKey: state.dueDateKey,
        );
      }

      expect(state.intervalDays, SrsScheduler.maxIntervalDays);
    });

    test('ease never leaves 1.3 … 2.8', () {
      SrsReview state = _fresh();
      for (int i = 0; i < 30; i++) {
        state = SrsScheduler.review(
          state: state,
          rating: SrsRating.again,
          todayKey: state.dueDateKey,
        );
      }
      expect(state.ease, SrsScheduler.minEase);

      SrsReview second = _fresh();
      for (int i = 0; i < 30; i++) {
        second = SrsScheduler.review(
          state: second,
          rating: SrsRating.easy,
          todayKey: second.dueDateKey,
        );
      }
      expect(second.ease, SrsScheduler.maxEase);
    });

    test('a reviewed card is due on its new date, not before', () {
      final SrsReview next = SrsScheduler.review(
        state: _fresh(),
        rating: SrsRating.good,
        todayKey: _today,
      );

      expect(next.isDue(_today), isFalse);
      expect(next.isDue('20261129'), isTrue);
    });
  });

  group('serialisation', () {
    test('round-trips through toMap/fromMap', () {
      final SrsReview state = SrsScheduler.review(
        state: _fresh(),
        rating: SrsRating.good,
        todayKey: _today,
      );
      final SrsReview back = SrsReview.fromMap('m1', state.toMap());

      expect(back.cardId, 'm1');
      expect(back.dueDateKey, state.dueDateKey);
      expect(back.intervalDays, state.intervalDays);
      expect(back.reps, state.reps);
      expect(back.ease, state.ease);
    });

    test('fromMap tolerates missing or wrong-typed fields', () {
      final SrsReview back = SrsReview.fromMap('m1', <String, dynamic>{
        'dueDateKey': 12,
        'intervalDays': 'x',
      });

      expect(back.cardId, 'm1');
      expect(back.dueDateKey, '');
      expect(back.intervalDays, 0);
      expect(back.ease, 2.5);
    });
  });

  group('SrsRating', () {
    test('fromName falls back to good', () {
      expect(SrsRating.fromName('again'), SrsRating.again);
      expect(SrsRating.fromName('easy'), SrsRating.easy);
      expect(SrsRating.fromName('nonsense'), SrsRating.good);
    });
  });
}
