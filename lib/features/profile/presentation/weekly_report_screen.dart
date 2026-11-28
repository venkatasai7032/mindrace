import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/parent_gate.dart';
import '../../auth/presentation/session_provider.dart';
import '../../premium/presentation/premium_providers.dart';
import '../../progress/domain/weekly_report.dart';
import '../../progress/presentation/progress_providers.dart';

/// The parent's week, in one screen.
///
/// Design rules that come from the product, not from taste:
/// * it answers "did my child build the habit?", never "where was my child?";
/// * a missed day is shown plainly, not scolded;
/// * the numbers are the ones the app itself paid out — there is no second
///   source of truth, so a parent cannot be told something the ledger denies.
class WeeklyReportScreen extends ConsumerWidget {
  const WeeklyReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final List<ChildProfile> children =
        ref.watch(childrenProvider).value ?? const <ChildProfile>[];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Text(l10n.reportIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.lg),
            if (children.isEmpty)
              AppCard(child: Text(l10n.reportEmpty))
            else
              for (final ChildProfile child in children)
                _ChildWeekCard(child: child),
          ],
        ),
      ),
    );
  }
}

class _ChildWeekCard extends ConsumerWidget {
  const _ChildWeekCard({required this.child});

  final ChildProfile child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<WeeklyReport> report = ref.watch(weeklyReportProvider(child.childId));

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHeader(title: child.nickname),
          AppCard(
            child: report.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (Object error, StackTrace _) => ErrorBanner(
                message: l10n.failureText(error),
              ),
              data: (WeeklyReport week) => _ReportBody(
                week: week,
                // Free: the habit (laps, streak, XP). Premium: accuracy, games
                // and the best day. Both are read-only, and neither hides a
                // safety control.
                full: ref.watch(fullWeeklyReportProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.week, required this.full});

  final WeeklyReport week;

  /// Premium (or Premium not on sale yet): show the deeper rows.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final int max = week.chartMax;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _Stat(
                label: l10n.reportActiveDays,
                value: '${week.activeDays}/7',
              ),
            ),
            Expanded(
              child: _Stat(
                label: l10n.reportLapsDone,
                value: '${week.lapsCompleted}',
              ),
            ),
            Expanded(
              child: _Stat(label: l10n.reportXp, value: '${week.totalXp}'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // The bars: one per day, height proportional to XP, and a label under
        // each so a quiet week still reads as a week.
        SizedBox(
          height: 96,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final ReportDay day in week.days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Container(
                          height: 12 + (68 * (day.xp / max)),
                          decoration: BoxDecoration(
                            color: day.completed
                                ? colors.primary
                                : day.active
                                    ? colors.primary.withValues(alpha: 0.45)
                                    : colors.outlineVariant,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(day.dayOfMonth, style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (full) ...<Widget>[
          _Row(
            label: l10n.reportQuizAccuracy,
            value: week.quizTotal == 0
                ? l10n.reportNoQuiz
                : '${(week.quizAccuracy * 100).round()}% · '
                    '${week.quizCorrect}/${week.quizTotal}',
          ),
          _Row(label: l10n.reportGames, value: '${week.gamesPlayed}'),
          _Row(label: l10n.reportCoins, value: '${week.totalCoins}'),
          if (week.bestDay != null)
            _Row(
              label: l10n.reportBestDay,
              value: '${week.bestDay!.dateKey} · ${week.bestDay!.xp} XP',
            ),
        ] else
          _Row(label: l10n.reportCoins, value: '${week.totalCoins}'),
        if (week.activeDays == 0) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.reportQuietWeek, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(value, style: theme.textTheme.headlineSmall),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Entry point, behind the PIN: the week is the parent's view, not the child's.
Future<void> openWeeklyReport(BuildContext context) async {
  final bool ok = await showParentGate(context);
  if (!context.mounted || !ok) return;
  // Deliberately fire-and-forget: the screen is a route, so this future only
  // completes when the parent closes it. Awaiting would hold the caller's
  // future open for as long as the report is on screen; `.ignore()` says so in
  // a way the analyzer accepts (and lints like `unawaited_futures` stay quiet).
  Navigator.of(context)
      .push<void>(
        MaterialPageRoute<void>(builder: (_) => const WeeklyReportScreen()),
      )
      .ignore();
}
