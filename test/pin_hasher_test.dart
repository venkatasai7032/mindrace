import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/utils/pin_hasher.dart';

void main() {
  test('same pin + salt produces the same hash', () {
    const String salt = 'fixed-salt';
    expect(
      PinHasher.hash(pin: '1234', salt: salt),
      PinHasher.hash(pin: '1234', salt: salt),
    );
  });

  test('different salts produce different hashes', () {
    expect(
      PinHasher.hash(pin: '1234', salt: 'salt-a'),
      isNot(PinHasher.hash(pin: '1234', salt: 'salt-b')),
    );
  });

  test('hash never contains the pin in plain text', () {
    final String hash = PinHasher.hash(pin: '9876', salt: 'salt');
    expect(hash.contains('9876'), isFalse);
    expect(hash.length, 64); // sha256 hex
  });

  test('constant time compare', () {
    expect(PinHasher.constantTimeEquals('abc', 'abc'), isTrue);
    expect(PinHasher.constantTimeEquals('abc', 'abd'), isFalse);
    expect(PinHasher.constantTimeEquals('abc', 'abcd'), isFalse);
  });

  test('salt is random and url safe', () {
    final Random random = Random(7);
    final String a = PinHasher.newSalt(random);
    final String b = PinHasher.newSalt(random);
    expect(a, isNot(b));
    expect(RegExp(r'^[A-Za-z0-9_\-=]+$').hasMatch(a), isTrue);
  });
}
