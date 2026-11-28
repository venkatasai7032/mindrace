/// One quiz question, in both languages, with its explanation and hint.
///
/// Content lives in `assets/content/questions.json` (Phase 8 publishes the same
/// shape to the CDN with 100+ per class band).
///
/// ⚠️ Honest limitation of the no-Cloud-Functions phase: the correct answer
/// ships inside the app bundle, so a determined teenager could extract it. The
/// rewards are still bounded by `firestore.rules` and the ledger, and Phase 7
/// moves grading behind a callable (`correctIndex` never reaching the device).
class Question {
  const Question({
    required this.id,
    required this.subject,
    required this.classLevel,
    required this.difficulty,
    required this.topic,
    required this.textEn,
    required this.textTe,
    required this.optionsEn,
    required this.optionsTe,
    required this.correctIndex,
    required this.explanationEn,
    required this.explanationTe,
    required this.hintEn,
    required this.hintTe,
    this.isDraft = false,
  });

  final String id;

  /// `maths` | `science` | `social` | `english`
  final String subject;

  final int classLevel;

  /// 1 = easy, 2 = medium, 3 = hard.
  final int difficulty;

  final String topic;

  final String textEn;
  final String textTe;
  final List<String> optionsEn;
  final List<String> optionsTe;
  final int correctIndex;
  final String explanationEn;
  final String explanationTe;
  final String hintEn;
  final String hintTe;

  /// `reviewStatus` in the content file. A draft has **not** been checked by a
  /// subject teacher, so it is parsed, validated and then kept out of the bank
  /// the app serves (see `AppConfig.showDraftQuestions`). Missing field = a
  /// reviewed question, so the original 45 files need no edit.
  final bool isDraft;

  String text(String languageCode) => languageCode == 'te' ? textTe : textEn;

  List<String> options(String languageCode) =>
      languageCode == 'te' ? optionsTe : optionsEn;

  String explanation(String languageCode) =>
      languageCode == 'te' ? explanationTe : explanationEn;

  String hint(String languageCode) => languageCode == 'te' ? hintTe : hintEn;

  factory Question.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> q = _asMap(json['q']);
    final Map<String, dynamic> options = _asMap(json['options']);
    final Map<String, dynamic> explain = _asMap(json['explain']);
    final Map<String, dynamic> hint = _asMap(json['hint']);

    final String id = _asString(json['id']);
    final List<String> optionsEn = _asStringList(options['en']);
    final List<String> optionsTe = _asStringList(options['te']);
    final int correct = _asInt(json['correct']);

    if (id.isEmpty) {
      throw const FormatException('questions.json: a question is missing "id"');
    }
    if (optionsEn.length != 4 || optionsTe.length != 4) {
      throw FormatException('questions.json: $id needs exactly 4 options per language');
    }
    if (correct < 0 || correct > 3) {
      throw FormatException('questions.json: $id has correct index $correct');
    }

    return Question(
      id: id,
      subject: _asString(json['subject']),
      classLevel: _asInt(json['classLevel'], 6),
      difficulty: _asInt(json['difficulty'], 1),
      topic: _asString(json['topic']),
      textEn: _asString(q['en']),
      textTe: _asString(q['te']),
      optionsEn: optionsEn,
      optionsTe: optionsTe,
      correctIndex: correct,
      explanationEn: _asString(explain['en']),
      explanationTe: _asString(explain['te']),
      hintEn: _asString(hint['en']),
      hintTe: _asString(hint['te']),
      isDraft: _asString(json['reviewStatus']) == 'draft',
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static List<String> _asStringList(dynamic value) {
    if (value is List<dynamic>) return value.whereType<String>().toList(growable: false);
    return const <String>[];
  }

  static int _asInt(dynamic value, [int fallback = 0]) =>
      value is num ? value.toInt() : fallback;

  static String _asString(dynamic value) => value is String ? value : '';
}
