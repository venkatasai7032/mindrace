import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/phase_screen.dart';
import '../../../l10n/generated/app_localizations.dart';

class GamesScreen extends ConsumerWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return PhaseScreen(
      title: l10n.navPlay,
      phase: 4,
      bullets: <String>[l10n.phasePlayBody1, l10n.phasePlayBody2, l10n.phasePlayBody3],
    );
  }
}
