import 'package:serverpod/serverpod.dart';

// No email delivery is configured yet, so codes are written to the server log
// in development and test only. Other run modes must never log a code.
void logVerificationCode(
  Session session, {
  required String purpose,
  required String email,
  required String verificationCode,
}) {
  final runMode = Serverpod.instance.runMode;
  if (runMode == ServerpodRunMode.development ||
      runMode == ServerpodRunMode.test) {
    session.log('$purpose code for $email: $verificationCode');
  } else {
    session.log(
      'Email delivery is not configured; $purpose code for $email was not sent',
      level: LogLevel.warning,
    );
  }
}
