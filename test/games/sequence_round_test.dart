import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/games/domain/sequence_round.dart';

/// Repeat the whole sequence of [round] correctly.
SequenceRound _replay(SequenceRound round) {
  SequenceRound next = round;
  for (final int step in round.sequence) {
    next = next.input(step);
  }
  return next;
}

void main() {
  group('start', () {
    test('begins at level 1 with three steps', () {
      final SequenceRound round = SequenceRound.start(seed: 99);

      expect(round.level, 1);
      expect(round.sequence, hasLength(3));
      expect(round.cursor, 0);
      expect(round.lives, 1);
      expect(round.isPlaying, isTrue);
      expect(round.score, 0);
    });

    test('only uses the four pads, and is deterministic', () {
      final SequenceRound a = SequenceRound.start(seed: 5);
      final SequenceRound b = SequenceRound.start(seed: 5);

      expect(a.sequence, b.sequence);
      for (final int step in a.sequence) {
        expect(step, inInclusiveRange(0, SequenceRound.pads - 1));
      }
    });
  });

  group('input', () {
    test('a full replay completes the level', () {
      final SequenceRound round = _replay(SequenceRound.start(seed: 11));

      expect(round.completed, isTrue);
      expect(round.cursor, round.sequence.length);
      expect(round.isPlaying, isFalse);
    });

    test('one miss is forgiven at the start', () {
      final SequenceRound round = SequenceRound.start(seed: 11);
      final int wrong = (round.sequence.first + 1) % SequenceRound.pads;

      final SequenceRound after = round.input(wrong);

      expect(after.failed, isFalse);
      expect(after.lives, 0);
      expect(after.cursor, 0);
    });

    test('a second miss ends the run', () {
      final SequenceRound round = SequenceRound.start(seed: 11);
      final int wrong = (round.sequence.first + 1) % SequenceRound.pads;

      final SequenceRound after = round.input(wrong).input(wrong);

      expect(after.failed, isTrue);
      expect(after.isPlaying, isFalse);
      expect(after.score, 0);
    });

    test('ignores pads outside 0..3 and input after the run ends', () {
      final SequenceRound round = SequenceRound.start(seed: 11);

      expect(identical(round.input(-1), round), isTrue);
      expect(identical(round.input(4), round), isTrue);

      final SequenceRound failed = round.input((round.sequence.first + 1) % 4)
          .input((round.sequence.first + 2) % 4);
      expect(identical(failed.input(0), failed), isTrue);
    });
  });

  group('nextLevel', () {
    test('grows the sequence by one step and scores the finished level', () {
      final SequenceRound completed = _replay(SequenceRound.start(seed: 11));
      final SequenceRound next = completed.nextLevel();

      expect(next.level, 2);
      expect(next.sequence, hasLength(4));
      expect(next.cursor, 0);
      expect(next.lives, 1);
      expect(next.isPlaying, isTrue);
      expect(next.score, 1);
    });

    test('is a no-op until the level is completed', () {
      final SequenceRound round = SequenceRound.start(seed: 11);
      expect(identical(round.nextLevel(), round), isTrue);
    });

    test('stops growing at 12 steps', () {
      SequenceRound round = SequenceRound.start(seed: 3);
      for (int level = 1; level < SequenceRound.maxLevel; level++) {
        round = _replay(round).nextLevel();
      }

      expect(round.level, SequenceRound.maxLevel);
      expect(round.sequence, hasLength(SequenceRound.maxLevel));

      final SequenceRound capped = _replay(round).nextLevel();
      expect(capped.level, SequenceRound.maxLevel);
      expect(capped.sequence, hasLength(SequenceRound.maxLevel));
    });
  });
}
