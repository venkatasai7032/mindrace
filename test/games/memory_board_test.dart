import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/games/domain/memory_board.dart';

List<int> _pairIndexes(MemoryBoard board, int pairId) => <int>[
      for (int i = 0; i < board.cards.length; i++)
        if (board.cards[i].pairId == pairId) i
    ];

void main() {
  group('deal', () {
    test('deals two of every pair', () {
      final MemoryBoard board = MemoryBoard.deal(seed: 42);

      expect(board.totalCards, 12);
      expect(board.pairs, 6);
      for (int pair = 0; pair < 6; pair++) {
        expect(_pairIndexes(board, pair), hasLength(2));
      }
      expect(board.moves, 0);
      expect(board.pairsFound, 0);
      expect(board.pendingIndex, -1);
      expect(board.isComplete, isFalse);
    });

    test('is deterministic for the same seed', () {
      final MemoryBoard a = MemoryBoard.deal(seed: 7);
      final MemoryBoard b = MemoryBoard.deal(seed: 7);

      expect(
        a.cards.map((MemoryCard c) => c.pairId).toList(),
        b.cards.map((MemoryCard c) => c.pairId).toList(),
      );
    });

    test('honours a custom pair count', () {
      final MemoryBoard board = MemoryBoard.deal(seed: 1, pairs: 5);

      expect(board.totalCards, 10);
      expect(board.pairs, 5);
    });
  });

  group('flip', () {
    test('turning a matching pair keeps both cards face up', () {
      MemoryBoard board = MemoryBoard.deal(seed: 42);
      final List<int> pair = _pairIndexes(board, 0);

      board = board.flip(pair[0]);
      expect(board.pendingIndex, pair[0]);
      expect(board.cards[pair[0]].faceUp, isTrue);

      board = board.flip(pair[1]);
      expect(board.cards[pair[0]].matched, isTrue);
      expect(board.cards[pair[1]].matched, isTrue);
      expect(board.pairsFound, 1);
      expect(board.moves, 1);
      expect(board.pendingIndex, -1);
      expect(board.mismatchOpen, isFalse);
    });

    test('a wrong pair stays visible until it is resolved', () {
      MemoryBoard board = MemoryBoard.deal(seed: 42);
      final int a = _pairIndexes(board, 0)[0];
      final int b = _pairIndexes(board, 1)[0];

      board = board.flip(a);
      board = board.flip(b);

      expect(board.mismatchOpen, isTrue);
      expect(board.cards[a].faceUp, isTrue);
      expect(board.cards[b].faceUp, isTrue);
      expect(board.pairsFound, 0);
      expect(board.moves, 1);

      final MemoryBoard blocked = board.flip(_pairIndexes(board, 2)[0]);
      expect(identical(blocked, board), isTrue);

      board = board.resolveMismatch();
      expect(board.mismatchOpen, isFalse);
      expect(board.cards[a].faceUp, isFalse);
      expect(board.cards[b].faceUp, isFalse);
      expect(board.pendingIndex, -1);
    });

    test('ignores the same card twice and out-of-range indexes', () {
      final MemoryBoard board = MemoryBoard.deal(seed: 42).flip(0);

      expect(identical(board.flip(0), board), isTrue);
      expect(identical(board.flip(-1), board), isTrue);
      expect(identical(board.flip(99), board), isTrue);
    });

    test('clearing every pair completes the board and scores 60', () {
      MemoryBoard board = MemoryBoard.deal(seed: 42);

      for (int pair = 0; pair < 6; pair++) {
        final List<int> indexes = _pairIndexes(board, pair);
        board = board.flip(indexes[0]);
        board = board.flip(indexes[1]);
      }

      expect(board.isComplete, isTrue);
      expect(board.pairsFound, 6);
      expect(board.score, 60);
      expect(identical(board.flip(0), board), isTrue);
    });
  });
}
