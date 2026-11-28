/// Validation failures as data, not strings.
///
/// Validators never format text — that is the UI's job (and it must be
/// localisable). This keeps `validators.dart` unit-testable without a BuildContext.
enum FieldError {
  required,
  invalidEmail,
  weakPassword,
  passwordMismatch,
  nicknameLength,
  nicknameChars,
  nicknameBlocked,
  birthYearInvalid,
  underage,
  pinLength,
  pinMismatch,
}
