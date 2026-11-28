import '../../../core/config/app_config.dart';

/// The two products on sale. Everything here is *display* data: the amount the
/// parent is actually charged comes from Google Play's `ProductDetails`, which
/// can be in another currency after Play's local pricing. This class exists so
/// the paywall, the plan maths and the tests agree on what the plan is.
enum PremiumPlan {
  monthly(
    productId: AppConfig.premiumMonthlyProductId,
    priceInr: AppConfig.premiumMonthlyInr,
    months: 1,
  ),
  yearly(
    productId: AppConfig.premiumYearlyProductId,
    priceInr: AppConfig.premiumYearlyInr,
    months: 12,
  );

  const PremiumPlan({
    required this.productId,
    required this.priceInr,
    required this.months,
  });

  /// Must match Play Console exactly.
  final String productId;

  /// Display price in whole rupees (launch price, spec §9).
  final int priceInr;

  /// How long one billing period covers, for the client-side expiry estimate.
  final int months;

  static PremiumPlan? fromProductId(String productId) {
    for (final PremiumPlan plan in values) {
      if (plan.productId == productId) return plan;
    }
    return null;
  }

  static Set<String> get productIds =>
      <String>{for (final PremiumPlan plan in values) plan.productId};

  /// Whole rupees per month, e.g. ₹649/12 = ₹54.08… → 54.
  int get rupeesPerMonth => priceInr ~/ months;

  /// How much the yearly plan saves against 12 monthly payments, in percent.
  ///
  /// 12 × 79 = 948 vs 649 → 299 saved → 31.5% → 31 (rounded down, because a
  /// discount claim must never round in our own favour). Any other plan claims
  /// no saving at all — the monthly plan is the thing being compared against.
  int get yearlySavingPercent {
    if (this != PremiumPlan.yearly) return 0;
    final int monthlyForAYear = PremiumPlan.monthly.priceInr * 12;
    if (monthlyForAYear <= 0) return 0;
    final int saved = monthlyForAYear - priceInr;
    if (saved <= 0) return 0;
    return (saved * 100) ~/ monthlyForAYear;
  }

  /// A billing period as a duration, for the **estimate** of when access ends
  /// without a server to ask. Google owns the truth; see PremiumStatus.
  Duration get period => Duration(days: months * 30);

  /// The store-facing price, only ever used where a real price cannot be read
  /// (offline first paint). The UI prefers Play's localised price string.
  String get priceLabel => '₹$priceInr';
}
