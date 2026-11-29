/// Per-topic mastery and the goal readiness indicator
/// (docs/V2-JOURNEYS.md §3.5).
///
/// Pure: no Flutter, no Firestore, no clock. Readiness is DERIVED on every read
/// and never stored — same rule as badges — so there is nothing to forge, nothing
/// to migrate when the formula changes, and no cached number that can disagree
/// with the answers it came from.
library;

/// One topic's attempt record. `attempts` is the number of questions the learner
/// has answered for the topic in this pack; `correct` of them were right.
class TopicAttempts {
  const TopicAttempts({
    required this.topicId,
    required this.weightPct,
    required this.attempts,
    required this.correct,
  });

  final String topicId;
  final int weightPct;
  final int attempts;
  final int correct;

  /// 0..1. A topic with no attempts is 0, not 1 and not NaN.
  double get accuracy => attempts <= 0 ? 0 : correct / attempts;
}

/// The minimum attempts before a topic counts as measured. Below this a single
/// lucky answer would move readiness, which is how a percentage stops being
/// honest.
const int minAttemptsForReadiness = 5;

/// A readiness reading, with everything needed to display it honestly.
class Readiness {
  const Readiness({
    required this.percent,
    required this.coveragePercent,
    required this.answeredQuestions,
    required this.measuredTopics,
    required this.totalTopics,
    required this.isMeasured,
  });

  /// 0..100, rounded. Never presented as a prediction.
  final int percent;

  /// 0..100: how much of the syllabus weight the number is based on.
  final int coveragePercent;

  final int answeredQuestions;
  final int measuredTopics;
  final int totalTopics;

  /// False when no topic has [minAttemptsForReadiness] attempts yet. The UI must
  /// say "not enough practice yet" rather than print a confident 0%.
  final bool isMeasured;

  static const Readiness none = Readiness(
    percent: 0,
    coveragePercent: 0,
    answeredQuestions: 0,
    measuredTopics: 0,
    totalTopics: 0,
    isMeasured: false,
  );

  /// The formula, in one place:
  ///   readiness = Σ(w × accuracy) / Σ(w)  over MEASURED topics
  ///   coverage  = Σ(w of measured) / Σ(w of all topics present)
  ///
  /// A topic that has not been attempted is excluded from the numerator AND the
  /// denominator, which is why coverage has to be shown next to the number.
  static Readiness compute(List<TopicAttempts> topics) {
    if (topics.isEmpty) return none;

    int totalWeight = 0;
    int measuredWeight = 0;
    double weightedAccuracy = 0;
    int answered = 0;
    int measured = 0;

    for (final TopicAttempts topic in topics) {
      final int weight = topic.weightPct < 0 ? 0 : topic.weightPct;
      totalWeight += weight;
      answered += topic.attempts < 0 ? 0 : topic.attempts;
      if (topic.attempts < minAttemptsForReadiness) continue;
      measuredWeight += weight;
      weightedAccuracy += weight * topic.accuracy;
      measured += 1;
    }

    if (measuredWeight <= 0) {
      return Readiness(
        percent: 0,
        coveragePercent: 0,
        answeredQuestions: answered,
        measuredTopics: 0,
        totalTopics: topics.length,
        isMeasured: false,
      );
    }

    final double ratio = weightedAccuracy / measuredWeight;
    final int percent = (ratio * 100).round().clamp(0, 100);
    final int coverage = totalWeight <= 0
        ? 0
        : ((measuredWeight / totalWeight) * 100).round().clamp(0, 100);

    return Readiness(
      percent: percent,
      coveragePercent: coverage,
      answeredQuestions: answered,
      measuredTopics: measured,
      totalTopics: topics.length,
      isMeasured: true,
    );
  }
}

/// A topic worth revisiting, ordered worst-first.
class WeakTopic {
  const WeakTopic({
    required this.topicId,
    required this.attempts,
    required this.accuracyPercent,
    required this.weightPct,
  });

  final String topicId;
  final int attempts;
  final int accuracyPercent;
  final int weightPct;
}

/// Weak topics = measured topics under [weakBelowPercent], weighted so a weak
/// topic that carries 30% of the paper comes before one that carries 4%.
///
/// Unmeasured topics are NOT weak: a topic a child has not been taught is not a
/// weakness, and telling a parent it is would be wrong.
List<WeakTopic> weakTopics(
  List<TopicAttempts> topics, {
  int weakBelowPercent = 60,
  int limit = 3,
}) {
  final List<TopicAttempts> measured = topics
      .where((TopicAttempts topic) => topic.attempts >= minAttemptsForReadiness)
      .where((TopicAttempts topic) => topic.accuracy * 100 < weakBelowPercent)
      .toList();

  // Higher weight first, then lower accuracy: the topic costing the child the
  // most marks comes first.
  measured.sort((TopicAttempts a, TopicAttempts b) {
    final int byWeight = b.weightPct.compareTo(a.weightPct);
    if (byWeight != 0) return byWeight;
    return a.accuracy.compareTo(b.accuracy);
  });

  return <WeakTopic>[
    for (final TopicAttempts topic in measured.take(limit))
      WeakTopic(
        topicId: topic.topicId,
        attempts: topic.attempts,
        accuracyPercent: (topic.accuracy * 100).round(),
        weightPct: topic.weightPct,
      ),
  ];
}
