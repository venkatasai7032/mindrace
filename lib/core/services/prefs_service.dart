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

  /// Used on sign-out so a second parent on the same phone starts clean.
  Future<void> clearAccountScoped() async {
    await _prefs.remove(_kLastChildId);
    await _prefs.remove(_kOnboardingDone);
    await _prefs.remove(_kPremium);
  }
}
