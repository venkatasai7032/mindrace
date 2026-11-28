import 'package:flutter/foundation.dart';

import '../../../core/services/prefs_service.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import 'premium_gateway.dart';

/// Owns the local cache and the store conversation. No UI, no Riverpod, no
/// Firebase — so the billing state machine is testable with a fake gateway.
///
/// The cache is not a security boundary (a modified client can edit it); it
/// exists so the app shows the right tier on first paint and offline. Play is
/// asked again on every launch, and `serverVerified` stays false until Phase 7b.
class PremiumRepository {
  PremiumRepository({
    required PremiumGateway gateway,
    required PrefsService prefs,
    DateTime Function()? clock,
  })  : _gateway = gateway,
        _prefs = prefs,
        _clock = clock ?? DateTime.now;

  final PremiumGateway _gateway;
  final PrefsService _prefs;
  final DateTime Function() _clock;

  /// What the last launch knew, without touching the network.
  PremiumStatus get cached {
    final PremiumStatus? status = PremiumStatus.decode(_prefs.premiumJson);
    return status ?? const PremiumStatus.free();
  }

  Future<bool> storeAvailable() => _gateway.isAvailable();

  /// Play's localised prices, keyed by product id. Empty = show no price.
  Future<Map<String, String>> prices() => _gateway.prices();

  /// Ask Play what is owned, then cache the answer. A failed or empty answer
  /// does **not** downgrade a parent whose subscription is still inside its paid
  /// period on the local estimate — otherwise a flight-mode launch would take
  /// away something they paid for.
  Future<PremiumStatus> refresh() async {
    final DateTime now = _clock();
    final PremiumStatus fromStore;
    try {
      fromStore = await _gateway.restore(now: now);
    } catch (error) {
      debugPrint('premium restore failed: $error');
      return cached;
    }

    if (fromStore.isActiveAt(now)) {
      await _persist(fromStore);
      return fromStore;
    }

    final PremiumStatus local = cached;
    if (local.isActiveAt(now)) return local;

    await _clear();
    return const PremiumStatus.free();
  }

  /// Buy [plan]. Returns `null` when the store accepted the flow (the
  /// entitlement itself arrives through the stream and is picked up by
  /// [refresh]), or a machine code for the UI to translate.
  Future<String?> purchase(PremiumPlan plan) async {
    final String? failure = await _gateway.buy(plan, now: _clock());
    if (failure != null) return failure;

    // Give Play a moment to deliver the purchase on the stream, then ask once.
    final PremiumStatus status = await refresh();
    return status.isActiveAt(_clock()) ? null : 'pending';
  }

  Future<PremiumStatus> restorePurchases() => refresh();

  /// Sign-out: the next parent on this phone must not inherit a tier.
  Future<void> forget() async {
    await _clear();
    await _gateway.dispose();
  }

  Future<void> _persist(PremiumStatus status) => _prefs.setPremiumJson(status.encode());

  Future<void> _clear() => _prefs.clearPremium();
}
