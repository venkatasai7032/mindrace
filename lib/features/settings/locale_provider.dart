import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';

/// `null` = follow the device language. An explicit choice is stored on-device
/// and mirrored into the parent document so it survives a reinstall.
final NotifierProvider<LocaleNotifier, Locale?> localeProvider =
    NotifierProvider<LocaleNotifier, Locale?>(LocaleNotifier.new);

class LocaleNotifier extends Notifier<Locale?> {
  @override
  Locale? build() {
    final String? code = ref.watch(prefsServiceProvider).languageCode;
    if (code == null) return null;
    return Locale(code);
  }

  void setLanguage(String code) {
    state = Locale(code);
  }
}
