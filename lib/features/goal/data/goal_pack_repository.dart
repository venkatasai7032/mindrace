import 'dart:convert';

import '../../../core/content/content_loader.dart';
import '../../../core/content/content_source.dart';
import '../../mock/domain/mock_paper.dart';
import '../domain/goal_content.dart';
import '../domain/goal_pack.dart';

/// Loads a goal pack through the **existing** content pipeline
/// (`ContentLoader`: bundled first, remote only if it parses).
///
/// No new cache, no new HTTP client, no new timeout: Phase 8 already solved
/// "a half-uploaded CDN file must never empty a child's screen", and the same
/// three-second budget applies to a pack. docs/V2-JOURNEYS.md §5.3.
///
/// File names are relative to the CDN root, so a pack at
/// `assets/content/goals/police_constable/pack.json` is fetched as
/// `goals/police_constable/pack.json` when `AppConfig.contentBaseUrl` is set.
class GoalPackRepository {
  GoalPackRepository({ContentSource? remote, String? goalsRoot})
      : _remote = remote,
        _goalsRoot = goalsRoot ?? 'assets/content/goals';

  final ContentSource? _remote;
  final String _goalsRoot;

  /// Every file this repository reads, relative to the goals folder.
  static const String indexFile = 'index.json';

  ContentLoader _loader(String relativePath) => ContentLoader(
        fileName: 'goals/$relativePath',
        remote: _remote,
      );

  /// Raw text of one pack file, through the bundled-first / remote-if-it-parses
  /// pipeline. `loadValidated` with the identity parser is exactly "give me the
  /// string": the remote copy is only preferred when it came back non-null.
  Future<String> _raw(String relativePath) =>
      _loader(relativePath).loadValidated<String>((String text) => text);

  /// The catalogue. Never throws: a broken `index.json` yields an empty
  /// catalogue so the picker can show "no goals yet" instead of crashing the app.
  Future<GoalCatalogue> loadCatalogue() async {
    try {
      final String raw = await _raw(indexFile);
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return GoalCatalogue.fromMap(decoded);
      if (decoded is Map<dynamic, dynamic>) {
        return GoalCatalogue.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // A missing or malformed catalogue is a content problem, not a crash.
    }
    return GoalCatalogue.empty;
  }

  /// One pack's metadata. Returns null when the file is absent or broken.
  Future<GoalPack?> loadPack(String goalId) async {
    try {
      final String raw = await _raw('$goalId/pack.json');
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<dynamic, dynamic>) {
        return GoalPack.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // see loadCatalogue
    }
    return null;
  }

  /// The pack's question bank. Drafts are returned with `isDraft: true` — the
  /// decision to hide them belongs to `showDraftQuestions`, not to the loader
  /// (a reviewer preview needs to see them).
  Future<List<GoalQuestion>> loadQuestions(String goalId) async {
    try {
      final String raw = await _raw('$goalId/questions.json');
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<dynamic, dynamic>) {
        final Map<String, dynamic> map = Map<String, dynamic>.from(decoded);
        if (map['questions'] is List<dynamic>) {
          return <GoalQuestion>[
            for (final dynamic entry in map['questions'] as List<dynamic>)
              if (entry is Map<dynamic, dynamic>)
                GoalQuestion.fromMap(Map<String, dynamic>.from(entry)),
          ];
        }
      }
    } catch (_) {
      // see loadCatalogue
    }
    return const <GoalQuestion>[];
  }

  Future<List<GoalLesson>> loadLessons(String goalId) async {
    try {
      final String raw = await _raw('$goalId/lessons.json');
      final Map<String, dynamic> map = _decodeMap(raw);
      if (map['lessons'] is List<dynamic>) {
        return <GoalLesson>[
          for (final dynamic entry in map['lessons'] as List<dynamic>)
            if (entry is Map<dynamic, dynamic>)
              GoalLesson.fromMap(Map<String, dynamic>.from(entry)),
        ];
      }
    } catch (_) {
      // see loadCatalogue
    }
    return const <GoalLesson>[];
  }

  Future<Map<String, ExplainBackRubric>> loadRubrics(String goalId) async {
    try {
      final String raw = await _raw('$goalId/rubrics.json');
      final Map<String, dynamic> map = _decodeMap(raw);
      final Object? rubrics = map['rubrics'];
      if (rubrics is Map<dynamic, dynamic>) {
        return <String, ExplainBackRubric>{
          for (final MapEntry<dynamic, dynamic> entry in rubrics.entries)
            if (entry.value is Map<dynamic, dynamic>)
              '${entry.key}': ExplainBackRubric.fromMap(
                '${entry.key}',
                Map<String, dynamic>.from(entry.value as Map<dynamic, dynamic>),
              ),
        };
      }
    } catch (_) {
      // see loadCatalogue
    }
    return const <String, ExplainBackRubric>{};
  }

  Future<PlacementPaper> loadPlacement(String goalId, {Map<String, GoalQuestion>? bank}) async {
    try {
      final String raw = await _raw('$goalId/placement.json');
      final Map<String, dynamic> map = _decodeMap(raw);
      return bank == null
          ? PlacementPaper.fromMap(map)
          : PlacementPaper.fromMapWithBank(map, bank);
    } catch (_) {
      // see loadCatalogue
    }
    return const PlacementPaper(questions: <GoalQuestion>[]);
  }

  Map<String, dynamic> _decodeMap(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is Map<dynamic, dynamic>) return Map<String, dynamic>.from(decoded);
    return <String, dynamic>{};
  }

  /// Mock papers, newest first in file order. Missing files are skipped, so a
  /// pack with no mocks simply has none — never an error.
  Future<List<MockPaper>> loadMocks(
    String goalId, {
    required int fullLength,
    Map<String, GoalQuestion>? bank,
  }) async {
    final List<MockPaper> out = <MockPaper>[];
    for (int i = 1; i <= maxMockFiles; i++) {
      final String name = 'mock_${i < 10 ? '0$i' : i}.json';
      try {
        final String raw = await _raw('$goalId/mocks/$name');
        final Map<String, dynamic> map = _decodeMap(raw);
        out.add(
          bank == null
              ? MockPaper.fromMap(map, fullLength: fullLength)
              : MockPaper.fromMapWithBank(map, fullLength: fullLength, bank: bank),
        );
      } catch (_) {
        // Not present (or unreadable): stop at the first gap. The validator
        // requires contiguous numbering, so there cannot be a later file.
        break;
      }
    }
    return List<MockPaper>.unmodifiable(out);
  }

  /// A pack will not ship more than this many mocks; the probe stops here.
  static const int maxMockFiles = 12;

  /// Convenience: everything a session needs, in one round of parsing.
  ///
  /// `servable` strips drafts when `showDraftQuestions` is false — the same
  /// gate the school bank uses, applied once here so no screen can forget it.
  Future<GoalContent> loadContent(String goalId, {required bool includeDrafts}) async {
    final List<GoalQuestion> questions = await loadQuestions(goalId);
    final List<GoalLesson> lessons = await loadLessons(goalId);
    final Map<String, ExplainBackRubric> rubrics = await loadRubrics(goalId);
    // V16: placement and mock files normally carry refs, so the bank has to exist
    // before they are read.
    final Map<String, GoalQuestion> bank = <String, GoalQuestion>{
      for (final GoalQuestion question in questions) question.id: question,
    };
    final PlacementPaper rawPlacement =
        await loadPlacement(goalId, bank: bank);
    // The placement paper is a list of questions too, so it needs the SAME draft
    // gate. Filtering only `questions` would have shown a child 15 unreviewed
    // placement items while claiming drafts were hidden.
    final PlacementPaper placement = includeDrafts
        ? rawPlacement
        : PlacementPaper(
            questions: rawPlacement.questions
                .where((GoalQuestion q) => !q.isDraft)
                .toList(growable: false),
          );

    final List<MockPaper> rawMocks =
        await loadMocks(goalId, fullLength: 0, bank: bank);
    // A mock is draft if ANY question in it is draft, and drafts are hidden
    // exactly like questions — a child must not sit a paper made of unreviewed
    // items just because it arrived in a different file.
    final List<MockPaper> mocks = includeDrafts
        ? rawMocks
        : rawMocks.where((MockPaper mock) => !mock.isDraft).toList(growable: false);

    return GoalContent(
      mocks: mocks,
      questions: includeDrafts
          ? questions
          : questions.where((GoalQuestion q) => !q.isDraft).toList(growable: false),
      lessons: includeDrafts
          ? lessons
          : lessons.where((GoalLesson l) => !l.isDraft).toList(growable: false),
      rubrics: rubrics,
      placement: placement,
      draftQuestionCount: questions.where((GoalQuestion q) => q.isDraft).length,
      reviewedQuestionCount: questions.where((GoalQuestion q) => !q.isDraft).length,
    );
  }
}

/// Everything a pack's content files hold, already parsed.
class GoalContent {
  const GoalContent({
    required this.questions,
    required this.lessons,
    required this.rubrics,
    required this.placement,
    required this.draftQuestionCount,
    required this.reviewedQuestionCount,
    this.mocks = const <MockPaper>[],
  });

  final List<GoalQuestion> questions;
  final List<GoalLesson> lessons;
  final Map<String, ExplainBackRubric> rubrics;
  final PlacementPaper placement;

  /// Mock papers, already draft-filtered like everything else.
  final List<MockPaper> mocks;

  /// Always the raw counts, even when drafts are filtered out of [questions]:
  /// the reviewer UI and the "content status" line need to say "460 drafts,
  /// 0 reviewed" out loud.
  final int draftQuestionCount;
  final int reviewedQuestionCount;

  bool get isEmpty => questions.isEmpty && placement.isEmpty;

  int get questionCount => questions.length;

  List<GoalQuestion> forTopic(String topicId) =>
      questions.where((GoalQuestion q) => q.topic == topicId).toList(growable: false);

  static const GoalContent empty = GoalContent(
    questions: <GoalQuestion>[],
    lessons: <GoalLesson>[],
    rubrics: <String, ExplainBackRubric>{},
    placement: PlacementPaper(questions: <GoalQuestion>[]),
    draftQuestionCount: 0,
    reviewedQuestionCount: 0,
  );
}
