import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import '../../l10n/generated/app_localizations.dart';

/// Shown when a deep link points nowhere. Better than go_router's red error box.
class RouteErrorScreen extends StatelessWidget {
  const RouteErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('🏁', style: TextStyle(fontSize: 56)),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.errRouteNotFound,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(l10n.actionBack),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
