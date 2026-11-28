import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Why an operation failed, in words the UI can localise.
enum FailureKind {
  network,
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  tooManyRequests,
  permissionDenied,
  userDisabled,
  unknown,
}

/// A deliberately boring error type: every repository converts SDK exceptions
/// into this, so widgets never import Firebase exception classes.
class AppFailure implements Exception {
  const AppFailure(this.kind, {this.debugCode});

  final FailureKind kind;
  final String? debugCode;

  factory AppFailure.fromAuth(FirebaseAuthException e) {
    final code = e.code;
    final kind = switch (code) {
      'network-request-failed' => FailureKind.network,
      'invalid-email' ||
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' =>
        FailureKind.invalidCredentials,
      'email-already-in-use' => FailureKind.emailAlreadyInUse,
      'weak-password' => FailureKind.weakPassword,
      'too-many-requests' => FailureKind.tooManyRequests,
      'user-disabled' => FailureKind.userDisabled,
      _ => FailureKind.unknown,
    };
    return AppFailure(kind, debugCode: code);
  }

  factory AppFailure.fromFirestore(FirebaseException e) {
    final code = e.code;
    final kind = switch (code) {
      'unavailable' || 'deadline-exceeded' => FailureKind.network,
      'permission-denied' => FailureKind.permissionDenied,
      'too-many-requests' || 'resource-exhausted' => FailureKind.tooManyRequests,
      _ => FailureKind.unknown,
    };
    return AppFailure(kind, debugCode: code);
  }

  /// Catch-all for anything that is not a FirebaseException.
  factory AppFailure.unknown([Object? error]) =>
      AppFailure(FailureKind.unknown, debugCode: error?.toString());

  @override
  String toString() => 'AppFailure($kind${debugCode == null ? '' : ', $debugCode'})';
}
