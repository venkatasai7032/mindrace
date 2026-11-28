import 'flash_card.dart';
import 'srs_review.dart';

/// Which cards are worth showing today, in which order.
///
/// Order matters more than it looks: **due reviews first** (they are the whole
/// point of spacing), then a few new cards. A 40-minute "all 24 cards" session
/// loses to a 3-minute daily habit, so the free tier gets 5 new cards a day and
/// the queue is capped at [maxCards].
class StudyQueue {
  const StudyQueue({
    required this.cards,
    required this.dueCount,
    required this.newCount,
  });

  final List<FlashCard> cards;

  /// Due reviews included in [cards].
  final int dueCount;

  /// New cards included in [cards].
  final int newCount;

  static const StudyQueue empty =
      StudyQueue(cards: <FlashCard>[], dueCount: 0, newCount: 0);

  bool get isEmpty => cards.isEmpty;

  int get total => cards.length;

  /// New cards a free child may meet per lap day (premium raises it in Phase 11).
  static const int freeNewPerDay = 5;

  /// Hard cap on a single session, so the XP budget (2 XP × 20 = 40) holds.
  static const int maxCards = 20;

  factory StudyQueue.build({
    required List<FlashCard> cards,
    required Map<String, SrsReview> reviews,
    required String todayKey,
    required int classLevel,
    int newPerDay = freeNewPerDay,
    int limit = maxCards,
  }) {
    // Due reviews, most overdue first — deterministic on ties (by id).
    final List<FlashCard> due = <FlashCard>[];
    for (final FlashCard card in cards) {
      final SrsReview? review = reviews[card.id];
      if (review != null && review.isDue(todayKey)) due.add(card);
    }
    due.sort((FlashCard a, FlashCard b) {
      final SrsReview ra = reviews[a.id] ?? SrsReview.fresh(a.id, todayKey);
      final SrsReview rb = reviews[b.id] ?? SrsReview.fresh(b.id, todayKey);
      final int byDate = ra.dueDateKey.compareTo(rb.dueDateKey);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });

    // New cards: at or below the child's class, in id order (stable content).
    final List<FlashCard> fresh = <FlashCard>[
      for (final FlashCard card in cards)
        if (!reviews.containsKey(card.id) && card.classLevel <= classLevel + 1) card,
    ]..sort((FlashCard a, FlashCard b) => a.id.compareTo(b.id));

    final List<FlashCard> picked = <FlashCard>[];
    int dueCount = 0;
    for (final FlashCard card in due) {
      if (picked.length >= limit) break;
      picked.add(card);
      dueCount += 1;
    }
    int newCount = 0;
    for (final FlashCard card in fresh) {
      if (picked.length >= limit || newCount >= newPerDay) break;
      picked.add(card);
      newCount += 1;
    }

    return StudyQueue(
      cards: List<FlashCard>.unmodifiable(picked),
      dueCount: dueCount,
      newCount: newCount,
    );
  }
}
