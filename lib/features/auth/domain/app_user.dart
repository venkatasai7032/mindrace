/// The signed-in adult (Firebase Auth user). Deliberately tiny: Auth is the only
/// place the email lives, and children never have their own credentials.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.emailVerified,
  });

  final String uid;
  final String email;
  final bool emailVerified;
}
