import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/prefs_service.dart';
import '../../goal/domain/goal_pack.dart';
import '../../goal/presentation/goal_plan_providers.dart';
import '../../goal/presentation/goal_providers.dart';
import '../domain/mastery.dart';

/// Per-topic answer counters, kept on the device next to the goal selection.
///
/// DELIBERATE LIMIT — this is the one place the V2 build keeps learning data
/// locally instead of in Firestore, and it is a beta compromise, not a design:
///
/// * `firestore.rules` is not touched in this build (docs/V2-JOURNEYS.md §8), so
///   there is no `learners/{uid}/topicStats` collection to write to;
/// * the counters feed a practice indicator and a weak-topic list only;
/// * they are wiped by "reset goal" and by clearing app data.
///
/// Moving them to `learners/{uid}/topicStats` (with a rules change and a DPDP
/// note) is REQUIRED before a real parent sees this on their report — it is on
/// docs/V2-VERIFY-CHECKLIST.md as a blocker, not a nice-to-have.
class TopicAttemptStore {
  const TopicAttemptStore(this._prefs);

  final PrefsService _prefs;

  /// `{topicId: {"a": attempts, "c": correct}}`.
  Map<String, Map<String, int>> read() {
    final String? raw = _prefs.topicAttemptsJson;
    if (raw == null || raw.isEmpty) return <String, Map<String, int>>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, Map<String, int>>{};
      final Map<String, Map<String, int>> out = <String, Map<String, int>>{};
      decoded.forEach((Object? topicId, Object? value) {
        if (topicId is String && value is Map) {
          final Object? a = value['a'];
          final Object? c = value['c'];
          final int attempts = a is int && a > 0 ? a : 0;
          final int correct = c is int && c > 0 ? c : 0;
          if (attempts > 0) {
            out[topicId] = <String, int>{
              'a': attempts,
              // Never more correct than attempted, even if the stored JSON lies.
              'c': correct > attempts ? attempts : correct,
            };
          }
        }
      });
      return out;
    } catch (_) {
      // A corrupted counter is a reset counter, never a crash on launch.
      return <String, Map<String, int>>{};
    }
  }

  Future<void> record(String topicId, {required bool correct}) async {
    if (topicId.isEmpty) return;
    final Map<String, Map<String, int>> current = read();
    final Map<String, int> entry =
        current[topicId] ?? <String, int>{'a': 0, 'c': 0};
    current[topicId] = <String, int>{
      'a': (entry['a'] ?? 0) + 1,
      'c': (entry['c'] ?? 0) + (correct ? 1 : 0),
    };
    await _prefs.setTopicAttemptsJson(jsonEncode(current));
  }
}

final Provider<TopicAttemptStore> topicAttemptStoreProvider =
    Provider<TopicAttemptStore>((ref) {
  return TopicAttemptStore(ref.watch(prefsServiceProvider));
});

/// The pack's topics joined with the learner's counters.
///
/// Weights come from the PACK, so the learner cannot edit the readiness
/// denominator; only the numerator (right/wrong) comes from local data.
final FutureProvider<List<TopicAttempts>> topicAttemptsProvider =
    FutureProvider<List<TopicAttempts>>((ref) async {
  final GoalSelection selection = ref.watch(goalSelectionProvider);
  if (!selection.hasGoal || !AppConfig.goalPacksEnabled) {
    return const <TopicAttempts>[];
  }
  final GoalPack? pack = await ref.watch(goalPackProvider(selection.goalId!).future);
  if (pack == null) return const <TopicAttempts>[];

  final Map<String, Map<String, int>> counters =
      ref.watch(topicAttemptStoreProvider).read();

  return <TopicAttempts>[
    for (final GoalTopic topic in pack.topics)
      TopicAttempts(
        topicId: topic.id,
        weightPct: topic.weightPct,
        attempts: counters[topic.id]?['a'] ?? 0,
        correct: counters[topic.id]?['c'] ?? 0,
      ),
  ];
});

final FutureProvider<Readiness> readinessProvider =
    FutureProvider<Readiness>((ref) async {
  final List<TopicAttempts> topics = await ref.watch(topicAttemptsProvider.future);
  return Readiness.compute(topics);
});

final FutureProvider<List<WeakTopic>> weakTopicsProvider =
    FutureProvider<List<WeakTopic>>((ref) async {
  final List<TopicAttempts> topics = await ref.watch(topicAttemptsProvider.future);
  return weakTopics(topics);
});
