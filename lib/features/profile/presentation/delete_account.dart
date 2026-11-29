import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/failure_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/app_session.dart';
import '../../auth/domain/child_profile.dart';
import '../../auth/presentation/parent_gate.dart';
import '../../auth/presentation/session_provider.dart';
import '../data/account_deletion.dart';

/// Dismiss the progress sheet, but only if it is still in the stack.
///
/// `Navigator.pop()` assumes the sheet is the current route — it is not, during
/// a delete (see [runDeleteAccountFlow]), and after a router rebuild it may not
/// be in the stack at all. Checking `isActive` first means a stale call is a
/// no-op instead of popping somebody else's screen.
void _popSheet(NavigatorState navigator, Route<void> sheetRoute) {
  if (sheetRoute.isActive) navigator.removeRoute(sheetRoute);
}

/// Ask once, plainly, then do it.
///
/// Returns true when the account was deleted (the caller should not keep
/// navigating — the session is gone anyway).
Future<bool> runDeleteAccountFlow(BuildContext context, WidgetRef ref) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final List<ChildProfile> children =
      ref.read(childrenProvider).value ?? const <ChildProfile>[];

  final bool? sure = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(l10n.deleteAccountTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l10n.deleteAccountBody),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.deleteAccountKept,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.deleteAccountCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          child: Text(l10n.deleteAccountConfirm),
        ),
      ],
    ),
  );

  if (sure != true || !context.mounted) return false;

  // A non-dismissible sheet: closing it mid-delete would leave a half-deleted
  // family, which is worse than waiting ten seconds.
  //
  // The route and its navigator are captured on purpose, so every pop below
  // targets *this* sheet instead of whatever route happens to be on top. Once
  // the account is gone and the caller navigates to `/welcome`, a late pop must
  // never land on the welcome screen.
  //
  // The `showDialog` future is deliberately not awaited: awaiting it would block
  // this function until the sheet closed — and this function is what closes it.
  // The sheet cannot outlive this route, and deleting the account also signs the
  // parent out and rebuilds the router, so that future may never complete at
  // all. That is what makes the un-awaited call safe.
  final BuildContext sheetContext = context;
  final Route<void> sheetRoute = DialogRoute<void>(
    context: sheetContext,
    barrierDismissible: false,
    builder: (BuildContext progressContext) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: <Widget>[
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(l10n.deleteAccountWorking)),
          ],
        ),
      ),
    ),
  );
  final NavigatorState sheetNavigator = Navigator.of(sheetContext);
  // `.ignore()` is the explicit fire-and-forget marker: the sheet's own future
  // completes when it is popped, so there is nothing here to wait for.
  sheetNavigator.push<void>(sheetRoute).ignore();

  // The session provider signs the user out; capture the ids before that happens.
  final AppSession? session = ref.read(sessionProvider).value;
  final String parentUid = session?.user?.uid ?? '';
  final List<String> childIds = <String>[
    for (final ChildProfile child in children) child.childId,
  ];

  try {
    // A self-serve learner has no parent document and no children, so the parent
    // walk would delete nothing and leave the learner's data behind. The delete
    // path must match the account shape or the "delete everything" promise is
    // false for the one user who has no adult to ask.
    if (children.isEmpty && AppConfig.selfServeLearnerEnabled) {
      await AccountDeletion().deleteLearner();
    } else {
      await AccountDeletion().deleteEverything(
        parentUid: parentUid,
        childIds: childIds,
      );
    }
    _popSheet(sheetNavigator, sheetRoute);
    if (context.mounted) context.go('/welcome');
    return true;
  } on AppFailure catch (failure) {
    _popSheet(sheetNavigator, sheetRoute);
    if (!context.mounted) return false;
    final bool signInAgain = failure.debugCode == 'requires-recent-login';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          signInAgain
              ? l10n.deleteAccountSignInAgain
              : l10n.failureText(failure),
        ),
      ),
    );
    return false;
  } catch (_) {
    _popSheet(sheetNavigator, sheetRoute);
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.deleteAccountFailed)),
    );
    return false;
  }
}

/// A red row for the settings card.
class DeleteAccountTile extends ConsumerWidget {
  const DeleteAccountTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme colors = Theme.of(context).colorScheme;

    return ListTile(
      leading: Icon(Icons.delete_forever_outlined, color: colors.error),
      title: Text(
        l10n.settingsDeleteAccount,
        style: TextStyle(color: colors.error),
      ),
      // The PIN first: a child tapping around must never reach this row.
      onTap: () async {
        final bool ok = await showParentGate(context);
        if (!context.mounted || !ok) return;
        await runDeleteAccountFlow(context, ref);
      },
    );
  }
}
