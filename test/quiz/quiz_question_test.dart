import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/quiz/domain/quiz_question.dart';

Map<String, dynamic> _raw({
  String? id = 'q_1',
  int correct = 0,
  List<String> optionsEn = const <String>['a', 'b', 'c', 'd'],
  List<String> optionsTe = const <String>['అ', 'ఆ', 'ఇ', 'ఈ'],
}) {
  return <String, dynamic>{
    'id': id,
    'subject': 'science',
    'classLevel': 7,
    'difficulty': 2,
    'topic': 'light',
    'q': <String, String>{'en': 'What is light?', 'te': 'కాంతి అంటే ఏమిటి?'},
    'options': <String, List<String>>{'en': optionsEn, 'te': optionsTe},
    'correct': correct,
    'explain': <String, String>{
      'en': 'Light is a form of energy.',
      'te': 'కాంతి ఒక శక్తి రూపం.',
    },
    'hint': <String, String>{'en': 'Think about the sun.', 'te': 'సూర్యుడి గురించి ఆలోచించు.'},
  };
}

void main() {
  group('Question.fromJson', () {
    test('reads the bilingual fields and the correct index', () {
      final Question q = Question.fromJson(_raw(correct: 2));

      expect(q.id, 'q_1');
      expect(q.subject, 'science');
      expect(q.classLevel, 7);
      expect(q.difficulty, 2);
      expect(q.correctIndex, 2);
      expect(q.textEn, 'What is light?');
      expect(q.textTe, 'కాంతి అంటే ఏమిటి?');
      expect(q.optionsEn, hasLength(4));
      expect(q.optionsTe, hasLength(4));
      expect(q.explanationTe, isNotEmpty);
      expect(q.hintEn, isNotEmpty);
    });

    test('language helpers fall back to English for any other locale', () {
      final Question q = Question.fromJson(_raw());

      expect(q.text('te'), 'కాంతి అంటే ఏమిటి?');
      expect(q.options('te').first, 'అ');
      expect(q.explanation('te'), 'కాంతి ఒక శక్తి రూపం.');
      expect(q.hint('te'), 'సూర్యుడి గురించి ఆలోచించు.');

      expect(q.text('en'), 'What is light?');
      expect(q.text('hi'), 'What is light?');
      expect(q.options('hi'), q.optionsEn);
    });

    test('rejects a question without an id', () {
      expect(
        () => Question.fromJson(_raw(id: '')),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Question.fromJson(_raw(id: null)),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a question without exactly four options per language', () {
      expect(
        () => Question.fromJson(
          _raw(optionsEn: const <String>['a', 'b', 'c']),
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Question.fromJson(
          _raw(optionsTe: const <String>['అ', 'ఆ', 'ఇ', 'ఈ', 'ఉ']),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a correct index outside 0..3', () {
      expect(
        () => Question.fromJson(_raw(correct: 4)),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Question.fromJson(_raw(correct: -1)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
