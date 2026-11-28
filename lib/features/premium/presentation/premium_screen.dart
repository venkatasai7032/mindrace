import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/parent_gate.dart';
import '../domain/premium_plan.dart';
import '../domain/premium_status.dart';
import 'premium_providers.dart';

/// The paywall. Reached **only** through the parent PIN (see [openPremium]).
///
/// Three product rules are visible in this file:
/// * prices come from Play when Play answers, and from `AppConfig` only as a
///   fallback — we never invent a price;
/// * there is no coin pack, no loot box and no "best value!" countdown: the only
///   thing for sale is a calm subscription;
/// * cancelling is described in the same breath as subscribing, because a
///   parent who cannot find the exit does not renew.
class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  Map<String, String> _prices = const <String, String>{};
  bool _busy = false;
  String? _noticeKey;

  @override
  void initState() {
    super.initState();
    _loadPrices();
  }

  Future<void> _loadPrices() async {
    if (!AppConfig.premiumEnabled) return;
    final PremiumController controller = ref.read(premiumStatusProvider.notifier);
    final Map<String, String> prices = await controller.prices();
    if (!mounted) return;
    setState(() => _prices = prices);
  }

  String _priceFor(PremiumPlan plan) => _prices[plan.productId] ?? plan.priceLabel;

  Future<void> _buy(PremiumPlan plan) async {
    if (!AppConfig.premiumEnabled || _busy) return;
    setState(() {
      _busy = true;
      _noticeKey = null;
    });
    final String? failure = await ref.read(premiumStatusProvider.notifier).purchase(plan);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _noticeKey = failure;
    });
  }

  Future<void> _restore() async {
    if (!AppConfig.premiumEnabled || _busy) return;
    setState(() {
      _busy = true;
      _noticeKey = null;
    });
    final bool restored =
        await ref.read(premiumStatusProvider.notifier).reload();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _noticeKey = restored ? null : 'restore-empty';
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final PremiumStatus status = ref.watch(premiumStatusProvider);
    final bool active = ref.watch(premiumActiveProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.premiumTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Text(l10n.premiumSubtitle, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            if (!AppConfig.premiumEnabled) ...<Widget>[
              AppCard(
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                child: Text(l10n.premiumComingSoon, style: theme.textTheme.bodyMedium),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (active && AppConfig.premiumEnabled)
              AppCard(
                child: Row(
                  children: <Widget>[
                    Icon(Icons.verified, color: theme.colorScheme.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        status.expiresAt == null
                            ? l10n.premiumActiveNoDate
                            : l10n.premiumActiveUntil(_formatDate(status.expiresAt!)),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            SectionHeader(title: l10n.premiumBenefitsTitle),
            AppCard(
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Spacer(),
                      SizedBox(
                        width: 96,
                        child: Text(
                          l10n.premiumColumnFree,
                          style: theme.textTheme.labelMedium,
                          textAlign: TextAlign.end,
                        ),
                      ),
                      SizedBox(
                        width: 96,
                        child: Text(
                          l10n.premiumColumnPremium,
                          style: theme.textTheme.labelMedium,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  _BenefitRow(
                    label: l10n.premiumBenefitChildren,
                    free: '${AppConfig.freeChildLimit}',
                    premium: '${AppConfig.premiumChildLimit}',
                  ),
                  _BenefitRow(
                    label: l10n.premiumBenefitCards,
                    free: '${AppConfig.freeNewCardsPerDay}',
                    premium: '${AppConfig.premiumNewCardsPerDay}',
                  ),
                  _BenefitRow(
                    label: l10n.premiumBenefitReport,
                    free: l10n.premiumReportBasic,
                    premium: l10n.premiumReportFull,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final PremiumPlan plan in PremiumPlan.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _PlanCard(
                  plan: plan,
                  priceLabel: _priceFor(plan),
                  enabled: AppConfig.premiumEnabled && !_busy && !active,
                  l10n: l10n,
                  onBuy: () => _buy(plan),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (_noticeKey != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  _notice(_noticeKey!, l10n),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ),
            if (AppConfig.premiumEnabled)
              AppButton(
                label: l10n.premiumRestore,
                variant: AppButtonVariant.secondary,
                onPressed: _busy ? null : _restore,
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.premiumManage, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.premiumPinNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.premiumNoCoinSales, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  String _notice(String key, AppLocalizations l10n) {
    return switch (key) {
      'restore-empty' => l10n.premiumRestoreNone,
      'store-unavailable' || 'premium-disabled' => l10n.premiumStoreUnavailable,
      'product-unavailable' || 'already-owned' => l10n.premiumProductUnavailable,
      'pending' => l10n.premiumPurchasePending,
      _ => l10n.premiumPurchaseFailed,
    };
  }

  /// `28 Nov 2026` — deliberately not localised by hand: `DateTime.toLocal()`
  /// plus a day-month-year order reads correctly in both our languages.
  static String _formatDate(DateTime date) {
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final DateTime local = date.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.priceLabel,
    required this.enabled,
    required this.l10n,
    required this.onBuy,
  });

  final PremiumPlan plan;
  final String priceLabel;
  final bool enabled;
  final AppLocalizations l10n;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool yearly = plan == PremiumPlan.yearly;

    return AppCard(
      borderColor: yearly ? theme.colorScheme.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                yearly ? l10n.premiumYearly : l10n.premiumMonthly,
                style: theme.textTheme.titleMedium,
              ),
              const Spacer(),
              Text(priceLabel, style: theme.textTheme.titleMedium),
            ],
          ),
          if (yearly) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.premiumPricePerMonth('₹${plan.rupeesPerMonth}'),
              style: theme.textTheme.bodySmall,
            ),
            Text(
              l10n.premiumYearlySaving(plan.yearlySavingPercent),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.primary),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.premiumTrial(AppConfig.premiumTrialDays, priceLabel),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.premiumSubscribe,
            onPressed: enabled ? onBuy : null,
          ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.label, required this.free, required this.premium});

  final String label;
  final String free;
  final String premium;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          SizedBox(
            width: 96,
            child: Text(free, style: theme.textTheme.bodyMedium, textAlign: TextAlign.end),
          ),
          SizedBox(
            width: 96,
            child: Text(premium,
                style: theme.textTheme.bodyMedium, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

/// Parent-gated entry point. A child tapping the tile gets a PIN prompt, and the
/// PIN is the only thing between them and the store — which is why the tile is
/// never shown inside a child's flow.
Future<void> openPremium(BuildContext context) async {
  final bool ok = await showParentGate(context);
  if (!context.mounted || !ok) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
  );
}
