import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/app_providers.dart';
import '../../lap/data/daily_task_catalog.dart';
import '../../lap/presentation/lap_providers.dart';
import '../../premium/presentation/premium_providers.dart';
import '../data/flashcard_deck.dart';
import '../data/srs_repository.dart';
import '../domain/flash_card.dart';
import '../domain/srs_review.dart';
import '../domain/study_queue.dart';

/// The bundled deck.
final FutureProvider<FlashCardDeck> flashCardDeckProvider =
    FutureProvider<FlashCardDeck>(
  (ref) => FlashCardDeck.load(remote: ref.watch(contentSourceProvider)),
);

final Provider<SrsRepository> srsRepositoryProvider = Provider<SrsRepository>(
  (ref) => SrsRepository(ref.watch(firestoreProvider)),
);

/// Live spaced-repetition state for the active racer.
final StreamProvider<Map<String, SrsReview>> reviewsProvider =
    StreamProvider<Map<String, SrsReview>>((ref) {
  final LapTarget? target = ref.watch(lapTargetProvider);
  if (target == null) {
    return Stream<Map<String, SrsReview>>.value(<String, SrsReview>{});
  }
  return ref.watch(srsRepositoryProvider).watchReviews(
        parentUid: target.parentUid,
        childId: target.childId,
      );
});

/// Today's queue: due reviews first, then up to 5 new cards.
final Provider<StudyQueue> studyQueueProvider = Provider<StudyQueue>((ref) {
  final FlashCardDeck? deck = ref.watch(flashCardDeckProvider).value;
  final Map<String, SrsReview> reviews =
      ref.watch(reviewsProvider).value ?? <String, SrsReview>{};
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;

  if (deck == null || target == null || dateKey == null) {
    return StudyQueue.empty;
  }
  return StudyQueue.build(
    cards: deck.cards,
    reviews: reviews,
    todayKey: dateKey,
    classLevel: target.classLevel,
    // Premium sees more new cards a day; due reviews are never capped by tier.
    newPerDay: ref.watch(newCardsPerDayProvider),
  );
});

/// All cards, for the per-subject counts on the Learn screen.
final Provider<List<FlashCard>> allCardsProvider = Provider<List<FlashCard>>(
  (ref) => ref.watch(flashCardDeckProvider).value?.cards ?? const <FlashCard>[],
);

/// Rate a card: writes the SRS state, then (best effort) the 2 XP of practice.
///
/// The XP call is deliberately *not* fatal: a lost practice line must never
/// stop the child from finishing a revision session.
typedef RateCard = Future<void> Function(FlashCard card, SrsRating rating);

final Provider<RateCard> rateCardProvider = Provider<RateCard>((ref) {
  return (FlashCard card, SrsRating rating) async {
    final LapTarget? target = ref.read(lapTargetProvider);
    final String? dateKey = ref.read(todayKeyProvider).value;
    if (target == null || dateKey == null) {
      throw const AppFailure(FailureKind.unknown, debugCode: 'learn-not-ready');
    }

    final Map<String, SrsReview> reviews =
        ref.read(reviewsProvider).value ?? <String, SrsReview>{};
    final SrsReview state =
        reviews[card.id] ?? SrsReview.fresh(card.id, dateKey);
    final SrsReview next = SrsScheduler.review(
      state: state,
      rating: rating,
      todayKey: dateKey,
    );

    await ref.read(srsRepositoryProvider).saveReview(
          parentUid: target.parentUid,
          childId: target.childId,
          review: next,
        );

    final List<DailyTask> tasks = ref.read(todayTasksProvider);
    try {
      await ref.read(lapRepositoryProvider).awardPractice(
            parentUid: target.parentUid,
            childId: target.childId,
            dateKey: dateKey,
            taskIds:
                tasks.map((DailyTask task) => task.id).toList(growable: false),
            classLevel: target.classLevel,
            medium: target.medium,
            cardId: card.id,
          );
    } catch (_) {
      // Practice XP is a bonus, never a gate. The card is already scheduled.
    }
    return;
  };
});

/// XP already earned from practice today (for the "40 XP a day" hint).
final Provider<int> practiceXpTodayProvider = Provider<int>(
  (ref) => ref.watch(todayLapProvider).value?.practiceXp ?? 0,
);
