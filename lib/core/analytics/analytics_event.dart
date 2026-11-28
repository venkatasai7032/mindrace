/// The **only** analytics events this app is allowed to send, and the only
/// parameters each one may carry.
///
/// Two reasons this is a closed list instead of free-form strings:
///
/// 1. **Child safety (Play Families + DPDP).** A children's app must not leak
///    names, nicknames, class, school, location or free text into an analytics
///    stream. An allow-list makes that a code review question with a single
///    answer.
/// 2. **Schema drift.** Product questions ("does the pit stop help retention?")
///    need stable names; a closed enum cannot be typo'd into a new event.
///
/// Every parameter is a number, a bool or one of a fixed set of short codes.
/// No `String` parameter may ever carry user content.
enum AnalyticsEvent {
  /// A quiz ladder was settled (won, banked or lost).
  quizLadderSettled(<String>{'score', 'correct', 'perfect', 'paid'}),

  /// A single quiz answer was graded.
  quizAnswer(<String>{'segment', 'correct'}),

  /// A game session finished.
  gameFinished(<String>{'gameId', 'score', 'paid'}),

  /// One revision card was rated.
  cardReviewed(<String>{'rating'}),

  /// A flashcard session reached its last card.
  revisionCompleted(<String>{'cards'}),

  /// A Pit Stop Pass was bought with coins.
  passPurchased(<String>{'held'}),

  /// A lap was completed (all three tasks).
  lapCompleted(<String>{'streak', 'xpToday'}),

  /// Consent was granted (no payload beyond the version string).
  consentAccepted(<String>{'version'}),

  /// The app opened (once per session).
  appOpened(<String>{'launchKind'});

  const AnalyticsEvent(this.allowedParams);

  final Set<String> allowedParams;

  /// Wire name: `snake_case`, stable forever.
  String get name {
    final String raw = toString().split('.').last;
    final StringBuffer buffer = StringBuffer();
    for (final int code in raw.codeUnits) {
      final String char = String.fromCharCode(code);
      if (char.toUpperCase() == char && char.toLowerCase() != char) {
        buffer.write('_');
        buffer.write(char.toLowerCase());
      } else {
        buffer.write(char);
      }
    }
    return buffer.toString();
  }

  /// Which events are still missing a call site (documented, not enforced).
  static AnalyticsEvent? byName(String name) {
    for (final AnalyticsEvent event in AnalyticsEvent.values) {
      if (event.name == name) return event;
    }
    return null;
  }
}

/// One validated event, ready for a sink.
class AnalyticsRecord {
  const AnalyticsRecord({required this.event, required this.params});

  final AnalyticsEvent event;
  final Map<String, Object> params;

  /// Throws [ArgumentError] when a parameter is not on the allow-list or is a
  /// string that could carry user content.
  factory AnalyticsRecord.of(
    AnalyticsEvent event, [
    Map<String, Object> params = const <String, Object>{},
  ]) {
    for (final MapEntry<String, Object> entry in params.entries) {
      if (!event.allowedParams.contains(entry.key)) {
        throw ArgumentError(
          'analytics: ${event.name} does not accept "${entry.key}"',
        );
      }
      final Object value = entry.value;
      if (value is String && !_shortCode.hasMatch(value)) {
        throw ArgumentError(
          'analytics: ${event.name}.${entry.key} must be a short code, '
          'never free text',
        );
      }
      if (value is! num && value is! bool && value is! String) {
        throw ArgumentError(
          'analytics: ${event.name}.${entry.key} must be num, bool or code',
        );
      }
    }
    return AnalyticsRecord(event: event, params: Map<String, Object>.unmodifiable(params));
  }

  static final RegExp _shortCode = RegExp(r'^[a-z0-9_]{1,32}$');

  Map<String, Object> toMap() => <String, Object>{
        'name': event.name,
        ...params,
      };

  @override
  String toString() => '${event.name} ${params.isEmpty ? '' : params}';
}
