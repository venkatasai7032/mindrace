import '../../../core/config/app_config.dart';

/// The writable half of `parents/{uid}/children/{childId}`.
///
/// `ChildProfile` (Phase 1) is the *read* model used by the UI. This is the
/// model the rewards engine hands back to Firestore: only the fields the engine
/// is allowed to touch, frozen in one object so a transaction can never
/// half-update a child.
///
/// Pure Dart — no Firebase import — so points maths is unit-testable.
class ChildProgress {
  const ChildProgress({
    required this.xp,
    required this.coins,
    required this.streakCurrent,
    required this.streakLongest,
    required this.lastLapDateKey,
    this.passes = 0,
    this.lapCount = 0,
    this.quizzesCompleted = 0,
    this.gamesPlayed = 0,
    this.lastActiveDateKey,
  });

  final int xp;
  final int coins;
  final int streakCurrent;
  final int streakLongest;

  /// The lap day the current streak ends on (`null` before the first lap).
  final String? lastLapDateKey;

  /// Pit Stop Passes held. Phase 6 spends them; Phase 2 only preserves them.
  final int passes;

  final int lapCount;
  final int quizzesCompleted;
  final int gamesPlayed;
  final String? lastActiveDateKey;

  /// Level is always derived, never stored independently — that is what keeps
  /// "levels are never lost" true even if a document is edited by hand.
  int get level => AppConfig.levelForXp(xp);

  factory ChildProgress.empty() => const ChildProgress(
        xp: 0,
        coins: 0,
        streakCurrent: 0,
        streakLongest: 0,
        lastLapDateKey: null,
      );

  factory ChildProgress.fromMap(Map<String, dynamic> data) {
    final Map<String, dynamic> streak = _asMap(data['streak']);
    final Map<String, dynamic> stats = _asMap(data['stats']);

    return ChildProgress(
      xp: _asInt(data['xp']),
      coins: _asInt(data['coins']),
      streakCurrent: _asInt(streak['current']),
      streakLongest: _asInt(streak['longest']),
      lastLapDateKey: _asNullableString(streak['lastLapDateKey']),
      passes: _asInt(streak['passes']),
      lapCount: _asInt(stats['laps']),
      quizzesCompleted: _asInt(stats['quizzesCompleted']),
      gamesPlayed: _asInt(stats['gamesPlayed']),
      lastActiveDateKey: _asNullableString(data['lastActiveDateKey']),
    );
  }

  /// Firestore-shaped map. The repository adds `updatedAt`.
  ///
  /// Note: the `streak` and `stats` maps are written whole, so every key that
  /// lives there must be listed here — otherwise a later phase's field would be
  /// silently erased by an update. (Today: current, longest, lastLapDateKey,
  /// passes · laps, quizzesCompleted, gamesPlayed.)
  Map<String, dynamic> toMap() => <String, dynamic>{
        'xp': xp,
        'coins': coins,
        'level': level,
        'streak': <String, dynamic>{
          'current': streakCurrent,
          'longest': streakLongest,
          'lastLapDateKey': lastLapDateKey,
          'passes': passes,
        },
        'stats': <String, dynamic>{
          'laps': lapCount,
          'quizzesCompleted': quizzesCompleted,
          'gamesPlayed': gamesPlayed,
        },
        if (lastActiveDateKey != null) 'lastActiveDateKey': lastActiveDateKey,
      };

  ChildProgress adding({int xp = 0, int coins = 0}) => _copyWith(
        xp: this.xp + xp,
        coins: this.coins + coins,
      );

  ChildProgress withStreak({
    required int current,
    required int longest,
    required String? lastLapDateKey,
    int? passes,
  }) =>
      _copyWith(
        streakCurrent: current,
        streakLongest: longest,
        lastLapDateKey: lastLapDateKey,
        passes: passes ?? this.passes,
      );

  /// Pit Stop Passes held (Phase 6 shop / streak freeze).
  ChildProgress withPasses(int passes) => _copyWith(passes: passes);

  ChildProgress withLapCounted() => _copyWith(lapCount: lapCount + 1);

  /// One finished game session (Phase 4), paid or practice.
  ChildProgress withGamePlayed() => _copyWith(gamesPlayed: gamesPlayed + 1);

  /// One rewarded quiz ladder finished (Phase 3). Called once per lap day,
  /// guarded by `laps.{...}.quiz.settled`.
  ChildProgress withQuizCompleted() =>
      _copyWith(quizzesCompleted: quizzesCompleted + 1);

  ChildProgress withLastActive(String dateKey) => _copyWith(lastActiveDateKey: dateKey);

  ChildProgress _copyWith({
    int? xp,
    int? coins,
    int? streakCurrent,
    int? streakLongest,
    String? lastLapDateKey,
    int? lapCount,
    int? quizzesCompleted,
    int? gamesPlayed,
    int? passes,
    String? lastActiveDateKey,
  }) =>
      ChildProgress(
        xp: xp ?? this.xp,
        coins: coins ?? this.coins,
        streakCurrent: streakCurrent ?? this.streakCurrent,
        streakLongest: streakLongest ?? this.streakLongest,
        lastLapDateKey: lastLapDateKey ?? this.lastLapDateKey,
        passes: passes ?? this.passes,
        lapCount: lapCount ?? this.lapCount,
        quizzesCompleted: quizzesCompleted ?? this.quizzesCompleted,
        gamesPlayed: gamesPlayed ?? this.gamesPlayed,
        lastActiveDateKey: lastActiveDateKey ?? this.lastActiveDateKey,
      );

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static int _asInt(dynamic value, [int fallback = 0]) =>
      value is num ? value.toInt() : fallback;

  static String? _asNullableString(dynamic value) => value is String ? value : null;
}
