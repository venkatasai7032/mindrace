import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../../core/config/app_config.dart';

/// One daily habit, in both languages.
///
/// Content lives in `assets/content/daily_tasks.json` (not in the ARB files)
/// because it is **content, not UI chrome**: Phase 8 publishes the same JSON to
/// Firebase Hosting so tasks can be edited without an app release, and a
/// reviewer can read one file to check all ten.
class DailyTask {
  const DailyTask({
    required this.id,
    required this.emoji,
    required this.titleEn,
    required this.whyEn,
    required this.titleTe,
    required this.whyTe,
  });

  final String id;
  final String emoji;
  final String titleEn;
  final String whyEn;
  final String titleTe;
  final String whyTe;

  /// Falls back to English for any language we do not have copy for yet.
  String title(String languageCode) => languageCode == 'te' ? titleTe : titleEn;

  String why(String languageCode) => languageCode == 'te' ? whyTe : whyEn;

  factory DailyTask.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> en = _asMap(json['en']);
    final Map<String, dynamic> te = _asMap(json['te']);
    final String id = _asString(json['id']);
    if (id.isEmpty) {
      throw const FormatException('daily_tasks.json: a task is missing "id"');
    }
    return DailyTask(
      id: id,
      emoji: _asString(json['emoji']),
      titleEn: _asString(en['title']),
      whyEn: _asString(en['why']),
      titleTe: _asString(te['title']),
      whyTe: _asString(te['why']),
    );
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static String _asString(dynamic value) => value is String ? value : '';
}

/// The habit pool + a deterministic picker.
///
/// "Deterministic" matters: the same child on the same day must get the same
/// three tasks on every device and after a reinstall — no server round-trip,
/// no `Random()` that reshuffles on every build.
class DailyTaskCatalog {
  const DailyTaskCatalog(this.tasks);

  /// Bundled copy. Phase 8 downloads the newer one from the CDN and falls back
  /// to this if the network is down (content must never block a lap).
  static const String assetPath = 'assets/content/daily_tasks.json';

  final List<DailyTask> tasks;

  static Future<DailyTaskCatalog> load({AssetBundle? bundle}) async {
    final AssetBundle source = bundle ?? rootBundle;
    final String raw = await source.loadString(assetPath);
    return fromJsonString(raw);
  }

  static DailyTaskCatalog fromJsonString(String source) {
    final Object? decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('daily_tasks.json: root must be a JSON object');
    }
    final Object? rawTasks = decoded['tasks'];
    if (rawTasks is! List<dynamic>) {
      throw const FormatException('daily_tasks.json: "tasks" must be a list');
    }

    final List<DailyTask> parsed = <DailyTask>[];
    for (final Object? item in rawTasks) {
      if (item is Map<String, dynamic>) parsed.add(DailyTask.fromJson(item));
    }
    if (parsed.length < AppConfig.dailyTaskCount) {
      throw FormatException(
        'daily_tasks.json: need at least ${AppConfig.dailyTaskCount} tasks, '
        'found ${parsed.length}',
      );
    }
    return DailyTaskCatalog(List<DailyTask>.unmodifiable(parsed));
  }

  /// Today's tasks for one child. Same `childId + dateKey` → same three tasks,
  /// forever, on any device. Sorting by id first makes the result independent
  /// of the order tasks happen to sit in the JSON file.
  List<DailyTask> pick({
    required String childId,
    required String dateKey,
    int count = AppConfig.dailyTaskCount,
  }) {
    final List<DailyTask> pool = List<DailyTask>.of(tasks)
      ..sort((DailyTask a, DailyTask b) => a.id.compareTo(b.id));

    final _XorShift rng = _XorShift(_fnv1a('$childId|$dateKey'));
    for (int i = pool.length - 1; i > 0; i--) {
      final int j = rng.nextInt(i + 1);
      final DailyTask swap = pool[i];
      pool[i] = pool[j];
      pool[j] = swap;
    }

    final int take = count > pool.length ? pool.length : count;
    return List<DailyTask>.unmodifiable(pool.take(take));
  }

  /// Stable 32-bit FNV-1a. Written out instead of using `String.hashCode`
  /// because `hashCode` is explicitly allowed to change between Dart versions —
  /// that would silently reshuffle every child's tasks after an SDK upgrade.
  static int _fnv1a(String value) {
    int hash = 0x811C9DC5;
    for (final int unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}

/// Tiny 32-bit xorshift PRNG: deterministic across platforms and Dart versions,
/// unlike `dart:math`'s `Random`, whose algorithm is deliberately unspecified.
class _XorShift {
  _XorShift(int seed) : _state = seed == 0 ? 0x9E3779B9 : seed & 0xFFFFFFFF;

  int _state;

  int nextInt(int max) {
    _state ^= (_state << 13) & 0xFFFFFFFF;
    _state ^= _state >> 17;
    _state ^= (_state << 5) & 0xFFFFFFFF;
    _state &= 0xFFFFFFFF;
    return _state % max;
  }
}
