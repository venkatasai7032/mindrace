import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/premium/domain/premium_plan.dart';
import 'package:mindrace/features/premium/domain/premium_status.dart';

void main() {
  final DateTime purchased = DateTime.utc(2026, 11, 28, 10);

  group('free', () {
    test('is inactive and has no end date', () {
      const PremiumStatus free = PremiumStatus.free();

      expect(free.active, isFalse);
      expect(free.isFree, isTrue);
      expect(free.isActiveAt(purchased), isFalse);
      expect(free.daysLeft(purchased), 0);
      expect(free.plan, isNull);
    });
  });

  group('fromPurchase', () {
    test('a monthly purchase ends 30 days later and is not server-verified yet', () {
      final PremiumStatus status =
          PremiumStatus.fromPurchase(plan: PremiumPlan.monthly, now: purchased);

      expect(status.active, isTrue);
      expect(status.expiresAt, purchased.add(const Duration(days: 30)));
      expect(status.serverVerified, isFalse);
      expect(status.source, PremiumSource.play);
    });

    test('active before the end, inactive exactly at it', () {
      final PremiumStatus status =
          PremiumStatus.fromPurchase(plan: PremiumPlan.monthly, now: purchased);

      expect(status.isActiveAt(purchased.add(const Duration(days: 29))), isTrue);
      // The boundary belongs to the free tier.
      expect(status.isActiveAt(status.expiresAt!), isFalse);
      expect(status.isActiveAt(status.expiresAt!.add(const Duration(seconds: 1))), isFalse);
    });

    test('days left counts whole days', () {
      final PremiumStatus status =
          PremiumStatus.fromPurchase(plan: PremiumPlan.yearly, now: purchased);

      // 360 days from the purchase, so "days left" is 360 today, 359 tomorrow.
      expect(status.daysLeft(purchased), 360);
      expect(status.daysLeft(purchased.add(const Duration(days: 1))), 359);
      expect(status.daysLeft(status.expiresAt!), 0);
    });
  });

  group('encoding', () {
    test('round-trips through JSON', () {
      final PremiumStatus status =
          PremiumStatus.fromPurchase(plan: PremiumPlan.yearly, now: purchased);

      final PremiumStatus? back = PremiumStatus.decode(status.encode());

      expect(back, isNotNull);
      expect(back!.plan, PremiumPlan.yearly);
      expect(back.expiresAt, status.expiresAt);
      expect(back.active, isTrue);
    });

    test('junk in the cache degrades to null, never to a crash', () {
      expect(PremiumStatus.decode(null), isNull);
      expect(PremiumStatus.decode(''), isNull);
      expect(PremiumStatus.decode('not json'), isNull);
      expect(PremiumStatus.decode('[]'), isNull);
      expect(PremiumStatus.decode('{"active":true}'), isNull); // no plan
    });

    test('an unknown product id is not an entitlement', () {
      final PremiumStatus status = PremiumStatus.fromMap(<String, dynamic>{
        'active': true,
        'plan': 'mindrace_premium_lifetime',
      });

      expect(status.active, isFalse);
      expect(status.isFree, isTrue);
    });

    test('an expired map still parses but is not active now', () {
      final PremiumStatus status = PremiumStatus.fromMap(<String, dynamic>{
        'active': true,
        'plan': PremiumPlan.monthly.productId,
        'expiresAt': '2026-01-01T00:00:00.000Z',
      });

      expect(status.active, isTrue);
      expect(status.isActiveAt(purchased), isFalse);
    });
  });
}
