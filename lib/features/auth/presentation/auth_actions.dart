import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/prefs_service.dart';
import '../../../core/services/secure_pin_store.dart';
import '../data/auth_repository.dart';
import '../data/child_repository.dart';
import '../data/parent_repository.dart';

/// Every write the onboarding flow performs, in one testable place.
///
/// Dependencies are injected as plain objects (no `Ref`), so this class can be
/// unit-tested with fakes and does not care which Riverpod version is installed.
class AuthActions {
  AuthActions({
    required AuthRepository authRepository,
    required ParentRepository parentRepository,
    required ChildRepository childRepository,
    required SecurePinStore pinStore,
    required PrefsService prefs,
  })  : _auth = authRepository,
        _parents = parentRepository,
        _children = childRepository,
        _pinStore = pinStore,
        _prefs = prefs;

  final AuthRepository _auth;
  final ParentRepository _parents;
  final ChildRepository _children;
  final SecurePinStore _pinStore;
  final PrefsService _prefs;

  String get _uid {
    final String? uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppFailure(FailureKind.permissionDenied, debugCode: 'not-signed-in');
    }
    return uid;
  }

  Future<void> signUp({required String email, required String password}) =>
      _auth.signUp(email: email, password: password);

  Future<void> signIn({required String email, required String password}) =>
      _auth.signIn(email: email, password: password);

  Future<void> resetPassword(String email) => _auth.sendPasswordReset(email);

  Future<void> sendVerificationEmail() => _auth.sendVerificationEmail();

  /// Adult check → creates the parent document with name + birth year.
  Future<void> createParentProfile({
    required String displayName,
    required int birthYear,
  }) async {
    final String uid = _uid;
    final String email = _auth.currentUser?.email ?? '';
    await _parents.createProfile(
      uid: uid,
      email: email,
      displayName: displayName,
      birthYear: birthYear,
    );
  }

  /// The legally important write. Also persists the language so the next launch
  /// opens in the language the notice was accepted in.
  Future<void> acceptConsent({
    required String noticeLanguage,
    required bool leaderboard,
    required bool notifications,
    required bool crashReports,
  }) async {
    final String uid = _uid;
    await _parents.recordConsent(
      uid: uid,
      noticeLanguage: noticeLanguage,
      leaderboard: leaderboard,
      notifications: notifications,
      crashReports: crashReports,
      appVersion: '${AppConfig.appVersion}+${AppConfig.buildTarget}',
    );
    await _prefs.setLanguageCode(noticeLanguage);
  }

  Future<void> setParentPin(String pin) async {
    final String uid = _uid;
    await _pinStore.savePin(uid: uid, pin: pin);
    await _parents.markPinSet(uid);
  }

  Future<bool> verifyParentPin(String pin) async {
    final String? uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    return _pinStore.verifyPin(uid: uid, pin: pin);
  }

  Future<String> addChild({
    required String nickname,
    required int classLevel,
    required String medium,
    required String avatarId,
  }) async {
    final String uid = _uid;
    final String childId = await _children.createChild(
      parentUid: uid,
      nickname: nickname,
      classLevel: classLevel,
      medium: medium,
      avatarId: avatarId,
    );
    await _prefs.setLastChildId(childId);
    return childId;
  }

  Future<void> selectChild(String childId) async {
    await _parents.setActiveChild(uid: _uid, childId: childId);
  }

  Future<void> changeLanguage(String languageCode) async {
    await _prefs.setLanguageCode(languageCode);
    await _parents.updateLanguage(uid: _uid, languageCode: languageCode);
  }

  Future<void> signOut() async {
    await _prefs.clearAccountScoped();
    await _auth.signOut();
  }
}

final Provider<AuthActions> authActionsProvider = Provider<AuthActions>((ref) {
  return AuthActions(
    authRepository: ref.watch(authRepositoryProvider),
    parentRepository: ref.watch(parentRepositoryProvider),
    childRepository: ref.watch(childRepositoryProvider),
    pinStore: ref.watch(securePinStoreProvider),
    prefs: ref.watch(prefsServiceProvider),
  );
});
