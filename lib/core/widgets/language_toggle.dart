import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_spacing.dart';
import '../../features/settings/locale_provider.dart';
import '../providers/app_providers.dart';

/// Telugu / English switch. Works before sign-in too (writes to local prefs
/// only), which matters because the consent notice must be readable in the
/// parent's language *before* they agree to anything.
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key, this.onChanged});

  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String effective =
        ref.watch(localeProvider)?.languageCode ?? Localizations.localeOf(context).languageCode;

    void select(String code) {
      if (code == effective) return;
      ref.read(localeProvider.notifier).setLanguage(code);
      unawaited(ref.read(prefsServiceProvider).setLanguageCode(code));
      onChanged?.call(code);
    }

    return Wrap(
      spacing: AppSpacing.xs,
      children: <Widget>[
        ChoiceChip(
          label: const Text('తెలుగు'),
          selected: effective == 'te',
          onSelected: (_) => select('te'),
        ),
        ChoiceChip(
          label: const Text('English'),
          selected: effective == 'en',
          onSelected: (_) => select('en'),
        ),
      ],
    );
  }
}
