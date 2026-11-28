import 'package:mindrace/features/quiz/domain/quiz_question.dart';

/// Small in-memory question factory for the quiz tests.
///
/// Tests never read `assets/content/questions.json` — a content edit must not
/// break the rules tests, and a rules change must not depend on content.
Question fakeQuestion({
  required String id,
  int difficulty = 1,
  int classLevel = 6,
  int correctIndex = 0,
  String subject = 'maths',
  bool isDraft = false,
}) {
  return Question(
    id: id,
    subject: subject,
    classLevel: classLevel,
    difficulty: difficulty,
    topic: 'test',
    textEn: 'Question $id?',
    textTe: 'ప్రశ్న $id?',
    optionsEn: const <String>['one', 'two', 'three', 'four'],
    optionsTe: const <String>['ఒకటి', 'రెండు', 'మూడు', 'నాలుగు'],
    correctIndex: correctIndex,
    explanationEn: 'Because $id.',
    explanationTe: 'ఎందుకంటే $id.',
    hintEn: 'Think about $id.',
    hintTe: '$id గురించి ఆలోచించు.',
    isDraft: isDraft,
  );
}

/// A balanced 45-question bank: 15 easy, 15 medium, 15 hard.
List<Question> fakeBank({int perTier = 15}) {
  final List<Question> questions = <Question>[];
  for (int difficulty = 1; difficulty <= 3; difficulty++) {
    for (int i = 0; i < perTier; i++) {
      questions.add(
        fakeQuestion(
          id: 'q_${difficulty}_$i',
          difficulty: difficulty,
          classLevel: 6 + (i % 4),
        ),
      );
    }
  }
  return questions;
}
