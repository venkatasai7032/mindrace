import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/config/app_config.dart';
import 'package:mindrace/features/learn/domain/study_queue.dart';
import 'package:mindrace/features/premium/domain/premium_limits.dart';

void main() {
  group('while Premium is not on sale', () {
    // This is today's build (AppConfig.premiumEnabled == false): nothing may be
    // taken away from a beta family.
    test('every family keeps three racer profiles', () {
      expect(PremiumLimits.maxChildren(premiumActive: false), AppConfig.maxChildren);
      expect(PremiumLimits.maxChildren(premiumActive: true), AppConfig.maxChildren);
      expect(PremiumLimits.enforced(), isFalse);
    });

    test('the daily card allowance is the generous one', () {
      expect(PremiumLimits.newCardsPerDay(premiumActive: false), 20);
      expect(PremiumLimits.newCardsPerDay(premiumActive: true), 20);
    });

    test('the weekly report is the full one for everybody', () {
      expect(PremiumLimits.fullWeeklyReport(premiumActive: false), isTrue);
      expect(PremiumLimits.fullWeeklyReport(premiumActive: true), isTrue);
    });
  });

  group('once Premium is on sale (enforced: true)', () {
    test('free is one child, premium is three', () {
      expect(PremiumLimits.maxChildren(premiumActive: false, enforced: true), 1);
      expect(PremiumLimits.maxChildren(premiumActive: true, enforced: true), 3);
    });

    test('canAddChild follows the same limit at every count', () {
      // free
      expect(
        PremiumLimits.canAddChild(currentCount: 0, premiumActive: false, enforced: true),
        isTrue,
      );
      expect(
        PremiumLimits.canAddChild(currentCount: 1, premiumActive: false, enforced: true),
        isFalse,
      );
      // premium
      expect(
        PremiumLimits.canAddChild(currentCount: 2, premiumActive: true, enforced: true),
        isTrue,
      );
      expect(
        PremiumLimits.canAddChild(currentCount: 3, premiumActive: true, enforced: true),
        isFalse,
      );
    });

    test('free gets 5 new cards a day, premium 20', () {
      expect(PremiumLimits.newCardsPerDay(premiumActive: false, enforced: true), 5);
      expect(PremiumLimits.newCardsPerDay(premiumActive: true, enforced: true), 20);
    });

    test('the full report is the premium one', () {
      expect(PremiumLimits.fullWeeklyReport(premiumActive: false, enforced: true), isFalse);
      expect(PremiumLimits.fullWeeklyReport(premiumActive: true, enforced: true), isTrue);
    });

    test('the advertised comparison matches the numbers actually enforced', () {
      final List<PremiumBenefit> benefits = PremiumLimits.benefits;
      expect(benefits.map((PremiumBenefit b) => b.id), <String>['children', 'cards', 'report']);

      final PremiumBenefit children = benefits.first;
      expect(children.freeValue, '${PremiumLimits.maxChildren(premiumActive: false, enforced: true)} child');
      expect(children.premiumValue,
          '${PremiumLimits.maxChildren(premiumActive: true, enforced: true)} children');

      final PremiumBenefit cards = benefits[1];
      expect(cards.freeValue,
          '${PremiumLimits.newCardsPerDay(premiumActive: false, enforced: true)} new cards/day');
      expect(cards.premiumValue,
          '${PremiumLimits.newCardsPerDay(premiumActive: true, enforced: true)} new cards/day');
    });
  });

  group('agreement with the study queue', () {
    test('AppConfig and StudyQueue quote the same card allowance', () {
      // Two constants describing one number is how free/premium copy drifts
      // away from what the code actually does; this test is the leash.
      expect(AppConfig.freeNewCardsPerDay, StudyQueue.freeNewPerDay);
      expect(AppConfig.premiumNewCardsPerDay, StudyQueue.maxCards);
    });
  });

  group('never gated', () {
    test('safety and privacy are not in the benefit list', () {
      const List<String> forbidden = <String>[
        'delete', 'privacy', 'export', 'consent', 'pin', 'leaderboard',
      ];
      for (final PremiumBenefit benefit in PremiumLimits.benefits) {
        expect(forbidden, isNot(contains(benefit.id)));
      }
    });
  });
}
