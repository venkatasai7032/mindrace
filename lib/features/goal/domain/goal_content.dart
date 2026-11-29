/// Goal-pack content models: questions, micro-lessons, explain-back rubrics and
/// placement papers. Pure Dart (docs/V2-JOURNEYS.md §1.4/§1.6).
///
/// **Why these are separate from `Question`** (`lib/features/quiz/domain`):
/// a goal question is not class-shaped and carries a `skill` + optional
/// `sourceNote`. Rather than fork the school model (and its parser, validator and
/// bug surface), the goal bank has its own small model and is converted at the
/// edge — `GoalQuestion.toQuizQuestion()` — so the quiz *engine* is shared and the
/// *shape* stays honest.
library;

import '../../quiz/domain/quiz_question.dart';

/// One question in a goal pack's bank.
class GoalQuestion {
  const GoalQuestion({
    required this.id,
    required this.subject,
    required this.topic,
    required this.difficulty,
    required this.textEn,
    required this.textTe,
    required this.optionsEn,
    required this.optionsTe,
    required this.correctIndex,
    required this.explanationEn,
    required this.explanationTe,
    required this.hintEn,
    required this.hintTe,
    this.skill = '',
    this.isDraft = false,
    this.sourceNote,
  });

  final String id;
  final String subject;
  final String topic;

  /// 1 = beginner, 2 = intermediate, 3 = advanced. The **same** three levels the
  /// placement test assigns, so no second scale exists (docs §4.1).
  final int difficulty;

  final String textEn;
  final String textTe;
  final List<String> optionsEn;
  final List<String> optionsTe;
  final int correctIndex;
  final String explanationEn;
  final String explanationTe;
  final String hintEn;
  final String hintTe;

  /// Sub-skill inside the topic (e.g. `series_missing_number`).
  final String skill;

  /// A draft has not been checked by a subject reviewer and is never served
  /// (`AppConfig.showDraftQuestions`), exactly like the school bank.
  final bool isDraft;

  /// Where a paraphrased fact came from. Required by the validator on anything
  /// that closely follows a published paper (rule V14, docs §7.3).
  final String? sourceNote;

  String text(String languageCode) => languageCode == 'te' ? textTe : textEn;

  List<String> options(String languageCode) =>
      languageCode == 'te' ? optionsTe : optionsEn;

  String explanation(String languageCode) =>
      languageCode == 'te' ? explanationTe : explanationEn;

  String hint(String languageCode) => languageCode == 'te' ? hintTe : hintEn;

  bool get isServable => !isDraft;

  /// Bridge to the shared quiz engine.
  ///
  /// `classLevel` is fixed at 10 because the engine filters `classLevel <=
  /// childClass + 1` — a goal question has no class, and inventing one per
  /// question would leak into the school bank. Topic + difficulty are what the
  /// goal path actually selects on.
  Question toQuizQuestion() => Question(
        id: id,
        subject: subject,
        classLevel: 10,
        difficulty: difficulty,
        topic: topic,
        textEn: textEn,
        textTe: textTe,
        optionsEn: optionsEn,
        optionsTe: optionsTe,
        correctIndex: correctIndex,
        explanationEn: explanationEn,
        explanationTe: explanationTe,
        hintEn: hintEn,
        hintTe: hintTe,
        isDraft: isDraft,
      );

  /// 1..3, the same scale as [PlacementLevel.difficulty].
  static int _clampTier(int value) => value < 1 ? 1 : (value > 3 ? 3 : value);

  factory GoalQuestion.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> q = _map(map['q']);
    final Map<String, dynamic> options = _map(map['options']);
    final Map<String, dynamic> explain = _map(map['explain']);
    final Map<String, dynamic> hint = _map(map['hint']);
    // Missing reviewStatus means DRAFT, never reviewed. Defaulting the other way
    // would publish unreviewed content the moment a pack author forgot the field
    // (docs/V2-JOURNEYS.md §6.3: no human reviewer has checked anything yet).
    final String review =
        map['reviewStatus'] is String ? map['reviewStatus'] as String : 'draft';
    return GoalQuestion(
      id: _str(map['id']),
      subject: _str(map['subject']),
      topic: _str(map['topic']),
      // Clamped to the only three difficulty tiers the band filter understands.
      difficulty: _clampTier(_int(map['difficulty'], 1)),
      textEn: _str(q['en']),
      textTe: _str(q['te']),
      optionsEn: _strings(options['en']),
      optionsTe: _strings(options['te']),
      correctIndex: _int(map['correct'], 0),
      explanationEn: _str(explain['en']),
      explanationTe: _str(explain['te']),
      hintEn: _str(hint['en']),
      hintTe: _str(hint['te']),
      skill: _str(map['skill']),
      isDraft: review == 'draft',
      sourceNote: map['sourceNote'] is String ? map['sourceNote'] as String : null,
    );
  }
}

/// A micro-lesson: 3 minutes of reading that sets up the day's questions.
class GoalLesson {
  const GoalLesson({
    required this.id,
    required this.topic,
    required this.titleEn,
    required this.titleTe,
    required this.bodyEn,
    required this.bodyTe,
    required this.stepsEn,
    required this.stepsTe,
    this.isDraft = false,
  });

  final String id;
  final String topic;
  final String titleEn;
  final String titleTe;
  final String bodyEn;
  final String bodyTe;
  final List<String> stepsEn;
  final List<String> stepsTe;
  final bool isDraft;

  String title(String languageCode) => languageCode == 'te' ? titleTe : titleEn;
  String body(String languageCode) => languageCode == 'te' ? bodyTe : bodyEn;
  List<String> steps(String languageCode) => languageCode == 'te' ? stepsTe : stepsEn;

  factory GoalLesson.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> title = _map(map['title']);
    final Map<String, dynamic> body = _map(map['body']);
    final List<dynamic> steps = map['steps'] is List ? map['steps'] as List<dynamic> : <dynamic>[];
    // Missing reviewStatus means DRAFT, never reviewed. Defaulting the other way
    // would publish unreviewed content the moment a pack author forgot the field
    // (docs/V2-JOURNEYS.md §6.3: no human reviewer has checked anything yet).
    final String review =
        map['reviewStatus'] is String ? map['reviewStatus'] as String : 'draft';
    return GoalLesson(
      id: _str(map['id']),
      topic: _str(map['topic']),
      titleEn: _str(title['en']),
      titleTe: _str(title['te']),
      bodyEn: _str(body['en']),
      bodyTe: _str(body['te']),
      stepsEn: <String>[
        for (final dynamic step in steps)
          if (step is Map<dynamic, dynamic>) _str(Map<String, dynamic>.from(step)['en']),
      ],
      stepsTe: <String>[
        for (final dynamic step in steps)
          if (step is Map<dynamic, dynamic>) _str(Map<String, dynamic>.from(step)['te']),
      ],
      isDraft: review == 'draft',
    );
  }
}

/// One rung of the explain-back ladder. **Never graded by a machine**: the child
/// picks the rung after checking their own explanation against the checklist
/// (docs §1.6, rule 5 in the founder's brief).
class RubricLevel {
  const RubricLevel({
    required this.n,
    required this.labelEn,
    required this.labelTe,
    required this.copyEn,
    required this.copyTe,
    required this.xp,
  });

  /// 1, 2 or 3.
  final int n;
  final String labelEn;
  final String labelTe;
  final String copyEn;
  final String copyTe;

  /// 0, 1 or 2. Capped at `AppConfig.explainBackMaxXp` by the model, so a pack
  /// author cannot exceed the `practice` ledger kind's amount and break rules.
  final int xp;

  String label(String languageCode) => languageCode == 'te' ? labelTe : labelEn;
  String copy(String languageCode) => languageCode == 'te' ? copyTe : copyEn;
}

/// The self-check for one sub-skill.
class ExplainBackRubric {
  const ExplainBackRubric({
    required this.id,
    required this.titleEn,
    required this.titleTe,
    required this.levels,
    required this.checklistEn,
    required this.checklistTe,
  });

  final String id;
  final String titleEn;
  final String titleTe;

  /// Exactly three levels (validator V10, and the UI lays out three).
  final List<RubricLevel> levels;

  final List<String> checklistEn;
  final List<String> checklistTe;

  String title(String languageCode) => languageCode == 'te' ? titleTe : titleEn;
  List<String> checklist(String languageCode) =>
      languageCode == 'te' ? checklistTe : checklistEn;

  /// The XP this session actually pays: the level's own XP, clamped to the
  /// practice cap. Pure, so the earn-table claim is testable.
  int xpForLevel(int n) {
    for (final RubricLevel level in levels) {
      if (level.n == n) return level.xp > 2 ? 2 : level.xp;
    }
    return 0;
  }

  factory ExplainBackRubric.fromMap(String id, Map<String, dynamic> map) {
    final Map<String, dynamic> title = _map(map['title']);
    final List<dynamic> levels =
        map['levels'] is List ? map['levels'] as List<dynamic> : <dynamic>[];
    final List<dynamic> checklist =
        map['checklist'] is List ? map['checklist'] as List<dynamic> : <dynamic>[];
    return ExplainBackRubric(
      id: id,
      titleEn: _str(title['en']),
      titleTe: _str(title['te']),
      levels: <RubricLevel>[
        for (final dynamic entry in levels)
          if (entry is Map<dynamic, dynamic>) _level(Map<String, dynamic>.from(entry)),
      ],
      checklistEn: <String>[
        for (final dynamic item in checklist)
          if (item is Map<dynamic, dynamic>) _str(Map<String, dynamic>.from(item)['en']),
      ],
      checklistTe: <String>[
        for (final dynamic item in checklist)
          if (item is Map<dynamic, dynamic>) _str(Map<String, dynamic>.from(item)['te']),
      ],
    );
  }

  static RubricLevel _level(Map<String, dynamic> map) {
    final Map<String, dynamic> label = _map(map['label']);
    final Map<String, dynamic> copy = _map(map['copy']);
    final int xp = _int(map['xp'], 0);
    return RubricLevel(
      n: _int(map['n'], 1),
      labelEn: _str(label['en']),
      labelTe: _str(label['te']),
      copyEn: _str(copy['en']),
      copyTe: _str(copy['te']),
      xp: xp < 0 ? 0 : (xp > 2 ? 2 : xp),
    );
  }
}

/// The placement paper: fixed order, mixed difficulty (validator V8).
///
/// Entries are usually `{"ref": "<bank id>"}` (validator V16), so the paper has no
/// second copy of a question to drift from the bank.
class PlacementPaper {
  const PlacementPaper({required this.questions});

  final List<GoalQuestion> questions;

  /// Build from the file with the bank available for `ref` resolution. An
  /// unresolvable ref is DROPPED rather than parsed as an empty question: a blank
  /// placement item is worse than a shorter paper.
  factory PlacementPaper.fromMapWithBank(
    Map<String, dynamic> map,
    Map<String, GoalQuestion> bank,
  ) {
    final List<dynamic> raw =
        map['questions'] is List ? map['questions'] as List<dynamic> : <dynamic>[];
    final List<GoalQuestion> resolved = <GoalQuestion>[];
    for (final dynamic item in raw) {
      if (item is! Map) continue;
      final Map<String, dynamic> entry = item.cast<String, dynamic>();
      final Object? ref = entry['ref'];
      if (ref is String) {
        final GoalQuestion? question = bank[ref];
        if (question != null) resolved.add(question);
        continue;
      }
      resolved.add(GoalQuestion.fromMap(entry));
    }
    return PlacementPaper(questions: List<GoalQuestion>.unmodifiable(resolved));
  }

  bool get isEmpty => questions.isEmpty;
  int get length => questions.length;

  factory PlacementPaper.fromMap(Map<String, dynamic> map) {
    final List<dynamic> raw =
        map['questions'] is List ? map['questions'] as List<dynamic> : <dynamic>[];
    return PlacementPaper(
      questions: <GoalQuestion>[
        for (final dynamic entry in raw)
          if (entry is Map<dynamic, dynamic>) GoalQuestion.fromMap(Map<String, dynamic>.from(entry)),
      ],
    );
  }
}

/// One mock paper. Timed on the **device**, so its score is never used for any
/// competitive number (no leaderboard exists — docs §7.2).
class MockPaper {
  const MockPaper({
    required this.id,
    required this.titleEn,
    required this.titleTe,
    required this.secondsPerQuestion,
    required this.questions,
  });

  final String id;
  final String titleEn;
  final String titleTe;

  /// The countdown is per question per section, not a wall clock: a phone that
  /// dies mid-paper does not silently eat the time.
  final int secondsPerQuestion;

  final List<GoalQuestion> questions;

  int get questionCount => questions.length;

  /// Total seconds if the paper runs straight through.
  int get totalSeconds => secondsPerQuestion * questionCount;

  String title(String languageCode) => languageCode == 'te' ? titleTe : titleEn;

  factory MockPaper.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> title = _map(map['title']);
    final List<dynamic> raw =
        map['questions'] is List ? map['questions'] as List<dynamic> : <dynamic>[];
    return MockPaper(
      id: _str(map['id']),
      titleEn: _str(title['en']),
      titleTe: _str(title['te']),
      secondsPerQuestion: _int(map['secondsPerQuestion'], 60),
      questions: <GoalQuestion>[
        for (final dynamic entry in raw)
          if (entry is Map<dynamic, dynamic>) GoalQuestion.fromMap(Map<String, dynamic>.from(entry)),
      ],
    );
  }
}

// -------------------------------------------------------------------- helpers
Map<String, dynamic> _map(dynamic value) {
  if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

String _str(dynamic value) => value is String ? value : '';

int _int(dynamic value, int fallback) => value is num ? value.toInt() : fallback;

List<String> _strings(dynamic value) {
  if (value is List<dynamic>) {
    return <String>[for (final dynamic item in value) if (item is String) item];
  }
  return const <String>[];
}
