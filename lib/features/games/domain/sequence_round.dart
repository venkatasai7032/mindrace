import '../../../core/utils/stable_random.dart';

/// Sequence Memory (spec §7.4): four pads, a growing sequence, 3 → 12 steps.
///
/// The round is deterministic from `seed`, so tests can replay the exact same
/// sequence and a resumed daily game behaves the same on every device.
class SequenceRound {
  const SequenceRound({
    required this.sequence,
    required this.cursor,
    required this.level,
    required this.failed,
    required this.completed,
    required this.lives,
  });

  /// Pad indexes 0–3.
  final List<int> sequence;

  /// How many pads of the sequence the child has repeated correctly.
  final int cursor;

  /// 1-based level; also the number of steps in the sequence.
  final int level;

  final bool failed;

  /// True when the whole sequence was repeated: the UI shows it, then calls
  /// `nextLevel()`.
  final bool completed;

  /// One miss is forgiven at level 1–2, so a 6-year-old is not punished by a
  /// stray tap. From level 3 on, one miss ends the run.
  final int lives;

  static const int pads = 4;

  /// Levels run 1..12; the sequence starts at 3 steps and stops growing at 12
  /// (docs/PHASE4-GAMES.md: "4 pads, 3 → 12 steps"). Levels 11–12 are therefore
  /// the same 12 steps again — the cap is the game, not a bug.
  static const int maxLevel = 12;
  static const int firstSteps = 3;
  static const int maxSteps = 12;

  /// Sequence length for a 1-based level: 3, 4, 5 … 12, then 12.
  static int stepsFor(int level) {
    final int wanted = level + firstSteps - 1;
    return wanted > maxSteps ? maxSteps : wanted;
  }

  factory SequenceRound.start({required int seed}) {
    return SequenceRound(
      sequence: _build(seed, stepsFor(1)),
      cursor: 0,
      level: 1,
      failed: false,
      completed: false,
      lives: 1,
    );
  }

  /// Score shown on the result card: one step per completed level.
  int get score => level - 1;

  bool get isPlaying => !failed && !completed;

  /// Repeat one pad. Returns the next state; never throws.
  SequenceRound input(int pad) {
    if (!isPlaying) return this;
    if (pad < 0 || pad >= pads) return this;

    final bool correct = pad == sequence[cursor];
    if (!correct) {
      if (lives > 0) {
        // Forgive once, restart the same sequence from the top.
        return _with(cursor: 0, lives: lives - 1);
      }
      return _with(failed: true);
    }

    final int next = cursor + 1;
    if (next >= sequence.length) {
      return _with(cursor: next, completed: true);
    }
    return _with(cursor: next);
  }

  /// Move to the next level after a completed sequence (capped at 12 steps).
  SequenceRound nextLevel() {
    if (!completed) return this;
    final int level_ = level >= maxLevel ? maxLevel : level + 1;
    return SequenceRound(
      sequence: _build(_seedOf(sequence, level_), stepsFor(level_)),
      cursor: 0,
      level: level_,
      failed: false,
      completed: false,
      lives: 1,
    );
  }

  SequenceRound _with({int? cursor, bool? failed, bool? completed, int? lives}) {
    return SequenceRound(
      sequence: sequence,
      cursor: cursor ?? this.cursor,
      level: level,
      failed: failed ?? this.failed,
      completed: completed ?? this.completed,
      lives: lives ?? this.lives,
    );
  }

  static List<int> _build(int seed, int length) {
    final StableRandom random = StableRandom(seed + length * 7919);
    return List<int>.unmodifiable(
      List<int>.generate(length, (_) => random.nextInt(pads)),
    );
  }

  /// Levels continue from the same seed stream so a rerun is identical.
  static int _seedOf(List<int> sequence, int level) {
    int seed = 2166136261;
    for (final int step in sequence) {
      seed = (seed ^ step) * 16777619;
    }
    return (seed & 0x7fffffff) ^ (level * 104729);
  }
}
