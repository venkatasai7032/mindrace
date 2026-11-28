import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/utils/field_error.dart';
import 'package:mindrace/core/utils/validators.dart';

void main() {
  group('email', () {
    test('empty is required', () {
      expect(Validators.email(''), FieldError.required);
      expect(Validators.email(null), FieldError.required);
    });

    test('malformed is invalid', () {
      expect(Validators.email('ravi@'), FieldError.invalidEmail);
      expect(Validators.email('ravi.example.com'), FieldError.invalidEmail);
      expect(Validators.email('ravi@example'), FieldError.invalidEmail);
    });

    test('normal addresses pass', () {
      expect(Validators.email('ravi.kumar+mind@gmail.com'), isNull);
      expect(Validators.email('  parent@mindrace.in  '), isNull);
    });
  });

  group('password', () {
    test('needs 8+ chars, a letter and a digit', () {
      expect(Validators.password('a1'), FieldError.weakPassword);
      expect(Validators.password('abcdefgh'), FieldError.weakPassword);
      expect(Validators.password('12345678'), FieldError.weakPassword);
      expect(Validators.password('abcdefg1'), isNull);
    });

    test('confirm must match', () {
      expect(Validators.passwordConfirm('abcd1234', 'abcd1234'), isNull);
      expect(Validators.passwordConfirm('abcd12345', 'abcd1234'), FieldError.passwordMismatch);
      expect(Validators.passwordConfirm('', 'abcd1234'), FieldError.required);
    });
  });

  group('nickname', () {
    test('length bounds', () {
      expect(Validators.nickname('a'), FieldError.nicknameLength);
      expect(Validators.nickname('a' * 17), FieldError.nicknameLength);
      expect(Validators.nickname('Sruthi'), isNull);
    });

    test('accepts Telugu script and digits', () {
      expect(Validators.nickname('శ్రుతి'), isNull);
      expect(Validators.nickname('SpeedyPuli42'), isNull);
      expect(Validators.nickname('ravi_kumar-7'), isNull);
    });

    test('rejects symbols, emoji and numbers-only', () {
      expect(Validators.nickname('🐯'), FieldError.nicknameChars);
      expect(Validators.nickname('ravi@home'), FieldError.nicknameChars);
      expect(Validators.nickname('12345'), FieldError.nicknameChars);
      expect(Validators.nickname('....'), FieldError.nicknameChars);
    });

    test('rejects blocklisted words regardless of case', () {
      expect(Validators.nickname('Admin'), FieldError.nicknameBlocked);
      expect(Validators.nickname('MODDA'), FieldError.nicknameBlocked);
    });
  });

  group('parent birth year', () {
    test('18+ rule', () {
      final int tooYoung = DateTime.now().year - 10;
      expect(Validators.parentBirthYear('$tooYoung'), FieldError.underage);
      expect(Validators.parentBirthYear('${DateTime.now().year - 35}'), isNull);
      expect(Validators.parentBirthYear('1899'), FieldError.birthYearInvalid);
      expect(Validators.parentBirthYear('abcd'), FieldError.birthYearInvalid);
      expect(Validators.parentBirthYear(''), FieldError.required);
    });
  });

  group('pin', () {
    test('must be exactly 4 digits', () {
      expect(Validators.pin('123'), FieldError.pinLength);
      expect(Validators.pin('12345'), FieldError.pinLength);
      expect(Validators.pin('12a4'), FieldError.pinLength);
      expect(Validators.pin('1234'), isNull);
    });
  });
}
