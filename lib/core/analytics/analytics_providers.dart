import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'analytics_service.dart';

/// The app's analytics sink. Swap the implementation here (one line) when
/// `firebase_analytics` is added; nothing else changes.
final Provider<AnalyticsService> analyticsProvider =
    Provider<AnalyticsService>((ref) => const DebugAnalyticsService());
