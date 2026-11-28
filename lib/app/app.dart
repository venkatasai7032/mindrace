import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../features/settings/locale_provider.dart';
import '../l10n/generated/app_localizations.dart';
import 'router.dart';
import 'theme/app_theme.dart';

/// Root widget. Keeps locale, theme and router wiring in one place so screens
/// never think about any of them.
class MindRaceApp extends ConsumerWidget {
  const MindRaceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(routerProvider);
    final Locale? locale = ref.watch(localeProvider);

    final String effectiveLanguage = locale?.languageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final bool telugu = effectiveLanguage == 'te';

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.light(telugu: telugu),
      darkTheme: AppTheme.dark(telugu: telugu),
      // Dark mode is P2 (see docs/04-brand-guide.md). Tokens already exist.
      themeMode: ThemeMode.light,
      builder: (BuildContext context, Widget? child) {
        // Accessibility: allow up to 200% text scale, never beyond (layout
        // breaks and clipped Telugu is worse than a capped scale).
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 2,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
