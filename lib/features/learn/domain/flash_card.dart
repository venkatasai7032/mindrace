/// One study card, in both languages.
///
/// Content lives in `assets/content/flashcards.json` (Phase 8 publishes the same
/// shape to the CDN with full decks per subject).
class FlashCard {
  const FlashCard({
    required this.id,
    required this.subject,
    required this.classLevel,
    required this.frontEn,
    required this.frontTe,
    required this.backEn,
    required this.backTe,
  });

  final String id;

  /// `maths` | `science` | `social` | `english`
  final String subject;
  final int classLevel;

  final String frontEn;
  final String frontTe;
  final String backEn;
  final String backTe;

  String front(String languageCode) => languageCode == 'te' ? frontTe : frontEn;

  String back(String languageCode) => languageCode == 'te' ? backTe : backEn;

  factory FlashCard.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> front = _asMap(json['front']);
    final Map<String, dynamic> back = _asMap(json['back']);

    final String id = _asString(json['id']);
    final String frontEn = _asString(front['en']);
    final String frontTe = _asString(front['te']);
    final String backEn = _asString(back['en']);
    final String backTe = _asString(back['te']);

    if (id.isEmpty) {
      throw const FormatException('flashcards.json: a card is missing "id"');
    }
    if (frontEn.isEmpty || frontTe.isEmpty || backEn.isEmpty || backTe.isEmpty) {
      throw FormatException('flashcards.json: $id needs front and back in both languages');
    }

    return FlashCard(
      id: id,
      subject: _asString(json['subject']),
      classLevel:
          json['classLevel'] is num ? (json['classLevel'] as num).toInt() : 6,
      frontEn: frontEn,
      frontTe: frontTe,
      backEn: backEn,
      backTe: backTe,
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static String _asString(dynamic value) => value is String ? value : '';
}
