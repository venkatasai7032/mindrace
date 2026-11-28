import '../../../core/config/app_config.dart';

/// The numbers of the ladder, in one place, mirroring
/// `docs/00-product-spec.md` §7.3 and the earn table §7.1.
class LadderRules {
  const LadderRules._();

  /// 1 → Q1–Q5, 2 → Q6–Q10, 3 → Q11–Q15.
  static int segmentForIndex(int index) {
    if (index < AppConfig.quizSegmentSize) return 1;
    if (index < AppConfig.quizSegmentSize * 2) return 2;
    return 3;
  }

  /// 10 / 20 / 40 points — the same numbers as the XP awarded for that answer,
  /// so the score on screen is the XP the child actually banked.
  static int xpForSegment(int segment) {
    switch (segment) {
      case 1:
        return 10;
      case 2:
        return 20;
      default:
        return 40;
    }
  }

  /// The guaranteed value at a pit stop (spec: bank 50 at Q5, 150 at Q10).
  /// Shown when the child walks away, so "banking" has a number attached.
  static int bankAfter(int questionsAnswered) {
    if (questionsAnswered >= 10) return 150;
    if (questionsAnswered >= 5) return 50;
    return 0;
  }

  /// Pit stops sit after Q5 and Q10: the two moments the child may walk away
  /// with 50 / 150 points instead of risking them.
  static const int pitStopAfterFirst = AppConfig.quizSegmentSize;
  static const int pitStopAfterSecond = AppConfig.quizSegmentSize * 2;

  static int timerSeconds(int classLevel) =>
      AppConfig.quizSecondsPerQuestion(classLevel);

  /// Free tier gets two lifelines per ladder (spec §7.3). Hints stay premium /
  /// coin-purchased, so a hint is never the reason a free child cannot finish.
  static const int freeFiftyFifty = 1;
  static const int freeSkip = 1;
  static const int freeHint = 0;

  static bool isPerfect(int correctCount, int total) =>
      total > 0 && correctCount == total;

  /// Maximum XP a single ladder can pay, used by the rules/docs cross-check:
  /// 15 answers (5×10 + 5×20 + 5×40 = 350) + finish 10 + perfect 50.
  static const int maxXpPerLadder = 410;
  static const int maxCoinsPerLadder = 30 + 15 + 20;
}
