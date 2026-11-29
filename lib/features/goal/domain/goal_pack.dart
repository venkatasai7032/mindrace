/// Pure models for a V2 **Goal Pack** (docs/V2-JOURNEYS.md §1). No Flutter, no
/// Firebase — so the whole goal system is unit-testable on a laptop.
///
/// A pack is **data, not a feature**: adding a goal means adding a folder, not
/// adding code. Everything here is defensive parsing, because a half-uploaded
/// CDN file must never crash a student's roadmap (the same rule `LapState` and
/// `Question` already follow).
library;

/// `active` — playable. `comingSoon` — shown, not selectable. `retired` — hidden.
enum GoalState { active, comingSoon, retired }

GoalState _stateFrom(String? raw) {
  switch (raw) {
    case 'active':
      return GoalState.active;
    case 'coming_soon':
      return GoalState.comingSoon;
    default:
      return GoalState.retired;
  }
}

/// One entry in `index.json.goals` — the catalogue the picker renders.
class GoalSummary {
  const GoalSummary({
    required this.id,
    required this.nameEn,
    required this.nameTe,
    required this.blurbEn,
    required this.blurbTe,
    required this.state,
    required this.minDays,
    this.packVersion = 1,
    this.expectedBy,
    this.syllabusVerifiedOn,
    this.selectable = true,
  });

  final String id;
  final String nameEn;
  final String nameTe;
  final String blurbEn;
  final String blurbTe;
  final GoalState state;

  /// A plan shorter than this is not offered (a 2-day "plan" is a lie).
  final int minDays;

  final int packVersion;

  /// Honest, or null. Never a fake date.
  final String? expectedBy;

  /// Empty/null means **not verified yet** — the app then shows the
  /// "weights are indicative" banner and every question stays a draft.
  final String? syllabusVerifiedOn;

  /// `false` = valid pack, not offered yet. Defaults true so an index that never
  /// heard of this flag behaves exactly as before.
  final bool selectable;

  /// Active AND not held back by the catalogue.
  ///
  /// `selectable: false` is how content says "this pack is valid but must not be
  /// offered yet" without deleting it or editing code — pack 2 is currently held
  /// back because its shared bank is not merged at runtime.
  bool get isSelectable => state == GoalState.active && selectable;
  bool get isComingSoon => state == GoalState.comingSoon;
  bool get isSyllabusVerified =>
      syllabusVerifiedOn != null && syllabusVerifiedOn!.isNotEmpty;

  String name(String languageCode) => languageCode == 'te' ? nameTe : nameEn;
  String blurb(String languageCode) => languageCode == 'te' ? blurbTe : blurbEn;

  factory GoalSummary.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> name = _map(map['name']);
    final Map<String, dynamic> blurb = _map(map['blurb']);
    return GoalSummary(
      id: _str(map['id']),
      nameEn: _str(name['en']),
      nameTe: _str(name['te']),
      blurbEn: _str(blurb['en']),
      blurbTe: _str(blurb['te']),
      state: _stateFrom(map['state'] as String?),
      minDays: _int(map['minDays'], 14),
      packVersion: _int(map['packVersion'], 1),
      expectedBy: map['expectedBy'] is String && (map['expectedBy'] as String).isNotEmpty
          ? map['expectedBy'] as String
          : null,
      syllabusVerifiedOn: map['syllabusVerifiedOn'] is String
          ? map['syllabusVerifiedOn'] as String
          : null,
      selectable: map['selectable'] is bool ? map['selectable'] as bool : true,
    );
  }
}

/// `index.json` — fetched first, so it is kept small (validator V13).
class GoalCatalogue {
  const GoalCatalogue({required this.schemaVersion, required this.goals});

  final int schemaVersion;
  final List<GoalSummary> goals;

  static const GoalCatalogue empty = GoalCatalogue(schemaVersion: 1, goals: <GoalSummary>[]);

  bool get isEmpty => goals.isEmpty;

  List<GoalSummary> get selectable =>
      goals.where((GoalSummary g) => g.isSelectable).toList(growable: false);

  List<GoalSummary> get comingSoon =>
      goals.where((GoalSummary g) => g.isComingSoon).toList(growable: false);

  /// Active packs held back by the catalogue (`selectable: false`). Counted in
  /// tests, never shown: it is our problem, not the learner's.
  List<GoalSummary> get heldBack =>
      goals.where((GoalSummary g) => g.state == GoalState.active && !g.selectable)
          .toList(growable: false);

  GoalSummary? byId(String id) {
    for (final GoalSummary goal in goals) {
      if (goal.id == id) return goal;
    }
    return null;
  }

  factory GoalCatalogue.fromMap(Map<String, dynamic> map) {
    final List<dynamic> raw = map['goals'] is List ? map['goals'] as List<dynamic> : <dynamic>[];
    return GoalCatalogue(
      schemaVersion: _int(map['schemaVersion'], 1),
      goals: <GoalSummary>[
        for (final dynamic entry in raw)
          if (entry is Map<dynamic, dynamic>)
            GoalSummary.fromMap(Map<String, dynamic>.from(entry)),
      ],
    );
  }
}

/// One syllabus topic, with its indicative weight.
class GoalTopic {
  const GoalTopic({
    required this.id,
    required this.subject,
    required this.nameEn,
    required this.nameTe,
    required this.weightPct,
    required this.indicative,
    this.placementBucket = 1,
    this.minQuestions = 20,
  });

  final String id;
  final String subject;
  final String nameEn;
  final String nameTe;

  /// Share of the paper, **indicative** until a reviewer checks the official
  /// notification (docs/V2-JOURNEYS.md §6.3). The flag is not decoration: the
  /// roadmap screen keys the banner off it.
  final double weightPct;
  final bool indicative;

  final int placementBucket;
  final int minQuestions;

  String name(String languageCode) => languageCode == 'te' ? nameTe : nameEn;

  factory GoalTopic.fromMap(Map<String, dynamic> map) {
    final Map<String, dynamic> name = _map(map['name']);
    return GoalTopic(
      id: _str(map['id']),
      subject: _str(map['subject']),
      nameEn: _str(name['en']),
      nameTe: _str(name['te']),
      weightPct: _num(map['weightPct']),
      indicative: map['indicative'] == true,
      placementBucket: _int(map['placementBucket'], 1),
      minQuestions: _int(map['minQuestions'], 20),
    );
  }
}

/// `pack.json.phases[0]` — Foundation / Core / Practice / Mock.
class GoalPhase {
  const GoalPhase({
    required this.id,
    required this.fromMonth,
    required this.toMonth,
    required this.topics,
  });

  final String id;
  final int fromMonth;
  final int toMonth;

  /// `__all__` means "every topic already introduced".
  final List<String> topics;

  bool get isAll => topics.contains('__all__');

  /// True when [month] (1-based) falls inside this phase.
  bool covers(int month) => month >= fromMonth && month <= toMonth;

  factory GoalPhase.fromMap(Map<String, dynamic> map) {
    final List<dynamic> months =
        map['months'] is List ? map['months'] as List<dynamic> : <dynamic>[];
    final int from = months.isNotEmpty ? _int(months.first, 1) : 1;
    final int to = months.isNotEmpty ? _int(months.last, from) : from;
    final List<dynamic> topics =
        map['topics'] is List ? map['topics'] as List<dynamic> : <dynamic>[];
    return GoalPhase(
      id: _str(map['id']),
      fromMonth: from,
      toMonth: to,
      topics: <String>[for (final dynamic t in topics) if (t is String) t],
    );
  }
}

/// A milestone test at the end of a month.
class GoalMilestone {
  const GoalMilestone({
    required this.month,
    required this.nameKey,
    required this.testId,
  });

  final int month;
  final String nameKey;
  final String testId;

  factory GoalMilestone.fromMap(Map<String, dynamic> map) => GoalMilestone(
        month: _int(map['month'], 1),
        nameKey: _str(map['nameKey']),
        testId: _str(map['testId']),
      );
}

/// `pack.json` — everything the engine needs about a goal, without its content.
class GoalPack {
  const GoalPack({
    required this.packId,
    required this.version,
    required this.reviewStatus,
    required this.defaultLang,
    required this.durationDays,
    required this.planHorizonDays,
    required this.subjects,
    required this.topics,
    required this.phases,
    required this.milestones,
    required this.rubricIds,
    required this.quizPerDay,
    required this.weeklyTestDay,
    this.reviewedBy,
    this.lessonsPerDay = 1,
  });

  final String packId;
  final int version;

  /// `draft` | `reviewed`. A draft pack's content is never served to a user
  /// (`AppConfig.showDraftQuestions`), but the **plan** may still be rendered so
  /// a reviewer can see what the child would get.
  final String reviewStatus;
  final String? reviewedBy;

  final String defaultLang;

  /// Whole pack length (180 for a 6-month pack).
  final int durationDays;

  /// How far the app will generate a plan — the MVP ships 30 (D-V2).
  final int planHorizonDays;

  final List<String> subjects;
  final List<GoalTopic> topics;
  final List<GoalPhase> phases;
  final List<GoalMilestone> milestones;
  final List<String> rubricIds;
  final int quizPerDay;

  /// 0 = Sunday on the lap clock.
  final int weeklyTestDay;
  final int lessonsPerDay;

  bool get isDraft => reviewStatus == 'draft';

  GoalTopic? topicById(String id) {
    for (final GoalTopic topic in topics) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  GoalPhase? phaseForMonth(int month) {
    for (final GoalPhase phase in phases) {
      if (phase.covers(month)) return phase;
    }
    return null;
  }

  /// Topics taught in [month], in syllabus order. `__all__` expands to every
  /// topic (Practice and Mock phases revise instead of introducing).
  List<GoalTopic> topicsForMonth(int month) {
    final GoalPhase? phase = phaseForMonth(month);
    if (phase == null) return const <GoalTopic>[];
    if (phase.isAll) return topics;
    return <GoalTopic>[
      for (final GoalTopic topic in topics)
        if (phase.topics.contains(topic.id)) topic,
    ];
  }

  /// The number of days the UI may show a roadmap for. `planHorizonDays` wins
  /// over `durationDays` on purpose: a 180-day pack ships a 30-day plan until
  /// its later months exist (D-V2).
  int get visiblePlanDays =>
      planHorizonDays < durationDays ? planHorizonDays : durationDays;

  factory GoalPack.fromMap(Map<String, dynamic> map) {
    final List<dynamic> subjects =
        map['subjects'] is List ? map['subjects'] as List<dynamic> : <dynamic>[];
    final List<dynamic> topics =
        map['topics'] is List ? map['topics'] as List<dynamic> : <dynamic>[];
    final List<dynamic> phases =
        map['phases'] is List ? map['phases'] as List<dynamic> : <dynamic>[];
    final List<dynamic> milestones =
        map['milestones'] is List ? map['milestones'] as List<dynamic> : <dynamic>[];
    final List<dynamic> rubrics =
        map['rubricIds'] is List ? map['rubricIds'] as List<dynamic> : <dynamic>[];

    return GoalPack(
      packId: _str(map['packId']),
      version: _int(map['version'], 1),
      reviewStatus: _str(map['reviewStatus']).isEmpty ? 'draft' : _str(map['reviewStatus']),
      reviewedBy: map['reviewedBy'] is String ? map['reviewedBy'] as String : null,
      defaultLang: _str(map['defaultLang']).isEmpty ? 'te' : _str(map['defaultLang']),
      durationDays: _int(map['durationDays'], 30),
      planHorizonDays: _int(map['planHorizonDays'], 30),
      subjects: <String>[
        for (final dynamic entry in subjects)
          if (entry is Map<dynamic, dynamic>) _str(Map<String, dynamic>.from(entry)['id']),
      ],
      topics: <GoalTopic>[
        for (final dynamic entry in topics)
          if (entry is Map<dynamic, dynamic>) GoalTopic.fromMap(Map<String, dynamic>.from(entry)),
      ],
      phases: <GoalPhase>[
        for (final dynamic entry in phases)
          if (entry is Map<dynamic, dynamic>) GoalPhase.fromMap(Map<String, dynamic>.from(entry)),
      ],
      milestones: <GoalMilestone>[
        for (final dynamic entry in milestones)
          if (entry is Map<dynamic, dynamic>)
            GoalMilestone.fromMap(Map<String, dynamic>.from(entry)),
      ],
      rubricIds: <String>[for (final dynamic r in rubrics) if (r is String) r],
      quizPerDay: _int(map['quizPerDay'], 10),
      weeklyTestDay: _int(map['weeklyTestDay'], 0),
      lessonsPerDay: _int(map['lessonsPerDay'], 1),
    );
  }
}

// -------------------------------------------------------------------- helpers
// Explicit, total casts: a missing or wrong-typed field must degrade, never throw
// (same policy as LapState._asInt et al.).
Map<String, dynamic> _map(dynamic value) {
  if (value is Map<dynamic, dynamic>) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

String _str(dynamic value) => value is String ? value : '';

int _int(dynamic value, int fallback) => value is num ? value.toInt() : fallback;

double _num(dynamic value) => value is num ? value.toDouble() : 0;
