import 'app/bootstrap.dart';

/// Entry point. Intentionally tiny: everything testable lives in `app/` and
/// `features/`, so widget tests can boot the app without Firebase.
Future<void> main() async {
  await bootstrap();
}
