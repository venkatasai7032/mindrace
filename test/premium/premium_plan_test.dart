import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/premium/domain/premium_plan.dart';

void main() {
  group('catalogue', () {
    test('both product ids resolve, and the ids are the Play Console strings', () {
      expect(PremiumPlan.fromProductId('mindrace_premium_monthly'), PremiumPlan.monthly);
      expect(PremiumPlan.fromProductId('mindrace_premium_yearly'), PremiumPlan.yearly);
      expect(PremiumPlan.fromProductId('mindrace_premium_weekly'), isNull);
      expect(PremiumPlan.productIds, hasLength(2));
      expect(PremiumPlan.productIds, contains(AppConfig.premiumYearlyProductId));
    });

    test('the launch prices are the ones in the product spec', () {
      expect(PremiumPlan.monthly.priceInr, 79);
      expect(PremiumPlan.yearly.priceInr, 649);
      expect(PremiumPlan.monthly.priceLabel, '₹79');
      expect(PremiumPlan.yearly.priceLabel, '₹649');
    });

    test('a billing period is one month / twelve months', () {
      expect(PremiumPlan.monthly.period, const Duration(days: 30));
      expect(PremiumPlan.yearly.period, const Duration(days: 360));
    });
  });

  group('plan maths (hand-computed)', () {
    test('yearly works out to ₹54 a month', () {
      // 649 / 12 = 54.08…
      expect(PremiumPlan.yearly.rupeesPerMonth, 54);
      expect(PremiumPlan.monthly.rupeesPerMonth, 79);
    });

    test('yearly saves 31% against twelve monthly payments', () {
      // 79 × 12 = 948; 948 - 649 = 299; 299 × 100 = 29900; 29900 ÷ 948 = 31.5…
      // Rounded down on purpose: a discount claim must never flatter us.
      expect(PremiumPlan.yearly.yearlySavingPercent, 31);
    });

    test('the monthly plan claims no saving', () {
      // 79 × 12 - 79 × 12 = 0
      expect(PremiumPlan.monthly.yearlySavingPercent, 0);
    });
  });
}
