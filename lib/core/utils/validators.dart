import '../config/app_config.dart';
import 'field_error.dart';

/// Pure functions. No Firebase, no widgets, no strings — 100% unit-testable.
class Validators {
  const Validators._();

  /// Intentionally simple: Firebase does the real validation. This only stops
  /// obvious typos before a network round-trip on a 2G connection.
  static final RegExp _email = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]{2,}$');

  /// Kept deliberately short — a long blocklist is a false-positive machine.
  /// Real moderation happens server-side before a nickname becomes visible.
  static const Set<String> blockedNicknames = <String>{
    'admin', 'moderator', 'teacher', 'mindrace', 'null', 'undefined',
    'sex', 'porn', 'fuck', 'bitch', 'rape', 'kill',
    'lanja', 'puku', 'modda', 'dengu', 'vedhava',
  };

  static FieldError? email(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return FieldError.required;
    if (!_email.hasMatch(v)) return FieldError.invalidEmail;
    return null;
  }

  /// 8+ characters with at least one letter and one digit. Firebase's own rule
  /// is 6, but this is an adult account that guards a child's data.
  static FieldError? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return FieldError.required;
    final hasLetter = v.contains(RegExp('[A-Za-z]'));
    final hasDigit = v.contains(RegExp('[0-9]'));
    if (v.length < 8 || !hasLetter || !hasDigit) return FieldError.weakPassword;
    return null;
  }

  static FieldError? passwordConfirm(String? value, String original) {
    if ((value ?? '').isEmpty) return FieldError.required;
    if (value != original) return FieldError.passwordMismatch;
    return null;
  }

  static FieldError? nickname(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return FieldError.required;
    if (v.length < AppConfig.minNicknameLength || v.length > AppConfig.maxNicknameLength) {
      return FieldError.nicknameLength;
    }
    for (final rune in v.runes) {
      if (!_isAllowedNicknameRune(rune)) return FieldError.nicknameChars;
    }
    if (blockedNicknames.contains(v.toLowerCase())) return FieldError.nicknameBlocked;
    // "12345" or "....." is not a name a classmate can shout across a ground.
    if (!v.runes.any(_isLetter)) return FieldError.nicknameChars;
    return null;
  }

  /// Birth year of the parent, checked against the 18+ rule.
  static FieldError? parentBirthYear(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return FieldError.required;
    final year = int.tryParse(v);
    if (year == null || year < 1900) return FieldError.birthYearInvalid;
    final age = DateTime.now().year - year;
    if (age < AppConfig.minParentAge) return FieldError.underage;
    if (age > 110) return FieldError.birthYearInvalid;
    return null;
  }

  static FieldError? pin(String? value) {
    final v = (value ?? '').trim();
    if (v.length != AppConfig.pinLength) return FieldError.pinLength;
    if (int.tryParse(v) == null) return FieldError.pinLength;
    return null;
  }

  // ------------------------------------------------------------------ helpers
  static bool _isLetter(int rune) {
    if (rune >= 0x41 && rune <= 0x5A) return true; // A-Z
    if (rune >= 0x61 && rune <= 0x7A) return true; // a-z
    if (rune >= 0x0C00 && rune <= 0x0C7F) return true; // Telugu
    if (rune >= 0x0900 && rune <= 0x097F) return true; // Devanagari
    return false;
  }

  static bool _isAllowedNicknameRune(int rune) {
    if (_isLetter(rune)) return true;
    if (rune >= 0x30 && rune <= 0x39) return true; // 0-9
    if (rune == 0x20) return true; // space
    if (rune == 0x2E) return true; // .
    if (rune == 0x5F) return true; // _
    if (rune == 0x2D) return true; // -
    if (rune >= 0x0C66 && rune <= 0x0C6F) return true; // Telugu digits
    return false;
  }
}
