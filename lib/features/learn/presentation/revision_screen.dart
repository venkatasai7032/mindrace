import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/analytics/analytics_event.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/flash_card.dart';
import '../domain/srs_review.dart';
import '../domain/study_queue.dart';
import 'learn_providers.dart';

/// The revision session: one card at a time, flipped by the child, then rated
/// **Again / Good / Easy** — the rating is what drives the next due date.
///
/// The queue is captured once when the screen opens. Watching it live would
/// reshuffle the deck under the child's finger every time a review is saved.
class RevisionScreen extends ConsumerStatefulWidget {
  const RevisionScreen({super.key});

  @override
  ConsumerState<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends ConsumerState<RevisionScreen> {
  late List<FlashCard> _cards;
  int _index = 0;
  bool _revealed = false;
  bool _finished = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final StudyQueue queue = ref.read(studyQueueProvider);
    _cards = List<FlashCard>.of(queue.cards);
    _finished = _cards.isEmpty;
  }

  FlashCard? get _current => _index < _cards.length ? _cards[_index] : null;

  Future<void> _rate(SrsRating rating) async {
    final FlashCard? card = _current;
    if (card == null || _saving) return;

    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);

    try {
      await ref.read(rateCardProvider)(card, rating);
      ref.read(analyticsProvider).log(
            AnalyticsRecord.of(
              AnalyticsEvent.cardReviewed,
              <String, Object>{'rating': rating.name},
            ),
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _revealed = false;
        _index += 1;
        if (_index >= _cards.length) {
          _finished = true;
          ref.read(analyticsProvider).log(
                AnalyticsRecord.of(
                  AnalyticsEvent.revisionCompleted,
                  <String, Object>{'cards': _cards.length},
                ),
              );
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(l10n.failureText(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String languageCode = Localizations.localeOf(context).languageCode;
    final FlashCard? card = _current;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.learnRevisionTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            if (_finished)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('🎉', style: TextStyle(fontSize: 36)),
                    const SizedBox(height: AppSpacing.sm),
                    Text(l10n.revisionDoneTitle, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(l10n.revisionDoneBody, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: l10n.revisionFinish,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              )
            else if (card != null) ...<Widget>[
              Text(
                l10n.revisionProgress(_index + 1, _cards.length),
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: LinearProgressIndicator(
                  value: _cards.isEmpty ? 0 : (_index + 1) / _cards.length,
                  minHeight: 8,
                  backgroundColor: theme.dividerColor,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      card.subject.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.secondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      card.front(languageCode),
                      style: theme.textTheme.titleLarge,
                    ),
                    if (_revealed) ...<Widget>[
                      const Divider(height: AppSpacing.lg),
                      Text(
                        card.back(languageCode),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.successText,
                        ),
                      ),
                    ] else ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        l10n.revisionFlipHint,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (!_revealed)
                AppButton(
                  label: l10n.revisionShowAnswer,
                  icon: Icons.flip,
                  onPressed: () => setState(() => _revealed = true),
                )
              else ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppButton(
                        label: l10n.revisionAgain,
                        variant: AppButtonVariant.secondary,
                        onPressed: _saving ? null : () => _rate(SrsRating.again),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppButton(
                        label: l10n.revisionGood,
                        onPressed: _saving ? null : () => _rate(SrsRating.good),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppButton(
                        label: l10n.revisionEasy,
                        variant: AppButtonVariant.secondary,
                        onPressed: _saving ? null : () => _rate(SrsRating.easy),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
