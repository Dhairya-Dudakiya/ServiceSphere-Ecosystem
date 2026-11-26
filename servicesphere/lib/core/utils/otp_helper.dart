import 'dart:math';

/// Generates a cryptographically secure 6-digit OTP string (`100000`–`999999`)
/// matching the format verified by the `verifyJobOTP` Cloud Function.
String generateSixDigitOtp() {
  final random = Random.secure();
  return (100000 + random.nextInt(900000)).toString();
}
