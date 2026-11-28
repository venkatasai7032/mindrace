import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/services/prefs_service.dart';
import 'package:mindrace/features/premium/data/premium_gateway.dart';
import 'package:mindrace/features/premium/data/premium_repository.dart';
import 'package:mindrace/features/premium/domain/premium_plan.dart';
import 'package:mindrace/features/premium/domain/premium_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A store that answers exactly what the test tells it to. No platform channel,
/// no Play, no Firebase — the billing state machine is pure Dart.
class _FakeGateway implements PremiumGateway {
  _FakeGateway({
    this.owned,
    this.buyFailure,
    this.available = true,
  });

  PremiumStatus? owned;
  String? buyFailure;

  /// What `isAvailable()` answers. Read by the `store` group below — before
  /// that it was a decorative parameter, which is exactly why the analyzer
  /// flagged it.
  bool available;
  int restores = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<Map<String, String>> prices() async => const <String, String>{
        'mindrace_premium_monthly': '₹79.00',
        'mindrace_premium_yearly': '₹649.00',
      };

  @override
  Future<PremiumStatus> restore({required DateTime now}) async {
    restores++;
    return owned ?? const PremiumStatus.free();
  }

  @override
  Future<String?> buy(PremiumPlan plan, {required DateTime now}) async {
    if (buyFailure != null) return buyFailure;
    owned = PremiumStatus.fromPurchase(plan: plan, now: now);
    return null;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  // `setMockInitialValues` talks to a mocked platform channel, so the binding
  // must exist before the first test runs.
  TestWidgetsFlutterBinding.ensureInitialized();

  final DateTime now = DateTime.utc(2026, 11, 28, 10);

  Future<PremiumRepository> repository(_FakeGateway gateway, {DateTime? clock}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrefsService prefs = await PrefsService.load();
    return PremiumRepository(
      gateway: gateway,
      prefs: prefs,
      clock: () => clock ?? now,
    );
  }

  group('cache', () {
    test('an empty cache is the free tier', () async {
      final PremiumRepository repo = await repository(_FakeGateway());

      expect(repo.cached.isFree, isTrue);
    });

    test('a purchase is cached and survives a restart', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final PrefsService prefs = await PrefsService.load();
      final _FakeGateway gateway = _FakeGateway();

      final PremiumRepository first =
          PremiumRepository(gateway: gateway, prefs: prefs, clock: () => now);
      await first.purchase(PremiumPlan.monthly);

      final PremiumRepository second =
          PremiumRepository(gateway: _FakeGateway(), prefs: prefs, clock: () => now);
      expect(second.cached.plan, PremiumPlan.monthly);
      expect(second.cached.isActiveAt(now), isTrue);
    });
  });

  group('refresh', () {
    test('Play says purchased: active and cached', () async {
      final _FakeGateway gateway = _FakeGateway(
        owned: PremiumStatus.fromPurchase(plan: PremiumPlan.yearly, now: now),
      );
      final PremiumRepository repo = await repository(gateway);

      final PremiumStatus status = await repo.refresh();

      expect(status.plan, PremiumPlan.yearly);
      expect(repo.cached.isActiveAt(now), isTrue);
    });

    test('Play says nothing, but the cached period is still paid: keep it', () async {
      // A flight-mode launch must not take away what a parent paid for.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final PrefsService prefs = await PrefsService.load();
      final PremiumRepository warm =
          PremiumRepository(gateway: _FakeGateway(), prefs: prefs, clock: () => now);
      await warm.purchase(PremiumPlan.monthly);

      final PremiumRepository offline = PremiumRepository(
        gateway: _FakeGateway(),
        prefs: prefs,
        clock: () => now.add(const Duration(days: 2)),
      );
      final PremiumStatus status = await offline.refresh();

      expect(status.isActiveAt(now.add(const Duration(days: 2))), isTrue);
    });

    test('Play says nothing and the cached period is over: free, and cache cleared', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final PrefsService prefs = await PrefsService.load();
      final PremiumRepository warm =
          PremiumRepository(gateway: _FakeGateway(), prefs: prefs, clock: () => now);
      await warm.purchase(PremiumPlan.monthly);

      final DateTime later = now.add(const Duration(days: 31));
      final PremiumRepository expired =
          PremiumRepository(gateway: _FakeGateway(), prefs: prefs, clock: () => later);
      final PremiumStatus status = await expired.refresh();

      expect(status.isFree, isTrue);
      expect(prefs.premiumJson, isNull);
    });
  });

  group('store', () {
    test('storeAvailable() reports what the gateway says', () async {
      final PremiumRepository withPlay = await repository(_FakeGateway());
      final PremiumRepository withoutPlay =
          await repository(_FakeGateway(available: false));

      expect(await withPlay.storeAvailable(), isTrue);
      expect(await withoutPlay.storeAvailable(), isFalse);
    });

    test('the disabled gateway never claims a store', () async {
      // AppConfig.premiumEnabled == false swaps in DisabledPremiumGateway; a
      // beta build must not offer a purchase entry point at all.
      const DisabledPremiumGateway disabled = DisabledPremiumGateway();

      expect(await disabled.isAvailable(), isFalse);
    });
  });

  group('purchase', () {
    test('a successful buy returns null and turns the tier on', () async {
      final _FakeGateway gateway = _FakeGateway();
      final PremiumRepository repo = await repository(gateway);

      expect(await repo.purchase(PremiumPlan.monthly), isNull);
      expect(repo.cached.plan, PremiumPlan.monthly);
    });

    test('a store failure returns a code and changes nothing', () async {
      final _FakeGateway gateway = _FakeGateway(buyFailure: 'failed');
      final PremiumRepository repo = await repository(gateway);

      expect(await repo.purchase(PremiumPlan.yearly), 'failed');
      expect(repo.cached.isFree, isTrue);
    });

    test('the disabled store is never even asked for a price', () async {
      const DisabledPremiumGateway disabled = DisabledPremiumGateway();

      expect(await disabled.prices(), isEmpty);
      expect(await disabled.isAvailable(), isFalse);
      expect(await disabled.buy(PremiumPlan.monthly, now: now), 'premium-disabled');
      expect((await disabled.restore(now: now)).isFree, isTrue);
    });
  });

  group('sign-out', () {
    test('forget clears the cache so the next parent starts free', () async {
      final _FakeGateway gateway = _FakeGateway();
      final PremiumRepository repo = await repository(gateway);
      await repo.purchase(PremiumPlan.monthly);

      await repo.forget();

      expect(repo.cached.isFree, isTrue);
    });
  });
}
