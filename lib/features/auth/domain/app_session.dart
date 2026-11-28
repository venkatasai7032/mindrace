import 'app_user.dart';
import 'parent_profile.dart';

/// One object the router can make decisions from: signed in? consented?
/// PIN set? child added? Every redirect rule reads only these four booleans.
class AppSession {
  const AppSession({this.user, this.parent});

  const AppSession.signedOut()
      : user = null,
        parent = null;

  final AppUser? user;
  final ParentProfile? parent;

  bool get isSignedIn => user != null;
  bool get isAdultChecked => parent != null;
  bool get hasConsent => parent?.hasConsent ?? false;
  bool get hasPin => parent?.pinSet ?? false;
  bool get hasChild => parent?.hasChild ?? false;

  /// Everything the shell needs is in place.
  bool get isReady => isSignedIn && isAdultChecked && hasConsent && hasChild;
}
