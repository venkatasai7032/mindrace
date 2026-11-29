/// Non-secret, build-wide configuration.
///
/// Everything a founder might want to change without touching logic lives here:
/// the app name (rename = 1 line), the consent version (legal bump), pricing
/// constants and the day-boundary rule.
class AppConfig {
  const AppConfig._();

  /// 🔴 The whole product name is referenced from here. Renaming the app should
  /// never require a find-and-replace across 40 files.
  static const String appName = 'MindRace';

  static const String appVersion = '1.0.0';

  /// `--dart-define=BUILD_TARGET=prod` for release builds.
  static const String buildTarget = String.fromEnvironment(
    'BUILD_TARGET',
    defaultValue: 'dev',
  );

  // ---------------------------------------------------------------- legal
  /// Bump this whenever the consent notice text changes materially. The app
  /// compares it to `parents/{uid}.consentVersion` and re-asks for consent.
  static const String consentVersion = '2026-11-28';
  static const String privacyVersion = '2026-11-28';

  static const String supportEmail = 'support@mindrace.in';
  static const String grievanceEmail = 'grievance@mindrace.in';
  static const String grievanceOfficer = 'Grievance Officer, MindRace';

  // ---------------------------------------------------------------- rules
  /// A "Lap" belongs to the day that started at 04:00 IST. Studying at 00:30
  /// counts for yesterday, because that is how students actually live.
  static const int dayBoundaryHourIst = 4;

  static const int minParentAge = 18;
  static const int maxChildren = 3;
  static const int minNicknameLength = 2;
  static const int maxNicknameLength = 16;

  static const List<int> supportedClasses = <int>[6, 7, 8, 9, 10];

  // ---------------------------------------------------------------- parent PIN
  static const int pinLength = 4;
  static const int pinMaxAttempts = 3;
  static const int pinLockSeconds = 60;

  /// Not a security secret: the PIN is hashed and stored on-device only, and the
  /// real protection for purchases is Google Play re-authentication. This value
  /// just makes the local hash non-trivial to rainbow-table.
  static const String pinPepper = 'mindrace-pin-v1';

  // ---------------------------------------------------------------- lap rules
  /// How many habits make up a day's lap. The Firestore rules hard-code this
  /// same number (`laps` create check) — change both together.
  static const int dailyTaskCount = 3;

  /// Phase 2 finishes a lap with the 3 daily tasks only, because the quiz
  /// (Phase 3) and the games (Phase 4) do not exist yet. Flip this to `true` in
  /// Phase 3 and every existing lap, ring and streak rule starts requiring
  /// "3 tasks + quiz + game" with no other code change.
  ///
  /// ⚠️ Flip it together with a note in docs/PHASE2-LAP-ENGINE.md: laps finished
  /// before the flip were tasks-only, so beta streaks should be reset once.
  static const bool lapRequiresQuizAndGame = false;

  // ----------------------------------------------------------------- premium
  /// Is Premium on sale? **false until Play Console has the products and the
  /// banking/KYC side is done.** While false every limit below is inert: the app
  /// behaves exactly as it does today (3 children, full report) and the paywall
  /// screen says "coming soon" instead of showing a price.
  ///
  /// Prices are the *launch* prices from docs/00-product-spec.md §9. Change them
  /// here and in Play Console together — Google is the source of the amount the
  /// parent actually pays; these constants are for display and for the plan
  /// maths in tests.
  static const bool premiumEnabled = false;

  static const int premiumMonthlyInr = 79;
  static const int premiumYearlyInr = 649;

  /// One free trial per account, 7 days (spec §9). Google Play owns the trial
  /// configuration; this number only drives the copy.
  static const int premiumTrialDays = 7;

  /// Product ids, exact strings that must match Play Console → Monetise →
  /// Products → Subscriptions. Changing one without the other means
  /// `queryProductDetails` returns nothing and the paywall shows no button.
  static const String premiumMonthlyProductId = 'mindrace_premium_monthly';
  static const String premiumYearlyProductId = 'mindrace_premium_yearly';

  // Free vs premium limits (spec §9). `maxChildren` above is the hard cap the
  // Firestore rules also enforce; premium may never exceed it.
  static const int freeChildLimit = 1;
  static const int premiumChildLimit = 3;
  static const int freeNewCardsPerDay = 5;
  static const int premiumNewCardsPerDay = 20;

  // ---------------------------------------------------------------- V2 flavor
  /// Which product this binary is. Compile-time on purpose: a runtime flag would
  /// leave the 18+ goal surface compiled into the Play Families build.
  ///
  ///   flutter run --dart-define=APP_FLAVOR=goals
  ///
  /// See docs/V2-FLAVORS.md. Default `school` = today's behaviour, so an
  /// existing laptop command keeps building the same app.
  static const String appFlavor =
      String.fromEnvironment('APP_FLAVOR', defaultValue: 'school');

  static bool get isGoalsFlavor => appFlavor == 'goals';

  /// Goal packs (V2). On in the `goals` flavor, off in `school`.
  static bool get goalPacksEnabled => isGoalsFlavor;

  /// Timed mocks (V2.5). Same gating as goal packs.
  static bool get mockTestsEnabled => isGoalsFlavor;

  /// The 18+ self-serve path (V2.6). **false until the legal/Play answer**
  /// (docs/V2-DECISIONS.md D-V10). A parent-managed child can still pick a goal.
  static const bool selfServeLearnerEnabled = false;

  /// Show "weights are indicative" next to a syllabus map that has no verified
  /// `syllabusVerifiedOn` yet (docs/V2-JOURNEYS.md §6.3).
  static const bool showIndicativeSyllabus = true;

  // ------------------------------------------------------------------- V2 packs
  /// How many days of plan the app will generate before it needs more content.
  /// The MVP ships Month 1 only, and the roadmap says so (D-V2).
  static const int planHorizonDays = 30;

  /// A goal plan shorter than this is not offered (a 2-day "plan" is a lie).
  static const int minPlanDays = 14;

  /// Placement test shape (docs/V2-JOURNEYS.md §4.1).
  static const int placementQuestions = 15;

  /// A child who answers this few of the first `placementEarlyStopAt` correctly
  /// stops early, so placement never feels like punishment.
  static const int placementEarlyStopAt = 6;
  static const int placementBeginnerMax = 5;
  static const int placementIntermediateMax = 10;

  /// Explain-back pays the existing `practice` kind, once per question per day.
  static const int explainBackMaxXp = 2;

  // ------------------------------------------------------------- V2 reminders
  /// Local daily reminder. The SCHEDULING maths ships (pure, tested); the OS
  /// adapter is a no-op until `flutter_local_notifications` is wired on a machine
  /// with a Flutter SDK (docs/RELEASE-BUILD.md §4). Off by default: a notification
  /// needs consent, and the parent's phone is the one that buzzes.
  static const bool remindersEnabled = false;

  // ------------------------------------------------------------- teacher zone
  /// School/teacher surface. **false**: the class report is a design + a
  /// disabled screen, because teacher access needs parent consent per child and
  /// a rules change that must not ship before that consent UX exists
  /// (docs/PHASE11-TEACHER.md).
  static const bool teacherEnabled = false;

  // ------------------------------------------------------------------ content
  /// Serve questions whose `reviewStatus` is `draft`?
  ///
  /// **false in the app.** A draft has not been checked by a Telugu-speaking
  /// subject teacher, so it is validated by `tool/build_content.py` and then
  /// dropped by `QuizBank` before a child can see it. Flipping this to `true`
  /// is a content-review action, not a feature flag — the label on the question
  /// is a promise to the parent, not a build setting.
  ///
  /// Phase 11 can turn this into an entitlement (teacher review previews), but
  /// only with a review workflow behind it.
  static const bool showDraftQuestions = false;

  // ---------------------------------------------------------------- quiz ladder
  /// 15 questions in 3 segments of 5 (docs/00-product-spec.md §7.3).
  /// `firestore.rules` caps `laps.quiz.score` at 15 × 40 = 600.
  static const int quizLadderSize = 15;
  static const int quizSegments = 3;
  static const int quizSegmentSize = 5;

  /// Answer XP by segment (easy / medium / hard) and coins per correct answer.
  static const int quizCoinsPerCorrect = 2;

  /// Finish-the-ladder and perfect-ladder bonuses (earn table §7.1).
  static const int quizFinishXp = 10;
  static const int quizFinishCoins = 15;
  static const int quizPerfectXp = 50;
  static const int quizPerfectCoins = 20;

  /// Per-question timer by class band, seconds.
  static int quizSecondsPerQuestion(int classLevel) {
    if (classLevel <= 7) return 45;
    if (classLevel <= 9) return 35;
    return 30;
  }

  /// Anti-mint guards shared with `firestore.rules` (rules cannot read Dart, so
  /// the same constants are repeated there with a comment pointing here):
  /// largest single-transaction increase of the child counters when the last
  /// task completes a lap = task 10 + lap bonus 25 + streak bonus 35.
  static const int maxXpPerLapWrite = 70;

  /// Largest coin increase when the last task completes a lap in one
  /// transaction: task 5 + lap bonus 25 = 30. (`firestore.rules` allows 40, a
  /// deliberately looser bound that also covers the quiz settle of 35.)
  static const int maxCoinsPerLapWrite = 30;

  /// Largest coin award in one transaction: quiz settle pays 15 + 20 = 35.
  static const int maxCoinsPerAwardWrite = 40;

  /// Whole-day ceilings for one lap document. Realistic maximum:
  /// tasks 90 + quiz 410 + games 30 + practice 40 = 570 XP,
  /// and 40 + 65 + 20 = 125 coins. `firestore.rules` enforces the same numbers.
  static const int maxXpPerDayLap = 600;
  static const int maxCoinsPerDayLap = 130;

  // --------------------------------------------------------- practice (SRS)
  /// Earn table row "Practice quiz": 25% of a correct answer, coins 0,
  /// capped at 40 XP a day. A card review is therefore 2 XP.
  static const int practiceXpPerCard = 2;
  static const int practiceXpPerDay = 40;

  // -------------------------------------------------------------- content
  /// Where refreshed content can be fetched from (Firebase Hosting or any
  /// static host). Empty string = offline only, bundled content only — the
  /// default until Phase 8's hosting bucket exists.
  static const String contentBaseUrl = '';

  /// How long a content fetch may take before the bundled copy is used.
  static const Duration contentFetchTimeout = Duration(seconds: 3);

  // ------------------------------------------------------------- analytics
  /// Off until `firebase_analytics` is added and verified on a device. The
  /// event *contract* (`core/analytics/analytics_event.dart`) is already strict:
  /// allow-listed names, numeric/bool/short-code params only, never free text.
  static const bool analyticsEnabled = false;

  // ---------------------------------------------------------------- economy
  /// Kept here so Phase 2's points engine and Phase 6's level screen agree.
  static const int lapBonusXp = 25;
  static const int lapBonusCoins = 25;
  static const int taskXp = 10;
  static const int taskCoins = 5;
  static const int gameXp = 15;
  static const int gameCoins = 10;
  static const int streakBonusXpPerDay = 5;
  static const int streakBonusMaxDays = 7;

  /// Cumulative XP thresholds. Index + 1 == level number.
  static const List<int> levelThresholds = <int>[0, 1000, 3000, 8000, 20000];
  static const List<String> levelNames = <String>[
    'Rookie',
    'Driver',
    'Racer',
    'Champion',
    'Legend',
  ];

  /// Returns the level (1-5) for a lifetime XP total.
  static int levelForXp(int xp) {
    var level = 1;
    for (var i = 0; i < levelThresholds.length; i++) {
      if (xp >= levelThresholds[i]) level = i + 1;
    }
    return level;
  }

  /// Progress (0.0-1.0) towards the next level. Legend returns 1.0.
  static double levelProgress(int xp) {
    final level = levelForXp(xp);
    if (level >= levelThresholds.length) return 1;
    final floor = levelThresholds[level - 1];
    final ceiling = levelThresholds[level];
    if (ceiling <= floor) return 1;
    return ((xp - floor) / (ceiling - floor)).clamp(0.0, 1.0);
  }

  static int xpToNextLevel(int xp) {
    final level = levelForXp(xp);
    if (level >= levelThresholds.length) return 0;
    return levelThresholds[level] - xp;
  }

  static String levelName(int level) {
    if (level < 1) return levelNames.first;
    if (level > levelNames.length) return levelNames.last;
    return levelNames[level - 1];
  }
}
