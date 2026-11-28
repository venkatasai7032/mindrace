import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Neutral audience gate (Google Play Families): the child path is not a dead
/// end and the screen does not hint at which answer unlocks the app.
class AudienceGateScreen extends ConsumerWidget {
  const AudienceGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    Future<void> showStudentHelp() async {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (BuildContext sheetContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('👨‍👩‍👧', style: theme.textTheme.displayMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l10n.audienceStudentHelp, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(l10n.audienceGotIt),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.audienceTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xl),
              AppCard(
                onTap: () => context.go('/sign-up'),
                child: Row(
                  children: <Widget>[
                    const Text('👩‍👦', style: TextStyle(fontSize: 36)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(l10n.audienceParent, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            l10n.audienceParentSub,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                onTap: showStudentHelp,
                child: Row(
                  children: <Widget>[
                    const Text('🧑‍🎓', style: TextStyle(fontSize: 36)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(l10n.audienceStudent, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            l10n.audienceStudentSub,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
