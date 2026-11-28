import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'content_source.dart';

/// Loads one content file: the bundled copy first, a remote copy only if it
/// exists **and** parses.
///
/// ```dart
/// final QuizBank bank = await const ContentLoader(fileName: 'questions.json')
///     .loadValidated<QuizBank>(QuizBank.fromJsonString);
/// ```
///
/// The order matters. A child with one bar of signal must get the same daily
/// tasks and the same quiz ladder as a child on wifi, so the bundled content is
/// parsed first and kept as the fallback object. A remote payload that fails
/// validation is silently discarded — the app never shows a broken deck because
/// a CDN file was half-updated.
class ContentLoader {
  const ContentLoader({required this.fileName, this.remote, AssetBundle? bundle})
      : _bundle = bundle;

  /// e.g. `questions.json`
  final String fileName;

  /// `null` → offline only (the default until a hosting URL is configured).
  final ContentSource? remote;

  final AssetBundle? _bundle;

  static const String assetFolder = 'assets/content';

  String get assetPath => '$assetFolder/$fileName';

  Future<T> loadValidated<T>(T Function(String) parse) async {
    final AssetBundle bundle = _bundle ?? rootBundle;
    final String local = await bundle.loadString(assetPath);
    final T fallback = parse(local);

    final ContentSource? source = remote;
    if (source == null) return fallback;

    try {
      final String? fresh = await source.fetch(fileName);
      if (fresh == null) return fallback;
      return parse(fresh);
    } catch (_) {
      // Network error or invalid remote content: the bundled copy already
      // parsed, so the child never sees a failure here.
      return fallback;
    }
  }
}
