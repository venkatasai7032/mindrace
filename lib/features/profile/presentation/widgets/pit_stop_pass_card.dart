import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/analytics/analytics_event.dart';
import '../../../../core/analytics/analytics_providers.dart';
import '../../../../core/utils/failure_text.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../lap/data/lap_repository.dart';
import '../../../progress/domain/pit_stop_pass.dart';
import '../../../progress/presentation/progress_providers.dart';

/// The only functional coin sink: a Pit Stop Pass freezes a one-day gap in the
/// streak. Bought with coins the child actually earned, max two held.
class PitStopPassCard extends ConsumerStatefulWidget {
  const PitStopPassCard({
    super.key,
    required this.l10n,
    required this.held,
    required this.coins,
  });

  final AppLocalizations l10n;
  final int held;
  final int coins;

  @override
  ConsumerState<PitStopPassCard> createState() => _PitStopPassCardState();
}

class _PitStopPassCardState extends ConsumerState<PitStopPassCard> {
  bool _busy = false;

  Future<void> _buy() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final PassPurchase purchase = await ref.read(buyPassProvider)();
      final bool bought = purchase.bought;
      if (bought) {
        ref.read(analyticsProvider).log(
              AnalyticsRecord.of(
                AnalyticsEvent.passPurchased,
                <String, Object>{'held': purchase.child.passes},
              ),
            );
      }
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(bought ? l10n.passBought : l10n.passNotEnough),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(l10n.failureText(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    final ThemeData theme = Theme.of(context);
    final bool canBuy = PitStopPass.canBuy(
      coins: widget.coins,
      held: widget.held,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.local_gas_station_outlined,
                  color: AppColors.secondary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.passTitle, style: theme.textTheme.titleMedium),
              ),
              Text(
                l10n.passHeld(widget.held),
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.passWhatItDoes, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: canBuy ? l10n.passBuy : l10n.passNotEnough,
            variant: AppButtonVariant.secondary,
            isLoading: _busy,
            onPressed: canBuy ? _buy : null,
          ),
        ],
      ),
    );
  }
}
