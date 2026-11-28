import 'package:flutter/foundation.dart';

import 'analytics_event.dart';

/// Where analytics events go.
///
/// Phase 7 ships the **contract**, not a vendor: `firebase_analytics` is not in
/// `pubspec.yaml` yet (adding it changes the Android Gradle setup and must be
/// verified on a device). Until it is added, [DebugAnalyticsService] logs in
/// debug builds and does nothing in release — which is exactly what an app for
/// children should do by default.
///
/// To switch on the real sink later:
/// 1. `flutter pub add firebase_analytics`
/// 2. implement `FirebaseAnalyticsService implements AnalyticsService`
/// 3. flip `AppConfig.analyticsEnabled`
/// Nothing else in the codebase changes: call sites only know this interface.
abstract class AnalyticsService {
  void log(AnalyticsRecord record);

  /// Call once at app start.
  Future<void> setCollectionEnabled(bool enabled) async {}
}

/// Logs to the console in debug, silent in release. Never throws, never blocks.
class DebugAnalyticsService implements AnalyticsService {
  const DebugAnalyticsService();

  @override
  void log(AnalyticsRecord record) {
    if (kDebugMode) {
      debugPrint('[analytics] ${record.event.name} ${record.params}');
    }
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}
}

/// Collects events in memory — used by widget tests and the debug screen.
class InMemoryAnalyticsService implements AnalyticsService {
  final List<AnalyticsRecord> records = <AnalyticsRecord>[];

  @override
  void log(AnalyticsRecord record) => records.add(record);

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}
}
