import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../data/play_premium_gateway.dart';
import '../data/premium_gateway.dart';
import '../data/premium_repository.dart';
import '../domain/premium_limits.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';

/// The store, or a no-op while Premium is not on sale. Nothing else in the app
/// may import `in_app_purchase`.
final Provider<PremiumGateway> premiumGatewayProvider = Provider<PremiumGateway>((ref) {
  if (!AppConfig.premiumEnabled) return const DisabledPremiumGateway();
  final PlayPremiumGateway gateway = PlayPremiumGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

final Provider<PremiumRepository> premiumRepositoryProvider =
    Provider<PremiumRepository>((ref) {
  return PremiumRepository(
    gateway: ref.watch(premiumGatewayProvider),
    prefs: ref.watch(prefsServiceProvider),
  );
});

/// The tier, as this device knows it. Starts from the cache (no await on first
/// paint) and asks Play in the background once, if Premium is on sale.
class PremiumController extends StateNotifier<PremiumStatus> {
  PremiumController(this._repository) : super(_repository.cached) {
    if (AppConfig.premiumEnabled) {
      // Fire and forget: a slow store must never block the first screen.
      _refresh();
    }
  }

  final PremiumRepository _repository;

  PremiumStatus get effective {
    if (!AppConfig.premiumEnabled) return const PremiumStatus.free();
    return state.isActiveAt(DateTime.now()) ? state : const PremiumStatus.free();
  }

  Future<void> _refresh() async {
    final PremiumStatus status = await _repository.refresh();
    if (mounted) state = status;
  }

  Future<bool> reload() async {
    if (!AppConfig.premiumEnabled) return false;
    final PremiumStatus status = await _repository.refresh();
    if (!mounted) return false;
    state = status;
    return status.isActiveAt(DateTime.now());
  }

  Future<Map<String, String>> prices() => _repository.prices();

  Future<bool> storeAvailable() => _repository.storeAvailable();

  /// Returns `null` on success, or a code (`premium-disabled`,
  /// `product-unavailable`, `pending`, `failed`, …) for the UI to translate.
  Future<String?> purchase(PremiumPlan plan) async {
    final String? failure = await _repository.purchase(plan);
    if (!mounted) return failure;
    state = _repository.cached;
    return failure;
  }
}

final StateNotifierProvider<PremiumController, PremiumStatus> premiumStatusProvider =
    StateNotifierProvider<PremiumController, PremiumStatus>((ref) {
  return PremiumController(ref.watch(premiumRepositoryProvider));
});

/// True only when a real, unexpired purchase exists **and** Premium is on sale.
/// Every gate goes through this provider, never through the raw status.
final Provider<bool> premiumActiveProvider = Provider<bool>((ref) {
  final PremiumStatus status = ref.watch(premiumStatusProvider);
  if (!AppConfig.premiumEnabled) return false;
  return status.isActiveAt(DateTime.now());
});

// Convenience gates, so widgets never recompute the rules themselves.

final Provider<int> maxChildrenProvider = Provider<int>((ref) {
  return PremiumLimits.maxChildren(premiumActive: ref.watch(premiumActiveProvider));
});

final Provider<int> newCardsPerDayProvider = Provider<int>((ref) {
  return PremiumLimits.newCardsPerDay(premiumActive: ref.watch(premiumActiveProvider));
});

final Provider<bool> fullWeeklyReportProvider = Provider<bool>((ref) {
  return PremiumLimits.fullWeeklyReport(premiumActive: ref.watch(premiumActiveProvider));
});
