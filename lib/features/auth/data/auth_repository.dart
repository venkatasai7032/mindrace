import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/app_user.dart';

/// Thin wrapper around FirebaseAuth. Converts every SDK exception into an
/// [AppFailure] so no widget needs to know about Firebase error codes.
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  Stream<AppUser?> authStateChanges() {
    return _auth.authStateChanges().map(_toAppUser);
  }

  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  AppUser? _toAppUser(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      emailVerified: user.emailVerified,
    );
  }

  Future<AppUser> signUp({required String email, required String password}) async {
    try {
      final UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = credential.user;
      if (user == null) {
        throw const AppFailure(FailureKind.unknown, debugCode: 'signup-no-user');
      }
      // Non-fatal: if the verification mail fails we still let the parent in and
      // show a banner. Blocking onboarding on email delivery loses users on 2G.
      try {
        await user.sendEmailVerification();
      } on FirebaseAuthException {
        // ignored on purpose
      }
      return _toAppUser(user)!;
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    }
  }

  Future<AppUser> signIn({required String email, required String password}) async {
    try {
      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = credential.user;
      if (user == null) {
        throw const AppFailure(FailureKind.unknown, debugCode: 'signin-no-user');
      }
      return _toAppUser(user)!;
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    }
  }

  Future<void> sendVerificationEmail() async {
    final User? user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw AppFailure.fromAuth(error);
    }
  }
}
