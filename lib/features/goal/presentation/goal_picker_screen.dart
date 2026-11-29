import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/goal_pack.dart';
import 'goal_providers.dart';

/// Pick a goal (docs/V2-JOURNEYS.md §2.2).
///
/// Only `active` packs are selectable. Everything else is **honestly** labelled
/// "coming soon" with a register-interest action — no fake urgency, no fake
/// countdown, and the count is never a number we would put in a store listing
/// (`goalDemand` is inflatable by design; see docs §3.2).
class GoalPickerScreen extends ConsumerWidget {
  const GoalPickerScreen({super.key});

  static const String routePath = '/goal';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<GoalCatalogue> catalogue = ref.watch(goalCatalogueProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.goalPickerTitle)),
      body: SafeArea(
        child: catalogue.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) => Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ErrorBanner(message: l10n.goalLoadFailed),
          ),
          data: (GoalCatalogue data) {
            final List<GoalSummary> active = data.selectable;
            final List<GoalSummary> soon = data.comingSoon;

            if (active.isEmpty && soon.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                child: Text(l10n.goalNoneAvailable),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: <Widget>[
                Text(
                  l10n.goalPickerSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (active.isNotEmpty) ...<Widget>[
                  SectionHeader(title: l10n.goalPickerTitle),
                  const SizedBox(height: AppSpacing.sm),
                  for (final GoalSummary goal in active) ...<Widget>[
                    _GoalCard(goal: goal, selectable: true),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
                if (soon.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  SectionHeader(title: l10n.goalComingSoon),
                  const SizedBox(height: AppSpacing.sm),
                  for (final GoalSummary goal in soon) ...<Widget>[
                    _GoalCard(goal: goal, selectable: false),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
                const SizedBox(height: AppSpacing.lg),
                // The flavour switch, visible so nobody has to read code to
                // understand why a build has no goals (docs/V2-FLAVORS.md).
                if (!AppConfig.goalPacksEnabled)
                  Text(
                    l10n.goalNoneAvailable,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GoalCard extends ConsumerStatefulWidget {
  const _GoalCard({required this.goal, required this.selectable});

  final GoalSummary goal;
  final bool selectable;

  @override
  ConsumerState<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends ConsumerState<_GoalCard> {
  bool _interestSaved = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String code = Localizations.localeOf(context).languageCode;
    final GoalSummary goal = widget.goal;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(goal.name(code), style: theme.textTheme.titleMedium),
              ),
              if (!widget.selectable)
                Chip(
                  label: Text(l10n.goalComingSoon, style: theme.textTheme.labelSmall),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (goal.blurb(code).isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(goal.blurb(code), style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.goalMinDays(goal.minDays),
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.steel),
          ),
          if (widget.selectable) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.goalSelect,
              onPressed: () {
                // The picker only decides *which* goal; the target date and the
                // plan come next (V2.2). Kept as a callback so the route wiring
                // lives in one place.
                Navigator.of(context).pop(goal.id);
              },
            ),
          ] else ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            if (_interestSaved)
              Text(l10n.goalInterestSaved, style: theme.textTheme.bodySmall)
            else
              AppButton(
                label: l10n.goalRegisterInterest,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  // Local only: the demand counter needs a Firestore write and a
                  // rules block that ships with V2.1's follow-up. Until then the
                  // promise is "we saved your interest", not "we counted you".
                  setState(() => _interestSaved = true);
                },
              ),
          ],
        ],
      ),
    );
  }
}
