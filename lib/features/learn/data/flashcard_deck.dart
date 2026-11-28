import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle;

import '../../../core/content/content_loader.dart';
import '../../../core/content/content_source.dart';
import '../domain/flash_card.dart';
import '../domain/study_queue.dart';

/// The bundled study deck (Phase 8 publishes full decks to the CDN).
class FlashCardDeck {
  const FlashCardDeck(this.cards);

  final List<FlashCard> cards;

  static const String assetPath = 'assets/content/flashcards.json';

  /// Smallest usable deck — a session of 5 new cards plus the queue cap.
  static const int minimumCards = StudyQueue.freeNewPerDay + 1;

  static Future<FlashCardDeck> load({AssetBundle? bundle, ContentSource? remote}) {
    return ContentLoader(
      fileName: 'flashcards.json',
      remote: remote,
      bundle: bundle,
    ).loadValidated<FlashCardDeck>(fromJsonString);
  }

  static FlashCardDeck fromJsonString(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('flashcards.json: root must be a JSON object');
    }
    final Object? raw = decoded['cards'];
    if (raw is! List<dynamic>) {
      throw const FormatException('flashcards.json: "cards" must be a list');
    }

    final List<FlashCard> parsed = <FlashCard>[];
    final Set<String> ids = <String>{};
    for (final Object? item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final FlashCard card = FlashCard.fromJson(item);
      if (!ids.add(card.id)) {
        throw FormatException('flashcards.json: duplicate id ${card.id}');
      }
      parsed.add(card);
    }

    if (parsed.length < minimumCards) {
      throw FormatException(
        'flashcards.json: need at least $minimumCards cards, found ${parsed.length}',
      );
    }
    return FlashCardDeck(List<FlashCard>.unmodifiable(parsed));
  }
}
