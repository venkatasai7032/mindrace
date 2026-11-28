import '../../../core/utils/stable_random.dart';

/// One card on the memory board.
class MemoryCard {
  const MemoryCard({required this.pairId, this.faceUp = false, this.matched = false});

  /// 0 … pairs-1 — two cards share a `pairId`.
  final int pairId;
  final bool faceUp;
  final bool matched;

  MemoryCard copyWith({bool? faceUp, bool? matched}) => MemoryCard(
        pairId: pairId,
        faceUp: faceUp ?? this.faceUp,
        matched: matched ?? this.matched,
      );
}

/// Memory Match (spec §7.4): 6 pairs, 90 seconds, flip two cards.
///
/// Pure Dart and fully deterministic (`seed`), so a unit test can play a whole
/// board without a widget, and a bug report can be replayed.
class MemoryBoard {
  const MemoryBoard({
    required this.cards,
    required this.pairs,
    required this.pendingIndex,
    required this.moves,
    required this.pairsFound,
    required this.mismatchOpen,
  });

  final List<MemoryCard> cards;
  final int pairs;

  /// The first card of an unfinished pair, or -1.
  final int pendingIndex;

  final int moves;
  final int pairsFound;

  /// True while a wrong pair is still visible; the UI waits ~700 ms then calls
  /// `resolveMismatch()`.
  final bool mismatchOpen;

  /// Deal a board of [pairs] pairs, shuffled deterministically from [seed].
  factory MemoryBoard.deal({required int seed, int pairs = 6}) {
    final List<MemoryCard> deck = <MemoryCard>[
      for (int pair = 0; pair < pairs; pair++)
        MemoryCard(pairId: pair),
      for (int pair = 0; pair < pairs; pair++)
        MemoryCard(pairId: pair),
    ];
    StableRandom(seed).shuffle(deck);
    return MemoryBoard(
      cards: List<MemoryCard>.unmodifiable(deck),
      pairs: pairs,
      pendingIndex: -1,
      moves: 0,
      pairsFound: 0,
      mismatchOpen: false,
    );
  }

  bool get isComplete => pairsFound >= pairs;

  int get totalCards => cards.length;

  /// Flat score for the result card: found pairs × 10, minus nothing. A child
  /// is never punished in coins or XP for taking a while.
  int get score => pairsFound * 10;

  /// Flip a card. Ignored while a wrong pair is still showing, and for cards
  /// that are already matched or face up.
  MemoryBoard flip(int index) {
    if (index < 0 || index >= cards.length) return this;
    if (isComplete || mismatchOpen) return this;

    final MemoryCard card = cards[index];
    if (card.faceUp || card.matched) return this;

    final List<MemoryCard> next = List<MemoryCard>.of(cards);
    next[index] = card.copyWith(faceUp: true);

    if (pendingIndex < 0) {
      return _with(cards: next, pendingIndex: index);
    }

    final MemoryCard first = next[pendingIndex];
    final bool match = first.pairId == card.pairId;

    if (match) {
      next[pendingIndex] = first.copyWith(faceUp: true, matched: true);
      next[index] = next[index].copyWith(matched: true);
      return _with(
        cards: next,
        pendingIndex: -1,
        moves: moves + 1,
        pairsFound: pairsFound + 1,
      );
    }

    return _with(
      cards: next,
      pendingIndex: pendingIndex,
      moves: moves + 1,
      mismatchOpen: true,
    );
  }

  /// Close the two mismatched cards. Safe to call when nothing is open.
  MemoryBoard resolveMismatch() {
    if (!mismatchOpen) return this;
    final List<MemoryCard> next = <MemoryCard>[
      for (final MemoryCard card in cards)
        card.matched ? card : card.copyWith(faceUp: false),
    ];
    return _with(cards: next, pendingIndex: -1, mismatchOpen: false);
  }

  MemoryBoard _with({
    List<MemoryCard>? cards,
    int? pendingIndex,
    int? moves,
    int? pairsFound,
    bool? mismatchOpen,
  }) {
    return MemoryBoard(
      cards: cards ?? this.cards,
      pairs: pairs,
      pendingIndex: pendingIndex ?? this.pendingIndex,
      moves: moves ?? this.moves,
      pairsFound: pairsFound ?? this.pairsFound,
      mismatchOpen: mismatchOpen ?? this.mismatchOpen,
    );
  }
}
