import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/session_provider.dart';
import '../../premium/presentation/premium_providers.dart';
import '../../progress/domain/weekly_report.dart';
import '../../progress/presentation/progress_providers.dart';
import '../domain/teacher_class_report.dart';

/// Read-only class report, for the school pilot.
///
/// ⚠️ **Not reachable in a shipping build.** `AppConfig.teacherEnabled` is
/// false, there is no route to this screen, and the only way in is code. The
/// screen exists to make the design concrete (and testable) before the consent
/// flow that legally has to come first: a teacher seeing a child's week is
/// processing that child's data for a second purpose, which needs the parent's
/// explicit permission per child (docs/PHASE11-TEACHER.md §3–§4).
///
/// What it shows is deliberately small: alias, class, and the same week a parent
/// sees. No real names, no parent contact, no message content, no location.
class ClassReportScreen extends ConsumerWidget {
  const ClassReportScreen({super.key, required this.classLevel});

  final int classLevel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    if (!AppConfig.teacherEnabled) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.teacherTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Text(l10n.teacherDisabled, textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final List<ChildProfile> children =
        ref.watch(childrenProvider).value ?? const <ChildProfile>[];
    final List<ChildProfile> inClass =
        children.where((ChildProfile c) => c.classLevel == classLevel).toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.teacherTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Text(l10n.teacherIntro, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            if (inClass.isEmpty)
              AppCard(child: Text(l10n.teacherEmpty))
            else ...<Widget>[
              SectionHeader(title: l10n.teacherClass(classLevel)),
              AppCard(
                child: Column(
                  children: <Widget>[
                    for (final ChildProfile child in inClass)
                      _RosterRow(child: child),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RosterRow extends ConsumerWidget {
  const _RosterRow({required this.child});

  final ChildProfile child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<WeeklyReport> week = ref.watch(weeklyReportProvider(child.childId));
    final bool full = ref.watch(fullWeeklyReportProvider);

    return week.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: LinearProgressIndicator(),
      ),
      error: (Object error, StackTrace _) => ErrorBanner(message: l10n.failureText(error)),
      data: (WeeklyReport report) {
        final TeacherRosterEntry entry = TeacherRosterEntry(
          childId: child.childId,
          alias: child.nickname,
          classLevel: child.classLevel,
          week: report,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.alias,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                l10n.teacherWeekLine(entry.activeDays, entry.laps),
                style: theme.textTheme.bodySmall,
              ),
              if (full && entry.needsAttention) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                Icon(Icons.flag_outlined, size: 16, color: theme.colorScheme.tertiary),
              ],
            ],
          ),
        );
      },
    );
  }
}
