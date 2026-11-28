import 'package:flutter/foundation.dart';

/// Crash reporting contract (Crashlytics in Phase 7b).
///
/// `firebase_crashlytics` is not in `pubspec.yaml` yet for the same reason as
/// analytics: it needs a device to verify and it must never carry child data.
/// What ships now is the **wiring** — every uncaught Dart error and every
/// framework error goes through one function, so switching the sink on later is
/// a one-line change in `main.dart`.
abstract class ErrorReporter {
  void recordError(Object error, StackTrace? stack, {String? context});

  void log(String message);
}

/// Console-only reporter: prints in debug, stays quiet in release.
class DebugErrorReporter implements ErrorReporter {
  const DebugErrorReporter();

  @override
  void recordError(Object error, StackTrace? stack, {String? context}) {
    if (kDebugMode) {
      debugPrint('[error]${context == null ? '' : ' ($context)'} $error');
      if (stack != null) debugPrint('$stack');
    }
  }

  @override
  void log(String message) {
    if (kDebugMode) debugPrint('[log] $message');
  }
}

/// Installs [reporter] as Flutter's global error handler.
///
/// Kept out of `main.dart`'s body so it can be tested and so the wiring is
/// reviewable in one place.
void installErrorHandlers(ErrorReporter reporter) {
  FlutterError.onError = (FlutterErrorDetails details) {
    reporter.recordError(details.exception, details.stack, context: 'flutter');
    if (kDebugMode) FlutterError.presentError(details);
  };
}
