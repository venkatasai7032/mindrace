/// The three mini-games (docs/00-product-spec.md §7.4).
///
/// Kept as a plain enum so the domain stays framework-free: the UI maps each
/// value to its Telugu/English title, and `firestore.rules` whitelists the same
/// three ids.
enum GameKind {
  memory('memory', 90, 6),
  sequence('sequence', 120, 3),
  quickMaths('quick_maths', 60, 10);

  const GameKind(this.id, this.sessionSeconds, this.startDifficulty);

  /// The id written to `laps.game.paidKinds` and to the ledger `refId`.
  final String id;

  /// Soft session length in seconds (the UI timer, not a server rule).
  final int sessionSeconds;

  /// Memory: pairs on the board. Sequence: starting steps. Maths: questions.
  final int startDifficulty;

  static GameKind fromId(String id) {
    for (final GameKind kind in GameKind.values) {
      if (kind.id == id) return kind;
    }
    throw ArgumentError.value(id, 'id', 'unknown game kind');
  }

  static const List<String> allIds = <String>['memory', 'sequence', 'quick_maths'];
}
