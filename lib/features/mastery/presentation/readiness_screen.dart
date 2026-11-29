import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../goal/presentation/goal_plan_providers.dart';
import '../domain/mastery.dart';
import 'mastery_providers.dart';

/// Goal readiness for a parent (docs/V2-JOURNEYS.md §3.5).
///
/// Three rules, all visible on THIS screen, never behind a tap:
///   1. the number says "practice readiness", never "chance", "rank" or "score";
///   2. the coverage is shown next to it, because 62% over 20% of the syllabus is
///      a different sentence from 62% over 90%;
///   3. the disclaimer sits with the number, not in a settings page.
///
/// A readiness figure is only produced from measured topics, and while nothing
/// is measured the screen says so instead of printing a confident 0%.
class ReadinessScreen extends ConsumerWidget {
  const ReadinessScreen({super.key});

  static const String routeName = 'readiness';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Readiness> asyncReadiness = ref.watch(readinessProvider);
    final AsyncValue<List<WeakTopic>> asyncWeak = ref.watch(weakTopicsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.readinessTitle)),
      body: SafeArea(
        child: asyncReadiness.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stack) =>
              Center(child: Text(l10n.goalLoadFailed)),
          data: (Readiness readiness) => ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: <Widget>[
              // ------------------------------------------------ the number
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (!readiness.isMeasured)
                      Text(
                        l10n.readinessNotMeasured,
                        style: theme.textTheme.bodyLarge,
                      )
                    else ...<Widget>[
                      Text(
                        l10n.readinessLabel(readiness.percent),
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.readinessCoverage(
                          readiness.coveragePercent,
                          readiness.answeredQuestions,
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    // The disclaimer lives on this card, always — not behind a
                    // tooltip and not only in the store listing.
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Text(
                        l10n.readinessDisclaimer,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // ------------------------------------------------ weak topics
              SectionHeader(title: l10n.readinessWeakTopics),
              const SizedBox(height: AppSpacing.sm),
              asyncWeak.when(
                loading: () => const SizedBox.shrink(),
                error: (Object error, StackTrace stack) =>
                    const SizedBox.shrink(),
                data: (List<WeakTopic> weak) {
                  if (weak.isEmpty) {
                    return Text(
                      l10n.readinessNoWeakTopics,
                      style: theme.textTheme.bodyMedium,
                    );
                  }
                  return Column(
                    children: <Widget>[
                      for (final WeakTopic topic in weak) ...<Widget>[
                        AppCard(
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  topic.topicId,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              Text(
                                l10n.readinessTopicAccuracy(
                                  topic.accuracyPercent,
                                  topic.attempts,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.steel,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
