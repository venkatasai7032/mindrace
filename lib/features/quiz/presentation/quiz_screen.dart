import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/phase_screen.dart';
import '../../../l10n/generated/app_localizations.dart';

class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return PhaseScreen(
      title: l10n.navRace,
      phase: 3,
      bullets: <String>[l10n.phaseRaceBody1, l10n.phaseRaceBody2, l10n.phaseRaceBody3],
    );
  }
}
