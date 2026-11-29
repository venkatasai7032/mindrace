import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/goal/domain/goal_pack.dart';
import 'package:mindrace/features/mastery/data/topic_stats_repository.dart';
import 'package:mindrace/features/mastery/domain/mastery.dart';

/// `join` is the boundary between an untrusted Firestore document and the
/// readiness formula, so it must clamp: a hand-edited doc with correct > attempts
/// would otherwise render >100% accuracy to a parent.
const GoalTopic topic = GoalTopic(
  id: 'arith_basic',
  subject: 'arithmetic',
  nameEn: 'Number system',
  nameTe: 'సంఖ్యా వ్యవస్థ',
  weightPct: 20.0, // double, matching the model
  indicative: true,
);

void main() {
  group('the learner path is still off', () {
    test('selfServeLearnerEnabled is false, so the repository writes nothing', () {
      expect(AppConfig.selfServeLearnerEnabled, isFalse);
      expect(TopicStatsRepository().isAvailable, isFalse);
    });
  });

  group('TopicStatsRepository.join', () {
    test('reads a normal document', () {
      final TopicAttempts stats = TopicStatsRepository.join(
        topic,
        <String, dynamic>{'attempts': 10, 'correct': 6},
      );

      expect(stats.attempts, 10);
      expect(stats.correct, 6);
      expect(stats.weightPct, 20); // always from the pack
      expect(stats.accuracy, closeTo(0.6, 1e-9));
    });

    test('a missing document is zero attempts, not an error', () {
      final TopicAttempts stats = TopicStatsRepository.join(topic, null);

      expect(stats.attempts, 0);
      expect(stats.correct, 0);
      expect(stats.accuracy, 0);
    });

    test('correct is clamped to attempts', () {
      final TopicAttempts stats = TopicStatsRepository.join(
        topic,
        <String, dynamic>{'attempts': 4, 'correct': 99},
      );

      expect(stats.correct, 4);
      expect(stats.accuracy, 1.0);
    });

    test('negative and non-int values are treated as zero', () {
      expect(
        TopicStatsRepository.join(topic, <String, dynamic>{'attempts': -5, 'correct': 3})
            .attempts,
        0,
      );
      expect(
        TopicStatsRepository.join(topic, <String, dynamic>{'attempts': '10', 'correct': 3})
            .attempts,
        0,
      );
    });

    test('a weight from the document is IGNORED (it must come from the pack)', () {
      // Otherwise a learner could raise a strong topic's weight to inflate
      // readiness without answering anything.
      final TopicAttempts stats = TopicStatsRepository.join(
        topic,
        <String, dynamic>{'attempts': 10, 'correct': 10, 'weightPct': 100},
      );

      expect(stats.weightPct, 20);
    });
  });

  group('end to end into the readiness formula', () {
    test('two stored documents produce the hand-calculated percentage', () {
      // Readiness only counts a topic with >= minAttemptsForReadiness (5) answers,
      // so both topics must be measured or the number would silently ignore one.
      //   a: w=30, 10 attempts, 10 correct -> accuracy 1.0 -> 30
      //   b: w=70, 10 attempts,  5 correct -> accuracy 0.5 -> 35
      //   (30 + 35) / (30 + 70) = 0.65 -> 65%
      final List<TopicAttempts> stats = <TopicAttempts>[
        TopicStatsRepository.join(
          const GoalTopic(
            id: 'a', subject: 's', nameEn: 'A', nameTe: 'అ', weightPct: 30.0, indicative: true,
          ),
          <String, dynamic>{'attempts': 10, 'correct': 10},
        ),
        TopicStatsRepository.join(
          const GoalTopic(
            id: 'b', subject: 's', nameEn: 'B', nameTe: 'బ', weightPct: 70.0, indicative: true,
          ),
          <String, dynamic>{'attempts': 10, 'correct': 5},
        ),
      ];

      final Readiness readiness = Readiness.compute(stats);
      expect(readiness.percent, 65);
      expect(readiness.coveragePercent, 100);
      expect(readiness.measuredTopics, 2);
      expect(readiness.answeredQuestions, 20);
      expect(readiness.isMeasured, isTrue);
    });

    test('a topic below the attempt floor is excluded, not counted as zero', () {
      // THIS is the behaviour the widget shows as coverage: 4 attempts on a
      // weight-70 topic must not drag readiness to 30/100. Coverage says so.
      //   a: w=30, 10 attempts, 10 correct -> measured
      //   c: w=70,  4 attempts,  4 correct -> NOT measured (floor is 5)
      //   percent = 30/30 = 1.0 -> 100; coverage = 30/100 -> 30%
      final List<TopicAttempts> stats = <TopicAttempts>[
        TopicStatsRepository.join(
          const GoalTopic(
            id: 'a', subject: 's', nameEn: 'A', nameTe: 'అ', weightPct: 30.0, indicative: true,
          ),
          <String, dynamic>{'attempts': 10, 'correct': 10},
        ),
        TopicStatsRepository.join(
          const GoalTopic(
            id: 'c', subject: 's', nameEn: 'C', nameTe: 'క', weightPct: 70.0, indicative: true,
          ),
          <String, dynamic>{'attempts': 4, 'correct': 4},
        ),
      ];

      final Readiness readiness = Readiness.compute(stats);
      expect(readiness.percent, 100);
      expect(readiness.coveragePercent, 30);
      expect(readiness.measuredTopics, 1);
      expect(readiness.totalTopics, 2);
      expect(readiness.answeredQuestions, 14);
    });
  });
}
