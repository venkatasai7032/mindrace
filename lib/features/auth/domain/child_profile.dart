import 'package:cloud_firestore/cloud_firestore.dart';

/// `parents/{uid}/children/{childId}` — the racer.
///
/// Progress fields are read-only on the client (Firestore rules enforce it);
/// they are here so the UI can render without a second round-trip.
class ChildProfile {
  const ChildProfile({
    required this.childId,
    required this.parentUid,
    required this.nickname,
    required this.classLevel,
    required this.medium,
    required this.avatarId,
    this.xp = 0,
    this.coins = 0,
    this.level = 1,
    this.streakCurrent = 0,
    this.streakLongest = 0,
    this.streakLastLapDateKey,
    this.laps = 0,
    this.quizzesCompleted = 0,
    this.gamesPlayed = 0,
    this.passes = 0,
  });

  final String childId;
  final String parentUid;
  final String nickname;
  final int classLevel;

  /// `te` | `en` | `bi`
  final String medium;
  final String avatarId;
  final int xp;
  final int coins;
  final int level;
  final int streakCurrent;
  final int streakLongest;

  /// The lap day (`yyyyMMdd`, 04:00 IST clock) the current streak ends on.
  /// `null` before the first completed lap.
  final String? streakLastLapDateKey;

  final int laps;

  /// Phase 3/4/5 counters, used by the badge grid and the Pit Stop Pass card.
  final int quizzesCompleted;
  final int gamesPlayed;

  /// Pit Stop Passes held (max 2).
  final int passes;

  String get mediumLabelKey => medium;

  factory ChildProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Map<String, dynamic> streak = data['streak'] is Map
        ? Map<String, dynamic>.from(data['streak'] as Map<dynamic, dynamic>)
        : <String, dynamic>{};
    final Map<String, dynamic> stats = data['stats'] is Map
        ? Map<String, dynamic>.from(data['stats'] as Map<dynamic, dynamic>)
        : <String, dynamic>{};

    return ChildProfile(
      childId: doc.id,
      parentUid: (data['parentUid'] as String?) ?? '',
      nickname: (data['nickname'] as String?) ?? 'Racer',
      classLevel: (data['classLevel'] as num?)?.toInt() ?? 6,
      medium: (data['medium'] as String?) ?? 'bi',
      avatarId: (data['avatarId'] as String?) ?? 'av_puli',
      xp: (data['xp'] as num?)?.toInt() ?? 0,
      coins: (data['coins'] as num?)?.toInt() ?? 0,
      level: (data['level'] as num?)?.toInt() ?? 1,
      streakCurrent: (streak['current'] as num?)?.toInt() ?? 0,
      streakLongest: (streak['longest'] as num?)?.toInt() ?? 0,
      streakLastLapDateKey: streak['lastLapDateKey'] as String?,
      laps: (stats['laps'] as num?)?.toInt() ?? 0,
      quizzesCompleted: (stats['quizzesCompleted'] as num?)?.toInt() ?? 0,
      gamesPlayed: (stats['gamesPlayed'] as num?)?.toInt() ?? 0,
      passes: (streak['passes'] as num?)?.toInt() ?? 0,
    );
  }
}
