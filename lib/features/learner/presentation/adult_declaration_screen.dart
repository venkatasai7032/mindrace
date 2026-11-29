import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/services/prefs_service.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../l10n/generated/app_localizations.dart';

/// The 18+ self-serve declaration (docs/V2-JOURNEYS.md §3.1, shape B).
///
/// SHIPPED BUT OFF. [AppConfig.selfServeLearnerEnabled] is hard-coded `false`
/// until the Play review for the `goals` listing and the legal read of the
/// no-parent consent path are done. With the flag off this screen renders the
/// "not available" state and never writes anything, so an accidental deep link
/// cannot create an adult account in the Kids build.
///
/// What it is NOT: an age *check*. There is no ID, no document, no vendor. It is a
/// declaration we record (date + version), and the store listing for this flavor
/// is rated for adults on that basis. Pretending otherwise in copy would be the
/// kind of claim this project bans.
class AdultDeclarationScreen extends ConsumerStatefulWidget {
  const AdultDeclarationScreen({super.key});

  static const String routeName = '/start';

  @override
  ConsumerState<AdultDeclarationScreen> createState() =>
      _AdultDeclarationScreenState();
}

class _AdultDeclarationScreenState extends ConsumerState<AdultDeclarationScreen> {
  bool _declared = false;
  bool _busy = false;

  Future<void> _continue() async {
    setState(() => _busy = true);
    // Recorded locally with the date and the copy version, so the record says
    // exactly what was agreed to and when. No Firestore write: the learners
    // collection does not exist in this build (rules unchanged).
    final PrefsService prefs = ref.read(prefsServiceProvider);
    await prefs.setAdultDeclaration(declarationVersion);
    if (!mounted) return;
    setState(() => _busy = false);
    context.go(routeGoal);
  }

  /// Bump when the wording below changes; the stored value is the version the
  /// learner actually saw.
  static const String declarationVersion = 'adult-declaration-v1';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    if (!AppConfig.selfServeLearnerEnabled) {
      // The honest disabled state. Not a teaser, not a "coming soon" countdown.
      return Scaffold(
        appBar: AppBar(title: Text(l10n.adultTitle)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: Text(l10n.adultDisabled, style: theme.textTheme.bodyLarge),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adultTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Text(l10n.adultBody, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.adultDataTitle, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(l10n.adultDataBody, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            CheckboxListTile(
              value: _declared,
              onChanged: (bool? value) =>
                  setState(() => _declared = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.adultDeclare, style: theme.textTheme.bodyMedium),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.adultContinue,
              isLoading: _busy,
              onPressed: _declared && !_busy ? _continue : null,
            ),
          ],
        ),
      ),
    );
  }
}
