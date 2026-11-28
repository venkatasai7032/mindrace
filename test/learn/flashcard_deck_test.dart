import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/learn/data/flashcard_deck.dart';
import 'package:mindrace/features/learn/domain/flash_card.dart';
import 'package:mindrace/features/learn/domain/study_queue.dart';

Map<String, dynamic> _raw({
  String id = 'm1',
  String frontEn = 'front',
  String frontTe = 'ముందు',
  String backEn = 'back',
  String backTe = 'వెనుక',
}) {
  return <String, dynamic>{
    'id': id,
    'subject': 'maths',
    'classLevel': 7,
    'front': <String, String>{'en': frontEn, 'te': frontTe},
    'back': <String, String>{'en': backEn, 'te': backTe},
  };
}

String _deck(List<Map<String, dynamic>> cards) =>
    jsonEncode(<String, dynamic>{'version': 1, 'cards': cards});

List<Map<String, dynamic>> _cards(int count) => <Map<String, dynamic>>[
      for (int i = 0; i < count; i++) _raw(id: 'c${i.toString().padLeft(2, '0')}'),
    ];

void main() {
  group('FlashCard.fromJson', () {
    test('reads both languages and the metadata', () {
      final FlashCard card = FlashCard.fromJson(_raw());

      expect(card.id, 'm1');
      expect(card.subject, 'maths');
      expect(card.classLevel, 7);
      expect(card.front('en'), 'front');
      expect(card.front('te'), 'ముందు');
      expect(card.back('te'), 'వెనుక');
      expect(card.front('hi'), 'front');
    });

    test('rejects a card without an id', () {
      expect(
        () => FlashCard.fromJson(_raw(id: '')),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a card that is missing one language', () {
      expect(
        () => FlashCard.fromJson(_raw(frontTe: '')),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => FlashCard.fromJson(_raw(backTe: '')),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('FlashCardDeck.fromJsonString', () {
    test('reads a valid deck', () {
      final FlashCardDeck deck =
          FlashCardDeck.fromJsonString(_deck(_cards(10)));

      expect(deck.cards, hasLength(10));
    });

    test('rejects a root that is not an object', () {
      expect(
        () => FlashCardDeck.fromJsonString('[]'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a missing cards list', () {
      expect(
        () => FlashCardDeck.fromJsonString('{"version": 1}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate ids', () {
      final List<Map<String, dynamic>> cards = _cards(6)..add(_raw(id: 'c01'));
      expect(
        () => FlashCardDeck.fromJsonString(_deck(cards)),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a deck smaller than one session', () {
      final List<Map<String, dynamic>> cards =
          _cards(FlashCardDeck.minimumCards - 1);
      expect(
        () => FlashCardDeck.fromJsonString(_deck(cards)),
        throwsA(isA<FormatException>()),
      );
      expect(FlashCardDeck.minimumCards, StudyQueue.freeNewPerDay + 1);
    });
  });
}
