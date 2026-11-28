import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/quiz/data/quiz_bank.dart';
import 'package:mindrace/features/quiz/domain/quiz_question.dart';

import 'question_fixture.dart';

String _json(List<Question> questions, {String? duplicateId}) {
  final List<Map<String, dynamic>> raw = questions.map((Question q) {
    return <String, dynamic>{
      'id': q.id,
      'subject': q.subject,
      'classLevel': q.classLevel,
      'difficulty': q.difficulty,
      'topic': q.topic,
      'q': <String, String>{'en': q.textEn, 'te': q.textTe},
      'options': <String, List<String>>{'en': q.optionsEn, 'te': q.optionsTe},
      'correct': q.correctIndex,
      'explain': <String, String>{'en': q.explanationEn, 'te': q.explanationTe},
      'hint': <String, String>{'en': q.hintEn, 'te': q.hintTe},
      if (q.isDraft) 'reviewStatus': 'draft',
    };
  }).toList();

  if (duplicateId != null && raw.isNotEmpty) {
    final Map<String, dynamic> copy = Map<String, dynamic>.of(raw.first);
    copy['id'] = duplicateId;
    raw.add(copy);
  }

  return jsonEncode(<String, dynamic>{'version': 1, 'questions': raw});
}

void main() {
  group('QuizBank.fromJsonString', () {
    test('reads a valid bank', () {
      final QuizBank bank = QuizBank.fromJsonString(_json(fakeBank()));

      expect(bank.questions, hasLength(45));
      expect(bank.questions.first, isA<Question>());
    });

    test('rejects a root that is not an object', () {
      expect(
        () => QuizBank.fromJsonString('[]'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a missing questions list', () {
      expect(
        () => QuizBank.fromJsonString('{"version": 1}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate ids', () {
      expect(
        () => QuizBank.fromJsonString(_json(fakeBank(), duplicateId: 'q_1_0')),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a bank that is too small for one ladder', () {
      final List<Question> small = fakeBank(perTier: 4); // 12 < 15
      expect(
        () => QuizBank.fromJsonString(_json(small)),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('ladder', () {
    final QuizBank bank = QuizBank.fromJsonString(_json(fakeBank()));

    test('picks 15 questions, five per difficulty in order', () {
      final List<Question> ladder =
          bank.ladder(childId: 'c1', dateKey: '20261128', classLevel: 6);

      expect(ladder, hasLength(AppConfig.quizLadderSize));
      for (int i = 0; i < 5; i++) {
        expect(ladder[i].difficulty, 1);
        expect(ladder[i + 5].difficulty, 2);
        expect(ladder[i + 10].difficulty, 3);
      }
    });

    test('never repeats a question', () {
      final List<Question> ladder =
          bank.ladder(childId: 'c1', dateKey: '20261128', classLevel: 6);
      final Set<String> ids = ladder.map((Question q) => q.id).toSet();

      expect(ids, hasLength(AppConfig.quizLadderSize));
    });

    test('is deterministic for the same child and lap day', () {
      final List<String> a = bank
          .ladder(childId: 'c1', dateKey: '20261128', classLevel: 6)
          .map((Question q) => q.id)
          .toList();
      final List<String> b = bank
          .ladder(childId: 'c1', dateKey: '20261128', classLevel: 6)
          .map((Question q) => q.id)
          .toList();

      expect(a, b);
    });

    test('prefers the child class band when the pool is deep enough', () {
      final List<Question> all = <Question>[
        for (int i = 0; i < 15; i++) fakeQuestion(id: 'easy$i', classLevel: 6),
        for (int i = 0; i < 15; i++)
          fakeQuestion(id: 'mid$i', difficulty: 2, classLevel: 7),
        for (int i = 0; i < 15; i++)
          fakeQuestion(id: 'hard$i', difficulty: 3, classLevel: 8),
      ];
      final QuizBank deep = QuizBank.fromJsonString(_json(all));
      final List<Question> ladder =
          deep.ladder(childId: 'c1', dateKey: '20261128', classLevel: 6);

      expect(ladder, hasLength(15));
      // class 6 → pool is class <= 7: the class-8 hard questions are skipped and
      // the hard segment is backfilled from the closest tier (medium).
      expect(ladder.where((Question q) => q.classLevel <= 7).length, 15);
      expect(
        ladder.sublist(10).every((Question q) => q.difficulty == 2),
        isTrue,
      );
    });

    test('backfills a thin tier instead of returning a short ladder', () {
      // Only easy questions: segments 2 and 3 must be filled from difficulty 1.
      final List<Question> easyOnly = <Question>[
        for (int i = 0; i < 18; i++) fakeQuestion(id: 'e$i', classLevel: 6),
      ];
      final QuizBank thin = QuizBank.fromJsonString(_json(easyOnly));
      final List<Question> ladder =
          thin.ladder(childId: 'c1', dateKey: '20261128', classLevel: 6);

      expect(ladder, hasLength(15));
      expect(ladder.map((Question q) => q.id).toSet(), hasLength(15));
    });

    test('a different lap day draws a different ladder', () {
      final Set<String> a = bank
          .ladder(childId: 'c1', dateKey: '20261128', classLevel: 6)
          .map((Question q) => q.id)
          .toSet();
      final Set<String> b = bank
          .ladder(childId: 'c1', dateKey: '20261129', classLevel: 6)
          .map((Question q) => q.id)
          .toSet();

      expect(
        a.difference(b).isNotEmpty || b.difference(a).isNotEmpty,
        isTrue,
        reason: 'a new day must not repeat yesterday exactly',
      );
    });
  });

  group('reviewStatus (Phase 11 content gate)', () {
    test('a draft is dropped when drafts are excluded', () {
      final List<Question> bank = fakeBank()..[0] = fakeQuestion(id: 'q_draft', isDraft: true);
      final QuizBank served = QuizBank.fromJsonString(_json(bank), includeDrafts: false);

      expect(served.questions, hasLength(44));
      expect(served.questions.any((Question q) => q.id == 'q_draft'), isFalse);
    });

    test('the same bank keeps the draft when drafts are included (tooling/tests)', () {
      final List<Question> bank = fakeBank()..[0] = fakeQuestion(id: 'q_draft', isDraft: true);
      final QuizBank all = QuizBank.fromJsonString(_json(bank), includeDrafts: true);

      expect(all.questions, hasLength(45));
      expect(all.questions.firstWhere((Question q) => q.id == 'q_draft').isDraft, isTrue);
    });

    test('a missing reviewStatus means reviewed, not draft', () {
      final QuizBank bank = QuizBank.fromJsonString(_json(fakeBank()), includeDrafts: false);

      expect(bank.questions, hasLength(45));
      expect(bank.questions.every((Question q) => q.isDraft), isFalse);
    });

    test('a bank of nothing but drafts fails instead of serving an empty quiz', () {
      final List<Question> drafts = <Question>[
        for (int i = 0; i < 15; i++) fakeQuestion(id: 'd_$i', isDraft: true),
      ];

      expect(
        () => QuizBank.fromJsonString(_json(drafts), includeDrafts: false),
        throwsA(isA<FormatException>()),
      );
      expect(QuizBank.fromJsonString(_json(drafts), includeDrafts: true).questions,
          hasLength(15));
    });
  });
}
