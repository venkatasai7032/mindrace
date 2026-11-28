import '../../../core/config/app_config.dart';

/// Lifecycle of one lap document. `missed` is set by the nightly job in Phase 7;
/// the client never writes it.
enum LapStatus { open, complete }

/// `laps/{childId}_{dateKey}` — one document per child per lap day.
///
/// This is a **read model**: the Track screen renders from it in a single
/// document read. It is written by `LapRepository` inside a Firestore
/// transaction and validated by `firestore.rules`.
///
/// The class is pure Dart (no Firebase import) so the whole economy can be
/// unit-tested without an emulator — `toMap()` returns plain JSON-friendly
/// values and the repository adds the server timestamps.
class LapState {
  const LapState({
    required this.parentUid,
    required this.childId,
    required this.dateKey,
    required this.classLevel,
    required this.medium,
    required this.taskIds,
    required this.completedTaskIds,
    this.quizDone = false,
    this.quizScore = 0,
    this.quizCorrectCount = 0,
    this.quizSettled = false,
    this.gameDone = false,
    this.practiceXp = 0,
    this.gameSessions = 0,
    this.gamePaidKinds = const <String>[],
    this.gameBestScore = 0,
    this.status = LapStatus.open,
    this.bonusAwarded = false,
    this.xpEarned = 0,
    this.coinsEarned = 0,
  });

  final String parentUid;
  final String childId;

  /// `yyyyMMdd` on the 04:00 IST lap clock (see `LapDay`).
  final String dateKey;

  final int classLevel;

  /// `te` | `en` | `bi`
  final String medium;

  /// Today's task ids, fixed when the lap document is created.
  final List<String> taskIds;

  final List<String> completedTaskIds;

  final bool quizDone;

  /// In-ladder points of today's ladder (sum of 10/20/40).
  final int quizScore;

  final int quizCorrectCount;

  /// True once the ladder's rewards have been written — one rewarded ladder a day.
  final bool quizSettled;

  final bool gameDone;

  /// Practice XP earned today from spaced repetition (capped at
  /// `AppConfig.practiceXpPerDay`).
  final int practiceXp;
  final int gameSessions;

  /// Game kinds already paid today (`memory` | `sequence` | `quick_maths`):
  /// `firestore.rules` allows at most two paid kinds per lap day.
  final List<String> gamePaidKinds;

  final int gameBestScore;
  final LapStatus status;

  /// True once the one-time lap bonus has been paid for this day.
  final bool bonusAwarded;

  final int xpEarned;
  final int coinsEarned;

  // ------------------------------------------------------------------ derived

  String get lapId => '${childId}_$dateKey';

  int get tasksDone => completedTaskIds.length;

  int get tasksTotal => taskIds.length;

  bool get tasksComplete => tasksTotal > 0 && tasksDone >= tasksTotal;

  bool get isComplete => status == LapStatus.complete;

  bool hasTask(String taskId) => taskIds.contains(taskId);

  bool isTaskDone(String taskId) => completedTaskIds.contains(taskId);

  /// How many of the lap's components are finished.
  int get componentsDone =>
      (tasksComplete ? 1 : 0) + (quizDone ? 1 : 0) + (gameDone ? 1 : 0);

  /// 0.0–1.0 for the ring on the Track screen.
  ///
  /// Phase 2 laps are finished by tasks alone (`AppConfig.lapRequiresQuizAndGame`
  /// is still false), so the ring tracks tasks. When Phase 3/4 turn the flag on,
  /// the same ring starts counting all three components — no UI change needed.
  double get progress {
    if (AppConfig.lapRequiresQuizAndGame) {
      return componentsDone / 3;
    }
    if (tasksTotal == 0) return 0;
    return tasksDone / tasksTotal;
  }

  // ------------------------------------------------------------------ builders

  /// The lap as it looks *before* any document exists (first open of the day).
  /// Nothing is written until the child actually does something.
  factory LapState.empty({
    required String parentUid,
    required String childId,
    required String dateKey,
    required List<String> taskIds,
    required int classLevel,
    required String medium,
  }) =>
      LapState(
        parentUid: parentUid,
        childId: childId,
        dateKey: dateKey,
        classLevel: classLevel,
        medium: medium,
        taskIds: List<String>.unmodifiable(taskIds),
        completedTaskIds: const <String>[],
      );

  factory LapState.fromMap(Map<String, dynamic> data) {
    final Map<String, dynamic> tasks = _asMap(data['tasks']);
    final Map<String, dynamic> quiz = _asMap(data['quiz']);
    final Map<String, dynamic> game = _asMap(data['game']);
    final String status = _asString(data['status']);

    return LapState(
      parentUid: _asString(data['parentUid']),
      childId: _asString(data['childId']),
      dateKey: _asString(data['dateKey']),
      classLevel: _asInt(data['classLevel'], 6),
      medium: _asString(data['medium']).isEmpty ? 'bi' : _asString(data['medium']),
      taskIds: _asStringList(tasks['ids']),
      completedTaskIds: _asStringList(tasks['completedIds']),
      quizDone:
          _asString(quiz['status']) == 'done' || _asString(quiz['status']) == 'finished',
      quizScore: _asInt(quiz['score']),
      quizCorrectCount: _asInt(quiz['correctCount']),
      quizSettled: _asBool(quiz['settled']),
      gameDone: _asString(game['status']) == 'done',
      practiceXp: _asInt(data['practiceXp']),
      gameSessions: _asInt(game['sessions']),
      gamePaidKinds: _asStringList(game['paidKinds']),
      gameBestScore: _asInt(game['bestScore']),
      status: status == 'complete' ? LapStatus.complete : LapStatus.open,
      bonusAwarded: _asBool(data['bonusAwarded']),
      xpEarned: _asInt(data['xpEarned']),
      coinsEarned: _asInt(data['coinsEarned']),
    );
  }

  /// Firestore-shaped map without timestamps (the repository adds `createdAt`,
  /// `updatedAt` and `completedAt` with `FieldValue.serverTimestamp()`).
  Map<String, dynamic> toMap() => <String, dynamic>{
        'lapId': lapId,
        'parentUid': parentUid,
        'childId': childId,
        'dateKey': dateKey,
        'classLevel': classLevel,
        'medium': medium,
        'tasks': <String, dynamic>{
          'ids': taskIds,
          'completedIds': completedTaskIds,
          'total': taskIds.length,
          'points': completedTaskIds.length * AppConfig.taskXp,
        },
        'quiz': <String, dynamic>{
          'status': quizDone ? 'finished' : 'not_started',
          'score': quizScore,
          'correctCount': quizCorrectCount,
          'settled': quizSettled,
        },
        'practiceXp': practiceXp,
      'game': <String, dynamic>{
          'status': gameDone ? 'done' : 'not_started',
          'sessions': gameSessions,
          'paidKinds': gamePaidKinds,
          'bestScore': gameBestScore,
        },
        'status': isComplete ? 'complete' : 'open',
        'bonusAwarded': bonusAwarded,
        'xpEarned': xpEarned,
        'coinsEarned': coinsEarned,
      };

  LapState copyWith({
    List<String>? completedTaskIds,
    bool? quizDone,
    int? quizScore,
    int? quizCorrectCount,
    bool? quizSettled,
    bool? gameDone,
    int? practiceXp,
    int? gameSessions,
    List<String>? gamePaidKinds,
    int? gameBestScore,
    LapStatus? status,
    bool? bonusAwarded,
    int? xpEarned,
    int? coinsEarned,
  }) =>
      LapState(
        parentUid: parentUid,
        childId: childId,
        dateKey: dateKey,
        classLevel: classLevel,
        medium: medium,
        taskIds: taskIds,
        completedTaskIds: completedTaskIds ?? this.completedTaskIds,
        quizDone: quizDone ?? this.quizDone,
        quizScore: quizScore ?? this.quizScore,
        quizCorrectCount: quizCorrectCount ?? this.quizCorrectCount,
        quizSettled: quizSettled ?? this.quizSettled,
        gameDone: gameDone ?? this.gameDone,
        practiceXp: practiceXp ?? this.practiceXp,
        gameSessions: gameSessions ?? this.gameSessions,
        gamePaidKinds: gamePaidKinds ?? this.gamePaidKinds,
        gameBestScore: gameBestScore ?? this.gameBestScore,
        status: status ?? this.status,
        bonusAwarded: bonusAwarded ?? this.bonusAwarded,
        xpEarned: xpEarned ?? this.xpEarned,
        coinsEarned: coinsEarned ?? this.coinsEarned,
      );

  // ----------------------------------------------------------------- helpers
  // Small, explicit casts: safe against missing or wrong-typed fields, which
  // matters because a half-written document must never crash the home screen.

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static List<String> _asStringList(dynamic value) {
    if (value is List<dynamic>) return value.whereType<String>().toList(growable: false);
    return const <String>[];
  }

  static int _asInt(dynamic value, [int fallback = 0]) =>
      value is num ? value.toInt() : fallback;

  static String _asString(dynamic value) => value is String ? value : '';

  static bool _asBool(dynamic value) => value is bool && value;
}
