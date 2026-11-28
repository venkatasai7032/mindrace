import '../../l10n/generated/app_localizations.dart';
import 'field_error.dart';

/// Maps a validation code to a localised message. Validators stay string-free.
extension FieldErrorText on AppLocalizations {
  String fieldError(FieldError error) {
    return switch (error) {
      FieldError.required => errRequired,
      FieldError.invalidEmail => errInvalidEmail,
      FieldError.weakPassword => errWeakPassword,
      FieldError.passwordMismatch => errPasswordMismatch,
      FieldError.nicknameLength => errNicknameLength,
      FieldError.nicknameChars => errNicknameChars,
      FieldError.nicknameBlocked => errNicknameBlocked,
      FieldError.birthYearInvalid => errBirthYearInvalid,
      FieldError.underage => errUnderage,
      FieldError.pinLength => errPinLength,
      FieldError.pinMismatch => errPinMismatch,
    };
  }
}
