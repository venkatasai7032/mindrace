import 'package:shared_preferences/shared_preferences.dart';

/// Small, synchronous read / async write wrapper around SharedPreferences.
///
/// Loaded once during bootstrap and injected through Riverpod, so no widget ever
/// waits on disk to decide which language to render.
class PrefsService {
  PrefsService(this._prefs);

  final SharedPreferences _prefs;

  static Future<PrefsService> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsService(prefs);
  }

  static const String _kLanguage = 'app.language';
  static const String _kSeenWelcome = 'app.seen_welcome';
  static const String _kOnboardingDone = 'app.onboarding_done';
  static const String _kLastChildId = 'app.last_child_id';
  static const String _kPremium = 'app.premium_status';

  // ---------------------------------------------------------------- V2 goals
  // Device-local on purpose: a beta learner's chosen goal is not shared with a
  // parent account yet (no `learners/{uid}` document until V2.6), and a goal is
  // cheap to re-pick. Syncing it before the rules exist would need a Firestore
  // change, which docs/V2-JOURNEYS.md §8 forbids for this build.
  static const String _kGoalId = 'goal.id';
  static const String _kGoalStartKey = 'goal.start_key';
  static const String _kGoalTargetKey = 'goal.target_key';
  static const String _kGoalPlacementLevel = 'goal.placement_level';
  static const String _kGoalPlacementKey = 'goal.placement_key';

  /// Per-topic answer counters, JSON. Device-local for the beta: see the long
  /// comment in features/mastery/presentation/mastery_providers.dart for why this
  /// is not in Firestore yet, and what must change before a real parent sees it.
  static const String _kTopicAttempts = 'goal.topic_attempts';

  /// The 18+ self-serve declaration (V2.6, flag OFF). Stores the wording version
  /// that was shown, so the record says what was agreed to.
  static const String _kAdultDeclaration = 'learner.adult_declaration';

  // ------------------------------------------------------------ V2 reminders
  // Device-local and default OFF: a notification is consent-gated, and it is the
  // parent's phone that buzzes.
  static const String _kRemindersEnabled = 'reminders.enabled';
  static const String _kReminderKey = 'reminders.scheduled_key';

  /// `null` means "follow the device language".
  String? get languageCode => _prefs.getString(_kLanguage);

  Future<void> setLanguageCode(String code) => _prefs.setString(_kLanguage, code);

  bool get hasSeenWelcome => _prefs.getBool(_kSeenWelcome) ?? false;

  Future<void> markWelcomeSeen() => _prefs.setBool(_kSeenWelcome, true);

  bool get onboardingDone => _prefs.getBool(_kOnboardingDone) ?? false;

  Future<void> setOnboardingDone(bool value) => _prefs.setBool(_kOnboardingDone, value);

  String? get lastChildId => _prefs.getString(_kLastChildId);

  Future<void> setLastChildId(String childId) => _prefs.setString(_kLastChildId, childId);

  /// Cached entitlement, as JSON. The cache exists so the app can render the
  /// right tier offline; Google Play is still the authority on every launch.
  String? get premiumJson => _prefs.getString(_kPremium);

  Future<void> setPremiumJson(String json) => _prefs.setString(_kPremium, json);

  Future<void> clearPremium() => _prefs.remove(_kPremium);

  /// The goal this device is working towards, e.g. `police_constable`.
  String? get goalId => _prefs.getString(_kGoalId);

  Future<void> setGoalId(String value) => _prefs.setString(_kGoalId, value);

  /// Lap-date keys (`yyyyMMdd`), never a local `DateTime` (AGENT-HANDOFF §4b).
  String? get goalStartKey => _prefs.getString(_kGoalStartKey);

  Future<void> setGoalStartKey(String value) => _prefs.setString(_kGoalStartKey, value);

  String? get goalTargetKey => _prefs.getString(_kGoalTargetKey);

  Future<void> setGoalTargetKey(String value) => _prefs.setString(_kGoalTargetKey, value);

  /// Placement is taken once per lap day; the level and the day it was taken on
  /// are stored together so "take it again tomorrow" is enforceable offline.
  String? get goalPlacementLevel => _prefs.getString(_kGoalPlacementLevel);

  Future<void> setGoalPlacementLevel(String value) =>
      _prefs.setString(_kGoalPlacementLevel, value);

  String? get goalPlacementKey => _prefs.getString(_kGoalPlacementKey);

  Future<void> setGoalPlacementKey(String value) =>
      _prefs.setString(_kGoalPlacementKey, value);

  bool get remindersEnabled => _prefs.getBool(_kRemindersEnabled) ?? false;

  Future<void> setRemindersEnabled(bool value) =>
      _prefs.setBool(_kRemindersEnabled, value);

  String? get reminderScheduledKey => _prefs.getString(_kReminderKey);

  Future<void> setReminderScheduledKey(String value) =>
      _prefs.setString(_kReminderKey, value);

  /// Removes the key rather than storing `''`, so "never scheduled" has exactly one
  /// representation (null) and `reminderScheduledKey` stays honest.
  Future<void> clearReminderScheduledKey() => _prefs.remove(_kReminderKey);

  String? get adultDeclaration => _prefs.getString(_kAdultDeclaration);

  Future<void> setAdultDeclaration(String version) =>
      _prefs.setString(_kAdultDeclaration, version);

  String? get topicAttemptsJson => _prefs.getString(_kTopicAttempts);

  Future<void> setTopicAttemptsJson(String value) =>
      _prefs.setString(_kTopicAttempts, value);

  Future<void> clearGoal() async {
    await _prefs.remove(_kTopicAttempts);
    await _prefs.remove(_kGoalId);
    await _prefs.remove(_kGoalStartKey);
    await _prefs.remove(_kGoalTargetKey);
    await _prefs.remove(_kGoalPlacementLevel);
    await _prefs.remove(_kGoalPlacementKey);
  }

  /// Used on sign-out so a second parent on the same phone starts clean.
  Future<void> clearAccountScoped() async {
    await _prefs.remove(_kLastChildId);
    await _prefs.remove(_kOnboardingDone);
    await _prefs.remove(_kPremium);
  }
}
