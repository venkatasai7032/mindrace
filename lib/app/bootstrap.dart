import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analytics/error_reporter.dart';
import '../core/providers/app_providers.dart';
import '../core/services/prefs_service.dart';
import 'app.dart';

/// Boots Firebase, loads local preferences, then starts the app.
///
/// Any failure here is shown as a readable screen (not a black screen), because
/// a parent in beta will otherwise just uninstall.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Phase 7: every uncaught error goes through one function, so switching the
  // sink to Crashlytics later is a one-line change here (no call-site edits).
  installErrorHandlers(const DebugErrorReporter());

  try {
    // Android reads android/app/google-services.json automatically.
    await Firebase.initializeApp();
    await _activateAppCheck();
  } catch (error, stack) {
    debugPrint('MindRace bootstrap failed: $error\n$stack');
    runApp(BootstrapErrorApp(error: error));
    return;
  }

  final PrefsService prefs = await PrefsService.load();

  runApp(
    ProviderScope(
      overrides: <Override>[
        prefsServiceProvider.overrideWithValue(prefs),
      ],
      child: const MindRaceApp(),
    ),
  );
}

/// App Check attests that requests come from our real app, not a script.
/// Non-fatal in Phase 1: enforcement is switched on in Phase 7.
Future<void> _activateAppCheck() async {
  try {
    if (kDebugMode) {
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.debug,
      );
    } else {
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.playIntegrity,
      );
    }
  } catch (error) {
    debugPrint('App Check not activated (continuing): $error');
  }
}

/// Friendly first-run failure screen with the three things that actually go wrong.
class BootstrapErrorApp extends StatelessWidget {
  const BootstrapErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('⚠️', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 12),
                  const Text(
                    'MindRace could not start',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text('Firebase did not initialise. Check, in order:'),
                  const SizedBox(height: 12),
                  const Text(
                    '1. android/app/google-services.json exists and matches the '
                    'applicationId (in.mindrace.app).\n'
                    '2. The com.google.gms.google-services Gradle plugin is applied.\n'
                    '3. This device has internet on first launch.',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Details: $error',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
