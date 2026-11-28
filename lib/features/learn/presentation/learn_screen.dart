import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/phase_screen.dart';
import '../../../l10n/generated/app_localizations.dart';

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return PhaseScreen(
      title: l10n.navLearn,
      phase: 5,
      bullets: <String>[l10n.phaseLearnBody1, l10n.phaseLearnBody2, l10n.phaseLearnBody3],
    );
  }
}
