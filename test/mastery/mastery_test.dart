import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/mastery/domain/mastery.dart';

/// Hand-calculated expectations for the readiness formula in
/// docs/V2-JOURNEYS.md §3.5:
///
///   readiness = Σ(w × accuracy) / Σ(w)   over topics with attempts >= 5
///   coverage  = Σ(w of measured) / Σ(w of every topic)
///
/// Every number below is worked out by hand in the comment above it.
TopicAttempts topic(String id, int weight, int attempts, int correct) =>
    TopicAttempts(topicId: id, weightPct: weight, attempts: attempts, correct: correct);

void main() {
  group('Readiness.compute', () {
    test('an empty topic list is "not measured", not 0%', () {
      final Readiness readiness = Readiness.compute(<TopicAttempts>[]);

      expect(readiness.isMeasured, isFalse);
      expect(readiness.percent, 0);
      expect(readiness.coveragePercent, 0);
    });

    test('one measured topic at 50% gives 50%', () {
      // w=100, 5/10 correct => 0.5. 100*0.5/100 = 0.5 -> 50%.
      final Readiness readiness = Readiness.compute(
        <TopicAttempts>[topic('a', 100, 10, 5)],
      );

      expect(readiness.isMeasured, isTrue);
      expect(readiness.percent, 50);
      expect(readiness.coveragePercent, 100);
      expect(readiness.answeredQuestions, 10);
      expect(readiness.measuredTopics, 1);
    });

    test('a topic under the attempt threshold is excluded from BOTH sides', () {
      // b has only 4 attempts, so it is not measured:
      //   readiness = (60*1.0) / 60 = 100%
      //   coverage  = 60 / (60+40) = 60%
      final Readiness readiness = Readiness.compute(<TopicAttempts>[
        topic('a', 60, 10, 10),
        topic('b', 40, 4, 0),
      ]);

      expect(readiness.percent, 100);
      expect(readiness.coveragePercent, 60);
      expect(readiness.measuredTopics, 1);
      expect(readiness.totalTopics, 2);
      // The child's 4 wrong answers are still counted as practice done.
      expect(readiness.answeredQuestions, 14);
    });

    test('weights, not topic counts, decide the average', () {
      // a: w=30, 5/5 = 1.00 -> 30
      // b: w=70, 5/10 = 0.50 -> 35
      // total 65 / 100 = 0.65 -> 65%
      final Readiness readiness = Readiness.compute(<TopicAttempts>[
        topic('a', 30, 5, 5),
        topic('b', 70, 10, 5),
      ]);

      expect(readiness.percent, 65);
      expect(readiness.coveragePercent, 100);
    });

    test('exactly 5 attempts is measured; 4 is not', () {
      expect(Readiness.compute(<TopicAttempts>[topic('a', 100, 5, 5)]).isMeasured, isTrue);
      expect(Readiness.compute(<TopicAttempts>[topic('a', 100, 4, 4)]).isMeasured, isFalse);
    });

    test('more correct answers never lower readiness (monotonicity)', () {
      // The doc calls this a unit test, not a hope. Same weights, one extra
      // correct answer on the low topic, on a fixed attempt count.
      double previous = -1;
      for (int correct = 0; correct <= 10; correct++) {
        final Readiness readiness = Readiness.compute(<TopicAttempts>[
          topic('a', 50, 10, 10),
          topic('b', 50, 10, correct),
        ]);
        if (previous >= 0) {
          expect(readiness.percent, greaterThanOrEqualTo(previous.toInt()));
        }
        previous = readiness.percent.toDouble();
      }
    });

    test('adding attempts at the same accuracy does not change the percentage', () {
      final Readiness small = Readiness.compute(<TopicAttempts>[topic('a', 100, 5, 3)]);
      final Readiness large = Readiness.compute(<TopicAttempts>[topic('a', 100, 50, 30)]);

      // 3/5 = 0.6 and 30/50 = 0.6: the same topic, measured more.
      expect(small.percent, 60);
      expect(large.percent, 60);
    });

    test('a perfect run is 100, a blank run is 0, and neither is NaN', () {
      expect(Readiness.compute(<TopicAttempts>[topic('a', 100, 5, 5)]).percent, 100);
      expect(Readiness.compute(<TopicAttempts>[topic('a', 100, 5, 0)]).percent, 0);
    });

    test('zero-attempt topics cannot divide by zero', () {
      final Readiness readiness = Readiness.compute(<TopicAttempts>[
        topic('a', 50, 0, 0),
        topic('b', 50, 0, 0),
      ]);

      expect(readiness.isMeasured, isFalse);
      expect(readiness.percent, 0);
      expect(readiness.coveragePercent, 0);
    });

    test('a negative or zero total weight degrades to 0% coverage', () {
      final Readiness readiness = Readiness.compute(<TopicAttempts>[
        topic('a', 0, 10, 10),
      ]);

      expect(readiness.coveragePercent, 0);
      // A measured topic with zero weight contributes nothing, so the result is
      // "not measured" rather than a misleading 100%.
      expect(readiness.isMeasured, isFalse);
    });

    test('percent and coverage always land in 0..100', () {
      for (final int correct in <int>[0, 1, 3, 7, 10]) {
        final Readiness readiness = Readiness.compute(<TopicAttempts>[
          topic('a', 60, 10, correct),
          topic('b', 40, 6, correct),
        ]);
        expect(readiness.percent, inInclusiveRange(0, 100));
        expect(readiness.coveragePercent, inInclusiveRange(0, 100));
      }
    });
  });

  group('weakTopics', () {
    test('lists measured topics below the threshold, worst weight first', () {
      final List<WeakTopic> weak = weakTopics(<TopicAttempts>[
        topic('small_topic', 5, 10, 0), // 0%, weight 5
        topic('big_topic', 40, 10, 2), // 20%, weight 40
        topic('fine_topic', 30, 10, 9), // 90%, not weak
        topic('unmeasured', 25, 2, 0), // too few attempts, not weak
      ]);

      // The 40-weight topic comes first even though both are weak: fixing it
      // moves the exam score more.
      expect(weak.map((WeakTopic t) => t.topicId), <String>['big_topic', 'small_topic']);
      expect(weak.first.accuracyPercent, 20);
      expect(weak.first.weightPct, 40);
    });

    test('an unmeasured topic is never called weak', () {
      final List<WeakTopic> weak = weakTopics(<TopicAttempts>[
        topic('never_taught', 100, 0, 0),
      ]);

      // Telling a parent a topic is weak before the child has been taught it is
      // simply false.
      expect(weak, isEmpty);
    });

    test('respects the limit and an empty list', () {
      final List<TopicAttempts> many = <TopicAttempts>[
        for (int i = 0; i < 6; i++) topic('t$i', 10, 10, 1),
      ];

      expect(weakTopics(many, limit: 3), hasLength(3));
      expect(weakTopics(<TopicAttempts>[]), isEmpty);
    });

    test('a custom threshold moves the boundary', () {
      final List<TopicAttempts> topics = <TopicAttempts>[
        topic('a', 50, 10, 7), // 70%
      ];

      expect(weakTopics(topics), isEmpty); // below 60% only
      expect(weakTopics(topics, weakBelowPercent: 80), hasLength(1));
    });
  });
}
