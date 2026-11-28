import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/flash_card.dart';
import '../domain/study_queue.dart';
import 'learn_providers.dart';

const String routeRevision = '/learn/revision';

/// The Learn tab: today's spaced-repetition queue plus the three study
/// techniques that do most of the work (spec: "Learn techniques/tips ✅ all").
class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final StudyQueue queue = ref.watch(studyQueueProvider);
    final List<FlashCard> cards = ref.watch(allCardsProvider);
    final int practiceXp = ref.watch(practiceXpTodayProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.learnTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(Icons.style_outlined, color: AppColors.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.learnRevisionTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    queue.isEmpty
                        ? l10n.learnNoCards
                        : l10n.learnRevisionBody(queue.dueCount, queue.newCount),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    l10n.learnPracticeLeft(
                      AppConfig.practiceXpPerDay - practiceXp,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: l10n.learnStartRevision,
                    icon: Icons.play_arrow,
                    onPressed: queue.isEmpty
                        ? null
                        : () => context.push(routeRevision),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (cards.isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.learnSubjectsTitle,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final MapEntry<String, int> entry
                        in _subjectCounts(cards).entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                        child: Row(
                          children: <Widget>[
                            Expanded(child: Text(entry.key)),
                            Text('${entry.value}',
                                style: theme.textTheme.labelLarge),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      l10n.learnDeckSize(cards.length),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            _TechniqueCard(
              number: '1',
              title: l10n.learnTechnique1Title,
              body: l10n.learnTechnique1Body,
            ),
            _TechniqueCard(
              number: '2',
              title: l10n.learnTechnique2Title,
              body: l10n.learnTechnique2Body,
            ),
            _TechniqueCard(
              number: '3',
              title: l10n.learnTechnique3Title,
              body: l10n.learnTechnique3Body,
            ),
          ],
        ),
      ),
    );
  }

  static Map<String, int> _subjectCounts(List<FlashCard> cards) {
    final Map<String, int> counts = <String, int>{};
    for (final FlashCard card in cards) {
      counts[card.subject] = (counts[card.subject] ?? 0) + 1;
    }
    return counts;
  }
}

class _TechniqueCard extends StatelessWidget {
  const _TechniqueCard({
    required this.number,
    required this.title,
    required this.body,
  });

  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.secondary.withValues(alpha: 0.15),
            child: Text(number, style: theme.textTheme.labelMedium),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(body, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
