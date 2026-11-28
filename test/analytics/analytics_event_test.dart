import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/analytics/analytics_event.dart';
import 'package:mindrace/core/analytics/analytics_service.dart';

void main() {
  group('names', () {
    test('are snake_case and unique', () {
      final Set<String> names =
          AnalyticsEvent.values.map((AnalyticsEvent e) => e.name).toSet();

      expect(names, hasLength(AnalyticsEvent.values.length));
      for (final String name in names) {
        expect(
          RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name),
          isTrue,
          reason: name,
        );
      }
    });

    test('byName round-trips', () {
      for (final AnalyticsEvent event in AnalyticsEvent.values) {
        expect(AnalyticsEvent.byName(event.name), event);
      }
      expect(AnalyticsEvent.byName('nope'), isNull);
    });
  });

  group('AnalyticsRecord.of', () {
    test('accepts an allow-listed numeric/bool payload', () {
      final AnalyticsRecord record = AnalyticsRecord.of(
        AnalyticsEvent.quizLadderSettled,
        <String, Object>{'score': 150, 'correct': 9, 'perfect': false, 'paid': true},
      );

      expect(record.toMap()['name'], 'quiz_ladder_settled');
      expect(record.toMap()['score'], 150);
    });

    test('accepts a short code string', () {
      final AnalyticsRecord record = AnalyticsRecord.of(
        AnalyticsEvent.gameFinished,
        <String, Object>{'gameId': 'quick_maths', 'score': 40, 'paid': true},
      );

      expect(record.params['gameId'], 'quick_maths');
    });

    test('refuses a parameter that is not on the allow-list', () {
      expect(
        () => AnalyticsRecord.of(
          AnalyticsEvent.gameFinished,
          <String, Object>{'nickname': 'arjun'},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('refuses free text in a code field', () {
      expect(
        () => AnalyticsRecord.of(
          AnalyticsEvent.cardReviewed,
          <String, Object>{'rating': 'my name is Arjun'},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('refuses null and nested values', () {
      expect(
        () => AnalyticsRecord.of(
          AnalyticsEvent.consentAccepted,
          <String, Object>{'version': <String>['v', '1']},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('the result is immutable', () {
      final AnalyticsRecord record = AnalyticsRecord.of(AnalyticsEvent.appOpened);
      expect(
        () => record.params['x'] = 1,
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('InMemoryAnalyticsService', () {
    test('keeps every record in order', () {
      final InMemoryAnalyticsService service = InMemoryAnalyticsService();
      service.log(AnalyticsRecord.of(AnalyticsEvent.appOpened));
      service.log(AnalyticsRecord.of(AnalyticsEvent.revisionCompleted, <String, Object>{'cards': 5}));

      expect(service.records, hasLength(2));
      expect(service.records.first.event, AnalyticsEvent.appOpened);
      expect(service.records.last.params['cards'], 5);
    });
  });
}
