import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle;

import '../../../core/config/app_config.dart';
import '../../../core/content/content_loader.dart';
import '../../../core/content/content_source.dart';
import '../../../core/utils/stable_random.dart';
import '../domain/quiz_question.dart';

/// The question bank + the ladder builder.
///
/// The ladder is **deterministic per child per day**: same child, same lap day
/// → same 15 questions in the same order. That means:
/// * a resume after an app kill shows the same ladder (no free reroll)
/// * the ids written to the ledger are reproducible
/// * a bug report ("Q7 was wrong") can be replayed exactly
class QuizBank {
  const QuizBank(this.questions);

  final List<Question> questions;

  static const String assetPath = 'assets/content/questions.json';

  static Future<QuizBank> load({AssetBundle? bundle, ContentSource? remote}) {
    return ContentLoader(
      fileName: 'questions.json',
      remote: remote,
      bundle: bundle,
    ).loadValidated<QuizBank>(
      (String raw) => fromJsonString(raw, includeDrafts: AppConfig.showDraftQuestions),
    );
  }

  /// [includeDrafts] is false in the app: a question that no subject teacher has
  /// checked yet must never reach a child. It stays true in the content tooling
  /// and in tests, which need to see everything the file contains.
  static QuizBank fromJsonString(String source, {bool includeDrafts = true}) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('questions.json: root must be a JSON object');
    }
    final Object? raw = decoded['questions'];
    if (raw is! List<dynamic>) {
      throw const FormatException('questions.json: "questions" must be a list');
    }

    final List<Question> parsed = <Question>[];
    final Set<String> ids = <String>{};
    for (final Object? item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final Question question = Question.fromJson(item);
      if (!ids.add(question.id)) {
        throw FormatException('questions.json: duplicate id ${question.id}');
      }
      parsed.add(question);
    }

    if (!includeDrafts) {
      parsed.removeWhere((Question q) => q.isDraft);
    }

    if (parsed.length < AppConfig.quizLadderSize) {
      throw FormatException(
        'questions.json: need at least ${AppConfig.quizLadderSize} questions, '
        'found ${parsed.length}',
      );
    }
    return QuizBank(List<Question>.unmodifiable(parsed));
  }

  /// 15 questions: 5 easy → 5 medium → 5 hard, drawn from the child's class
  /// and one class below (spaced revision).
  ///
  /// If the bank is thin for a tier (early content days), the segment is filled
  /// from the closest available difficulty instead of failing — a child must
  /// never see "no questions today".
  List<Question> ladder({
    required String childId,
    required String dateKey,
    required int classLevel,
  }) {
    final List<Question> all = List<Question>.of(questions)
      ..sort((Question a, Question b) => a.id.compareTo(b.id));

    List<Question> pool = all
        .where((Question q) => q.classLevel <= classLevel + 1)
        .toList(growable: false);
    if (pool.length < AppConfig.quizLadderSize) {
      pool = all;
    }

    final StableRandom random = StableRandom(stableHash('$childId|$dateKey|quiz'));
    final List<Question> picked = <Question>[];
    final Set<String> used = <String>{};

    for (int segment = 1; segment <= AppConfig.quizSegments; segment++) {
      final List<Question> tier = pool
          .where((Question q) => q.difficulty == segment && !used.contains(q.id))
          .toList();
      random.shuffle(tier);

      int taken = 0;
      for (final Question question in tier) {
        if (taken >= AppConfig.quizSegmentSize) break;
        picked.add(question);
        used.add(question.id);
        taken++;
      }
      if (taken >= AppConfig.quizSegmentSize) continue;

      // Fill the rest of the segment with the closest difficulties available.
      final Map<int, List<Question>> byDistance = <int, List<Question>>{};
      for (final Question question in pool) {
        if (used.contains(question.id)) continue;
        final int distance = (question.difficulty - segment).abs();
        byDistance.putIfAbsent(distance, () => <Question>[]).add(question);
      }
      final List<int> distances = byDistance.keys.toList()..sort();
      for (final int distance in distances) {
        final List<Question> group = byDistance[distance] ?? <Question>[];
        random.shuffle(group);
        for (final Question question in group) {
          if (taken >= AppConfig.quizSegmentSize) break;
          picked.add(question);
          used.add(question.id);
          taken++;
        }
        if (taken >= AppConfig.quizSegmentSize) break;
      }
    }

    return List<Question>.unmodifiable(picked);
  }
}
