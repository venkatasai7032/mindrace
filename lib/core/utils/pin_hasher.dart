import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../config/app_config.dart';

/// Hashes the parent PIN. The PIN itself is never written anywhere.
///
/// This is a UX gate, not a security boundary — the real protection for
/// purchases is Google Play re-authentication. Still, we never store a PIN in
/// plain text, because "it's only a UX gate" is how data leaks start.
class PinHasher {
  const PinHasher._();

  static String newSalt([Random? random]) {
    final rnd = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hash({required String pin, required String salt}) {
    final digest = sha256.convert(utf8.encode('$salt|$pin|${AppConfig.pinPepper}'));
    return digest.toString();
  }

  /// Compares without early exit, so timing does not leak the hash.
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
