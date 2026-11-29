/// Placement test logic. Pure Dart, deterministic, testable without a device
/// (docs/V2-JOURNEYS.md §4.1).
///
/// Two properties matter more than accuracy:
/// 1. **A struggling student stops early.** Fifteen questions that end in a low
///    score is a punishment; the exit at six is a courtesy.
/// 2. **Same answers → same level, always.** No randomness, no clock, no
///    device-dependent behaviour — so a bug report can be replayed.
library;

import '../../../core/config/app_config.dart';
import 'goal_content.dart';

/// The three levels, matching `goal question difficulty 1–3` exactly, so no
/// second scale exists anywhere in the app.
enum PlacementLevel { beginner, intermediate, advanced }

extension PlacementLevelX on PlacementLevel {
  /// 1 / 2 / 3 — the question difficulty this level selects.
  int get difficulty => index + 1;

  String get key => name;

  static PlacementLevel fromKey(String raw) {
    for (final PlacementLevel level in PlacementLevel.values) {
      if (level.name == raw) return level;
    }
    return PlacementLevel.beginner;
  }
}

/// Why the test ended.
enum PlacementStop {
  /// The student answered the first half; the level is real.
  completed,

  /// Few enough correct in the first six that the rest would only discourage.
  earlyExit,

  /// The student left. **Not a failure** — Beginner with a "we will adjust"
  /// line, and a retake is allowed once a day.
  abandoned,
}

/// The outcome, with the numbers that produced it (so the UI never has to
/// recompute, and a test can assert the arithmetic).
class PlacementResult {
  const PlacementResult({
    required this.level,
    required this.stop,
    required this.asked,
    required this.correct,
    required this.earlyStopThreshold,
  });

  final PlacementLevel level;
  final PlacementStop stop;

  /// Questions actually shown.
  final int asked;

  /// Questions answered correctly.
  final int correct;

  /// Correct answers needed in the first `placementEarlyStopAt` questions to
  /// continue — stored so the copy can say "you needed N".
  final int earlyStopThreshold;

  /// True when the level came from an early exit, so the copy can be gentle.
  bool get isProvisional => stop != PlacementStop.completed;

  /// Score percentage, 0 when nothing was asked (never NaN).
  int get percent => asked == 0 ? 0 : ((correct / asked) * 100).round();
}

/// Runs the placement.
///
/// [answers] are the child's picks (`true` = correct) in question order. The
/// caller decides correctness; this class only decides what the score **means**,
/// which is the part that must be identical on every device.
class PlacementScorer {
  const PlacementScorer._();

  static const int earlyStopAt = AppConfig.placementEarlyStopAt;
  static const int beginnerMax = AppConfig.placementBeginnerMax;
  static const int intermediateMax = AppConfig.placementIntermediateMax;

  /// Level from a raw score. Boundaries are inclusive on the lower band:
  /// 5 correct = beginner, 6 = intermediate, 11 = advanced.
  static PlacementLevel levelFor(int correct) {
    if (correct <= beginnerMax) return PlacementLevel.beginner;
    if (correct <= intermediateMax) return PlacementLevel.intermediate;
    return PlacementLevel.advanced;
  }

  /// True when the first [earlyStopAt] answers are few enough correct that the
  /// remaining questions should not be asked.
  static bool shouldStopEarly(List<bool> answers) {
    if (answers.length < earlyStopAt) return false;
    int correct = 0;
    for (int i = 0; i < earlyStopAt; i++) {
      if (answers[i]) correct++;
    }
    // Two or fewer of six: the rest would only make the child feel worse, and
    // the level is already decided (2 <= beginnerMax).
    return correct <= 2;
  }

  /// Score a finished (or abandoned) attempt.
  static PlacementResult score(
    List<bool> answers, {
    bool abandoned = false,
  }) {
    int correct = 0;
    for (final bool answer in answers) {
      if (answer) correct++;
    }
    final bool early = !abandoned && shouldStopEarly(answers);
    return PlacementResult(
      level: abandoned ? PlacementLevel.beginner : levelFor(correct),
      stop: abandoned
          ? PlacementStop.abandoned
          : (early ? PlacementStop.earlyExit : PlacementStop.completed),
      asked: answers.length,
      correct: correct,
      earlyStopThreshold: 3,
    );
  }

  /// How many questions to show for a given answer list: 6, then 15, then stop.
  ///
  /// The UI asks this after every answer, which is what makes the exit feel
  /// automatic instead of like a rejection.
  static int nextQuestionCount(List<bool> answers) {
    if (answers.length >= AppConfig.placementQuestions) {
      return AppConfig.placementQuestions;
    }
    if (answers.length >= earlyStopAt && shouldStopEarly(answers)) {
      return answers.length;
    }
    return AppConfig.placementQuestions;
  }

  /// The questions to actually show, honouring the early exit. Pure: same paper
  /// + same answers → same list.
  static List<GoalQuestion> visibleQuestions(
    PlacementPaper paper,
    List<bool> answers,
  ) {
    if (paper.isEmpty) return const <GoalQuestion>[];
    final int limit = answers.length >= earlyStopAt && shouldStopEarly(answers)
        ? answers.length
        : (answers.length >= AppConfig.placementQuestions
            ? AppConfig.placementQuestions
            : AppConfig.placementQuestions);
    final int capped = limit > paper.length ? paper.length : limit;
    return paper.questions.take(capped).toList(growable: false);
  }
}
