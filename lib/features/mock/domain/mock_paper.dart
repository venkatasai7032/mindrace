import '../../goal/domain/goal_content.dart';
import 'mock_scoring.dart';

/// One mock paper, parsed from `assets/content/goals/<pack>/mocks/mock_*.json`.
///
/// A shortened paper is always labelled a half mock (validator V9 requires the
/// declared `questionCount` to match the questions actually present). Calling 60
/// questions a "full mock" when the real paper has 100 would be a small lie that
/// grows every time it is repeated in a parent's WhatsApp forward.
class MockPaper {
  const MockPaper({
    required this.id,
    required this.titleEn,
    required this.titleTe,
    required this.rules,
    required this.questions,
    required this.isHalfMock,
    required this.isDraft,
  });

  final String id;
  final String titleEn;
  final String titleTe;

  final MockRules rules;
  final List<GoalQuestion> questions;

  /// True when the paper is shorter than the pack's full length.
  final bool isHalfMock;

  /// The whole paper is draft if ANY of its questions is: a mock is one unit.
  final bool isDraft;

  bool get isEmpty => questions.isEmpty;

  /// Build with the bank available so `{"ref": id}` entries resolve (V16). A
  /// paper whose refs do not resolve would be silently short, so unresolvable
  /// refs are dropped and counted — the caller can compare against
  /// `rules.questionCount` and refuse to start.
  factory MockPaper.fromMapWithBank(
    Map<String, dynamic> map, {
    required int fullLength,
    required Map<String, GoalQuestion> bank,
  }) {
    final Map<String, dynamic> title =
        map['title'] is Map ? map['title'] as Map<String, dynamic> : <String, dynamic>{};
    final List<dynamic> raw =
        map['questions'] is List ? map['questions'] as List<dynamic> : <dynamic>[];
    final List<GoalQuestion> questions = <GoalQuestion>[];
    for (final dynamic item in raw) {
      if (item is! Map) continue;
      final Map<String, dynamic> entry = item.cast<String, dynamic>();
      final Object? ref = entry['ref'];
      if (ref is String) {
        final GoalQuestion? question = bank[ref];
        if (question != null) questions.add(question);
        continue;
      }
      questions.add(GoalQuestion.fromMap(entry));
    }
    final MockRules rules = MockRules.fromMap(map);
    return MockPaper(
      id: map['id'] is String ? map['id'] as String : '',
      titleEn: title['en'] is String ? title['en'] as String : '',
      titleTe: title['te'] is String ? title['te'] as String : '',
      rules: rules,
      questions: List<GoalQuestion>.unmodifiable(questions),
      isHalfMock: fullLength > 0 && questions.length < fullLength,
      isDraft: questions.any((GoalQuestion q) => q.isDraft),
    );
  }

  factory MockPaper.fromMap(Map<String, dynamic> map, {required int fullLength}) {
    final Map<String, dynamic> title =
        map['title'] is Map ? map['title'] as Map<String, dynamic> : <String, dynamic>{};
    final List<dynamic> raw =
        map['questions'] is List ? map['questions'] as List<dynamic> : <dynamic>[];
    final List<GoalQuestion> questions = <GoalQuestion>[
      for (final dynamic item in raw)
        if (item is Map<String, dynamic>) GoalQuestion.fromMap(item),
    ];
    final MockRules rules = MockRules.fromMap(map);
    return MockPaper(
      id: map['id'] is String ? map['id'] as String : '',
      titleEn: title['en'] is String ? title['en'] as String : '',
      titleTe: title['te'] is String ? title['te'] as String : '',
      rules: rules,
      questions: List<GoalQuestion>.unmodifiable(questions),
      isHalfMock: fullLength > 0 && questions.length < fullLength,
      isDraft: questions.any((GoalQuestion q) => q.isDraft),
    );
  }
}
