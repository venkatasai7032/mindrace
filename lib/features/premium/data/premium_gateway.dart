import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';

/// What the paywall is allowed to know about the store.
///
/// This interface exists for two reasons:
/// * unit tests never touch `in_app_purchase` (no platform channel, no Firebase);
/// * when Phase 7b adds server receipt verification, only the implementation
///   behind this interface changes — the UI and the gates do not.
abstract class PremiumGateway {
  /// Play Billing available on this device/account (it is not, on an emulator
  /// without Play, or in a country without billing).
  Future<bool> isAvailable();

  /// Localised, Play-owned price strings for the two plans, keyed by product id.
  /// Empty when the products are not configured yet — the UI then shows no
  /// purchase button rather than a guessed price.
  Future<Map<String, String>> prices();

  /// Ask Play what this account already owns. Called on launch and from the
  /// "Restore purchase" button; the answer is the *only* authority on tier in
  /// this phase.
  Future<PremiumStatus> restore({required DateTime now});

  /// Start a purchase. Returns `null` on success, or a short machine code the UI
  /// can map to copy (`store-unavailable`, `already-owned`, `failed`). Never
  /// throws: a failed purchase must not crash a parent's screen.
  Future<String?> buy(PremiumPlan plan, {required DateTime now});

  Future<void> dispose();
}

/// Used when `AppConfig.premiumEnabled` is false: no store calls at all, so a
/// beta build cannot even ask Google for a price.
class DisabledPremiumGateway implements PremiumGateway {
  const DisabledPremiumGateway();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<Map<String, String>> prices() async => const <String, String>{};

  @override
  Future<PremiumStatus> restore({required DateTime now}) async =>
      const PremiumStatus.free();

  @override
  Future<String?> buy(PremiumPlan plan, {required DateTime now}) async =>
      'premium-disabled';

  @override
  Future<void> dispose() async {}
}
