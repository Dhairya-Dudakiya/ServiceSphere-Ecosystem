import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Founder-only credential configuration for ServiceSphere HQ.
///
/// The static passcode is stored strictly as a SHA-256 hex digest rather than
/// plaintext, paired with Firebase Authentication for server-verified tokens.
class HqAccessConfig {
  HqAccessConfig._();

  static const String founderEmail = 'dhairyadudakiya52056@gmail.com';
  static const String founderDisplayName = 'Dhairya Dudakiya';
  static const String founderRoleLabel = 'Founder & Executive Operator';

  /// SHA-256 digest of the authorized Founder passcode.
  static const String founderPasscodeSha256 =
      '5a07d715c7d966d3ff5cc5895b8cd0005382f16d958f80459e0b8dc7333d3fb6';

  static String normalizeEmail(String? email) =>
      (email ?? '').trim().toLowerCase();

  static bool isAuthorizedFounderEmail(String? email) =>
      normalizeEmail(email) == founderEmail;

  static String hashPasscode(String rawPasscode) =>
      sha256.convert(utf8.encode(rawPasscode)).toString();

  static bool verifyFounderPasscode(String rawPasscode) {
    if (rawPasscode.isEmpty) return false;
    return hashPasscode(rawPasscode) == founderPasscodeSha256;
  }
}
