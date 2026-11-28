import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import 'premium_gateway.dart';

/// The real store, via `in_app_purchase`.
///
/// Deliberately thin: it does four things Play supports well —
/// `isAvailable`, `queryProductDetails`, `buyNonConsumable` (the plugin's call
/// for subscriptions too), `restorePurchases` — and it reads the result from
/// `purchaseStream`. Everything it learns is passed to the repository as a
/// [PremiumStatus] with `serverVerified: false`.
///
/// ⚠️ KNOWN RISK — this file has **never been run against Play**, because the
/// build sandbox has no Play Services and no Android device. Treat the first
/// run on a licence-tester account as the review of this file, not as a rubber
/// stamp (docs/PHASE11-BILLING.md §4 has the exact 13-step script).
class PlayPremiumGateway implements PremiumGateway {
  PlayPremiumGateway({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final List<PurchaseDetails> _pending = <PurchaseDetails>[];

  /// How long `restore` waits for the stream before answering "nothing owned".
  /// Play usually answers in well under a second; a slow answer must not block
  /// the first paint of a parent's screen.
  static const Duration _restoreTimeout = Duration(seconds: 8);

  void _listen() {
    _subscription ??= _iap.purchaseStream.listen(
      (List<PurchaseDetails> purchases) {
        for (final PurchaseDetails purchase in purchases) {
          _pending.add(purchase);
          // A purchase is only delivered once: acknowledge it or Play refunds
          // after three days. `completePurchase` is safe to call twice.
          if (purchase.pendingCompletePurchase) {
            unawaited(_complete(purchase));
          }
        }
      },
      onError: (Object error) {
        debugPrint('Play Billing stream error: $error');
      },
    );
  }

  Future<void> _complete(PurchaseDetails purchase) async {
    try {
      await _iap.completePurchase(purchase);
    } catch (error) {
      debugPrint('completePurchase failed: $error');
    }
  }

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } catch (error) {
      debugPrint('Play Billing not available: $error');
      return false;
    }
  }

  @override
  Future<Map<String, String>> prices() async {
    try {
      final ProductDetailsResponse response =
          await _iap.queryProductDetails(PremiumPlan.productIds);
      return <String, String>{
        for (final ProductDetails details in response.productDetails)
          details.id: details.price,
      };
    } catch (error) {
      debugPrint('queryProductDetails failed: $error');
      return const <String, String>{};
    }
  }

  @override
  Future<PremiumStatus> restore({required DateTime now}) async {
    _listen();
    _pending.clear();

    // Two independent ways to learn the truth: the stream (a purchase made on
    // another device, or a delayed Play response) and the explicit restore call.
    final Completer<PremiumStatus> completer = Completer<PremiumStatus>();
    bool restoreSent = false;

    void maybeComplete() {
      if (completer.isCompleted) return;
      for (final PurchaseDetails purchase in _pending) {
        final PremiumStatus? status = _statusFrom(purchase, now);
        if (status != null) {
          completer.complete(status);
          return;
        }
      }
      if (restoreSent && _pending.isEmpty) {
        completer.complete(const PremiumStatus.free());
      }
    }

    final StreamSubscription<List<PurchaseDetails>> listener =
        _iap.purchaseStream.listen((_) => maybeComplete());

    try {
      // `in_app_purchase` 3.x returns `Future<void>` here (`Future<bool>` in
      // 2.x), and the doc is explicit: "this method does not return the result
      // of the purchase" — the truth arrives on `purchaseStream`, so the reply
      // carries no information about what is owned. What it *is* good for is
      // knowing that the request reached Play; before the reply lands the true
      // answer is "not known yet", which is why the early exit below waits.
      await _iap.restorePurchases();
      restoreSent = true;
      // Play was asked and the stream has delivered nothing: no reason to sit on
      // the 8 s timeout on every cold launch of a free account.
      if (_pending.isEmpty && !completer.isCompleted) {
        completer.complete(const PremiumStatus.free());
      }
      maybeComplete();
      return await completer.future.timeout(
        _restoreTimeout,
        onTimeout: () => const PremiumStatus.free(),
      );
    } catch (error) {
      debugPrint('restorePurchases failed: $error');
      return const PremiumStatus.free();
    } finally {
      await listener.cancel();
    }
  }

  @override
  Future<String?> buy(PremiumPlan plan, {required DateTime now}) async {
    try {
      _listen();
      final ProductDetailsResponse response =
          await _iap.queryProductDetails(<String>{plan.productId});
      if (response.productDetails.isEmpty) return 'product-unavailable';

      final ProductDetails details = response.productDetails.first;
      // Subscriptions use buyNonConsumable in in_app_purchase 3.x: the plugin
      // treats a subscription as a non-consumable entitlement.
      final bool started = await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
      return started ? null : 'already-owned';
    } catch (error) {
      debugPrint('buyNonConsumable failed: $error');
      return 'failed';
    }
  }

  /// A `PurchaseDetails` is only an entitlement when Play says it is purchased
  /// or restored. Pending/cancelled/failed all mean "still free".
  PremiumStatus? _statusFrom(PurchaseDetails purchase, DateTime now) {
    if (purchase.status != PurchaseStatus.purchased &&
        purchase.status != PurchaseStatus.restored) {
      return null;
    }
    final PremiumPlan? plan = PremiumPlan.fromProductId(purchase.productID);
    if (plan == null) return null;
    return PremiumStatus.fromPurchase(plan: plan, now: now);
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
