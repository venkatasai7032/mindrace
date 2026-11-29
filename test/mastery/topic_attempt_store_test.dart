import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/services/prefs_service.dart';
import 'package:mindrace/features/mastery/presentation/mastery_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The counters feed the parent report, so the ways they can go wrong matter:
/// a corrupted blob must reset rather than crash, and `correct` must never
/// exceed `attempts` (a stored 9-of-4 would show >100% accuracy).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<PrefsService> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return PrefsService.load();
  }

  group('TopicAttemptStore', () {
    test('an empty store has no counters', () async {
      final TopicAttemptStore store =
          TopicAttemptStore(await prefsWith(<String, Object>{}));

      expect(store.read(), isEmpty);
    });

    test('record() counts attempts and correct answers separately', () async {
      final TopicAttemptStore store =
          TopicAttemptStore(await prefsWith(<String, Object>{}));

      await store.record('arith_basic', correct: true);
      await store.record('arith_basic', correct: false);
      await store.record('arith_basic', correct: true);
      await store.record('reason_series', correct: false);

      final Map<String, Map<String, int>> data = store.read();
      expect(data['arith_basic']!['a'], 3);
      expect(data['arith_basic']!['c'], 2);
      expect(data['reason_series']!['a'], 1);
      expect(data['reason_series']!['c'], 0);
    });

    test('counters survive a new store instance (they are persisted)', () async {
      final PrefsService prefs = await prefsWith(<String, Object>{});
      await TopicAttemptStore(prefs).record('gk_ap', correct: true);

      // Same SharedPreferences instance, new store: the JSON round-trips.
      expect(TopicAttemptStore(prefs).read()['gk_ap']!['a'], 1);
    });

    test('a corrupted blob resets instead of throwing', () async {
      final TopicAttemptStore store = TopicAttemptStore(
        await prefsWith(<String, Object>{'goal.topic_attempts': '{not json'}),
      );

      expect(store.read(), isEmpty);
    });

    test('a JSON value of the wrong shape resets instead of throwing', () async {
      final TopicAttemptStore store = TopicAttemptStore(
        await prefsWith(<String, Object>{'goal.topic_attempts': '[1,2,3]'}),
      );

      expect(store.read(), isEmpty);
    });

    test('correct is clamped to attempts', () async {
      // Hand-written bad data: 9 correct out of 4 attempts.
      final TopicAttemptStore store = TopicAttemptStore(
        await prefsWith(<String, Object>{
          'goal.topic_attempts': '{"arith_basic":{"a":4,"c":9}}',
        }),
      );

      final Map<String, int> entry = store.read()['arith_basic']!;
      expect(entry['a'], 4);
      expect(entry['c'], 4); // clamped, so accuracy can never exceed 100%
    });

    test('an empty topic id is ignored rather than creating a blank key', () async {
      final TopicAttemptStore store =
          TopicAttemptStore(await prefsWith(<String, Object>{}));

      await store.record('', correct: true);

      expect(store.read(), isEmpty);
    });

    test('zero-attempt entries are dropped on read', () async {
      final TopicAttemptStore store = TopicAttemptStore(
        await prefsWith(<String, Object>{
          'goal.topic_attempts': '{"ghost":{"a":0,"c":0}}',
        }),
      );

      expect(store.read(), isEmpty);
    });
  });
}
