import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/learn/domain/flash_card.dart';
import 'package:mindrace/features/learn/domain/srs_review.dart';
import 'package:mindrace/features/learn/domain/study_queue.dart';

const String _today = '20261128';

FlashCard _card(String id, {int classLevel = 6}) => FlashCard(
      id: id,
      subject: 'maths',
      classLevel: classLevel,
      frontEn: 'front $id',
      frontTe: 'ముందు $id',
      backEn: 'back $id',
      backTe: 'వెనుక $id',
    );

SrsReview _due(String cardId, String dueDateKey) => SrsReview(
      cardId: cardId,
      dueDateKey: dueDateKey,
      intervalDays: 1,
      reps: 1,
      lapses: 0,
      ease: 2.5,
    );

List<FlashCard> _cards(int count, {int classLevel = 6}) => <FlashCard>[
      for (int i = 0; i < count; i++)
        _card('c${i.toString().padLeft(2, '0')}', classLevel: classLevel),
    ];

void main() {
  group('build', () {
    test('with no history, takes new cards up to the daily limit', () {
      final StudyQueue queue = StudyQueue.build(
        cards: _cards(24),
        reviews: <String, SrsReview>{},
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.total, StudyQueue.freeNewPerDay);
      expect(queue.newCount, StudyQueue.freeNewPerDay);
      expect(queue.dueCount, 0);
      expect(queue.isEmpty, isFalse);
    });

    test('due reviews come first, most overdue first', () {
      final StudyQueue queue = StudyQueue.build(
        cards: _cards(10),
        reviews: <String, SrsReview>{
          'c05': _due('c05', '20261125'),
          'c02': _due('c02', '20261120'),
          'c09': _due('c09', '20261128'),
        },
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.dueCount, 3);
      expect(queue.cards.take(3).map((FlashCard c) => c.id).toList(),
          <String>['c02', 'c05', 'c09']);
      expect(queue.newCount, StudyQueue.freeNewPerDay);
    });

    test('cards that are not due yet stay out of the queue', () {
      final StudyQueue queue = StudyQueue.build(
        cards: _cards(6),
        reviews: <String, SrsReview>{
          'c00': _due('c00', '20261128'),
          'c01': _due('c01', '20261205'),
          'c02': _due('c02', '20261220'),
        },
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.cards.any((FlashCard c) => c.id == 'c01'), isFalse);
      expect(queue.cards.any((FlashCard c) => c.id == 'c02'), isFalse);
      expect(queue.cards.first.id, 'c00');
    });

    test('a reviewed card is never offered as new again', () {
      final StudyQueue queue = StudyQueue.build(
        cards: _cards(8),
        reviews: <String, SrsReview>{'c00': _due('c00', '20261220')},
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.cards.any((FlashCard c) => c.id == 'c00'), isFalse);
      expect(queue.newCount, StudyQueue.freeNewPerDay);
    });

    test('never exceeds the session cap even with many due cards', () {
      final StudyQueue queue = StudyQueue.build(
        cards: _cards(40),
        reviews: <String, SrsReview>{
          for (int i = 0; i < 40; i++)
            'c${i.toString().padLeft(2, '0')}': _due(
              'c${i.toString().padLeft(2, '0')}',
              '20261101',
            ),
        },
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.total, StudyQueue.maxCards);
      expect(queue.dueCount, StudyQueue.maxCards);
      expect(queue.newCount, 0);
    });

    test('respects the class band for new cards', () {
      final List<FlashCard> cards = <FlashCard>[
        _card('easy', classLevel: 6),
        _card('same', classLevel: 7),
        _card('hard', classLevel: 10),
      ];
      final StudyQueue queue = StudyQueue.build(
        cards: cards,
        reviews: <String, SrsReview>{},
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.cards.map((FlashCard c) => c.id).toList(), <String>['easy', 'same']);
    });

    test('is deterministic for the same input', () {
      final StudyQueue a = StudyQueue.build(
        cards: _cards(24),
        reviews: <String, SrsReview>{},
        todayKey: _today,
        classLevel: 6,
      );
      final StudyQueue b = StudyQueue.build(
        cards: _cards(24),
        reviews: <String, SrsReview>{},
        todayKey: _today,
        classLevel: 6,
      );

      expect(
        a.cards.map((FlashCard c) => c.id).toList(),
        b.cards.map((FlashCard c) => c.id).toList(),
      );
    });

    test('an empty deck gives an empty queue', () {
      final StudyQueue queue = StudyQueue.build(
        cards: const <FlashCard>[],
        reviews: <String, SrsReview>{},
        todayKey: _today,
        classLevel: 6,
      );

      expect(queue.isEmpty, isTrue);
      expect(queue.total, 0);
    });
  });
}
