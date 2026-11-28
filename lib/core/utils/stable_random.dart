/// Deterministic pseudo-randomness that does **not** change between Dart
/// versions or platforms.
///
/// `String.hashCode` and `dart:math`'s `Random(seed)` are both explicitly
/// allowed to change between SDK releases. That would silently reshuffle every
/// child's daily tasks and their quiz ladder after an upgrade — and a lap in
/// progress would no longer match the ids written to Firestore. So we roll a
/// 20-line generator and never touch it again once it has shipped.
library;

/// Stable 32-bit FNV-1a.
int stableHash(String value) {
  int hash = 0x811C9DC5;
  for (final int unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

/// 32-bit xorshift PRNG (Marsaglia), seeded by [stableHash].
class StableRandom {
  StableRandom(int seed) : _state = seed == 0 ? 0x9E3779B9 : seed & 0xFFFFFFFF;

  int _state;

  int nextInt(int max) {
    _state ^= (_state << 13) & 0xFFFFFFFF;
    _state ^= _state >> 17;
    _state ^= (_state << 5) & 0xFFFFFFFF;
    _state &= 0xFFFFFFFF;
    return _state % max;
  }

  /// In-place Fisher–Yates. Same algorithm as Phase 2 shipped, so existing
  /// golden tests keep their values.
  void shuffle<T>(List<T> list) {
    for (int i = list.length - 1; i > 0; i--) {
      final int j = nextInt(i + 1);
      final T swap = list[i];
      list[i] = list[j];
      list[j] = swap;
    }
  }
}
