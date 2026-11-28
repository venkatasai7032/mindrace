import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/features/quiz/domain/ladder_rules.dart';
import 'package:mindrace/features/quiz/domain/ladder_state.dart';
import 'package:mindrace/features/quiz/domain/quiz_question.dart';

import 'question_fixture.dart';

const int _kCorrect = 0;
const int _kWrong = 3;

List<Question> _ladder() {
  return List<Question>.generate(15, (int i) {
    final int difficulty = i < 5 ? 1 : (i < 10 ? 2 : 3);
    return fakeQuestion(
      id: 'q$i',
      difficulty: difficulty,
      correctIndex: _kCorrect,
    );
  });
}

LadderState _start() => LadderState.start(_ladder());

/// Answer [count] questions correctly, starting from a fresh ladder.
LadderState _correctStreak(int count) {
  LadderState state = _start();
  for (int i = 0; i < count; i++) {
    state = state.answer(_kCorrect);
  }
  return state;
}

void main() {
  group('start', () {
    test('begins on Q1 with nothing scored and the free lifelines', () {
      final LadderState state = _start();

      expect(state.index, 0);
      expect(state.score, 0);
      expect(state.correctCount, 0);
      expect(state.status, LadderStatus.active);
      expect(state.fiftyFiftyLeft, LadderRules.freeFiftyFifty);
      expect(state.skipLeft, LadderRules.freeSkip);
      expect(state.hintLeft, LadderRules.freeHint);
      expect(state.total, 15);
      expect(state.won, isFalse);
    });
  });

  group('answer', () {
    test('advances and pays 10 / 20 / 40 by segment', () {
      LadderState state = _start();

      state = state.answer(_kCorrect);
      expect(state.index, 1);
      expect(state.score, 10);

      for (int i = 1; i < 5; i++) {
        state = state.answer(_kCorrect);
      }
      expect(state.segment, 2);
      expect(state.score, 50);

      state = state.answer(_kCorrect);
      expect(state.score, 70);
      expect(state.answers.last.xp, 20);

      for (int i = 0; i < 4; i++) {
        state = state.answer(_kCorrect);
      }
      expect(state.segment, 3);
      expect(state.score, 150);
      expect(state.answers.last.xp, 20);

      state = state.answer(_kCorrect);
      expect(state.score, 190);
      expect(state.answers.last.xp, 40);
    });

    test('a perfect 15/15 scores 350 and wins', () {
      final LadderState state = _correctStreak(15);

      expect(state.score, 350);
      expect(state.correctCount, 15);
      expect(state.status, LadderStatus.finished);
      expect(state.won, isTrue);
      expect(state.answers.last.xp, 40,
          reason: 'the last correct answer must still pay its segment XP');
    });

    test('one wrong answer ends the run and keeps what was earned', () {
      LadderState state = _correctStreak(6);
      expect(state.score, 10 * 5 + 20);

      state = state.answer(_kWrong);

      expect(state.status, LadderStatus.finished);
      expect(state.won, isFalse);
      expect(state.correctCount, 6);
      expect(state.score, 70, reason: 'earned points are never taken away');
      expect(state.answers.last.correct, isFalse);
    });

    test('a wrong answer on Q11 keeps the 150 already banked', () {
      final LadderState state = _correctStreak(10).answer(_kWrong);

      expect(state.status, LadderStatus.finished);
      expect(state.score, 150);
      expect(state.won, isFalse);
    });

    test('ignores answers once the run is over', () {
      final LadderState finished = _correctStreak(3).answer(_kWrong);
      final LadderState again = finished.answer(_kCorrect);

      expect(identical(again, finished), isTrue);
      expect(again.score, finished.score);
    });
  });

  group('timeout', () {
    test('ends the run without touching the score', () {
      final LadderState state = _correctStreak(5).timeout();

      expect(state.status, LadderStatus.finished);
      expect(state.score, 50);
      expect(state.answers.last.chosenIndex, -1);
      expect(state.answers.last.correct, isFalse);
    });
  });

  group('skip lifeline', () {
    test('moves on without paying and consumes the lifeline', () {
      final LadderState state = _start().skip();

      expect(state.index, 1);
      expect(state.score, 0);
      expect(state.skipLeft, 0);
      expect(state.status, LadderStatus.active);
      expect(state.answers.single.chosenIndex, -2);
    });

    test('a second skip is a no-op once the lifeline is gone', () {
      final LadderState once = _start().skip();
      final LadderState twice = once.skip();

      expect(identical(twice, once), isTrue);
    });

    test('skipping the last question finishes the ladder without winning', () {
      LadderState state = _start();
      for (int i = 0; i < 14; i++) {
        state = state.answer(_kCorrect);
      }
      state = state.skip();

      expect(state.status, LadderStatus.finished);
      expect(state.won, isFalse);
      expect(state.score, 310);
    });
  });

  group('50-50', () {
    test('hides exactly the two lowest wrong options', () {
      final LadderState state = _start().useFiftyFifty();

      expect(state.hiddenOptions.length, 2);
      expect(state.hiddenOptions.contains(_kCorrect), isFalse);
      expect(state.hiddenOptions.length, 2);
      expect(state.hiddenOptions.containsAll(<int>{1, 2}), isTrue);
      expect(state.fiftyFiftyLeft, 0);
    });

    test('never hides the correct option, whatever its index', () {
      final List<Question> questions = List<Question>.generate(
        15,
        (int i) => fakeQuestion(id: 'q$i', correctIndex: 3),
      );
      final LadderState state = LadderState.start(questions).useFiftyFifty();

      expect(state.hiddenOptions.length, 2);
      expect(state.hiddenOptions.containsAll(<int>{0, 1}), isTrue);
      expect(state.hiddenOptions.contains(3), isFalse);
    });

    test('cannot be used twice on the same question', () {
      final LadderState once = _start().useFiftyFifty();
      final LadderState twice = once.useFiftyFifty();

      expect(identical(twice, once), isTrue);
    });

    test('resets when the next question comes up', () {
      final LadderState state = _start().useFiftyFifty().answer(_kCorrect);

      expect(state.hiddenOptions, isEmpty);
    });
  });

  group('hint', () {
    test('is locked on the free tier', () {
      final LadderState state = _start();
      final LadderState hinted = state.revealHint();

      expect(identical(hinted, state), isTrue);
      expect(hinted.hintVisible, isFalse);
    });

    test('shows once a hint is available, then locks', () {
      final LadderState withHint = LadderState(
        questions: _ladder(),
        index: 0,
        answers: const <LadderAnswer>[],
        score: 0,
        correctCount: 0,
        fiftyFiftyLeft: 1,
        skipLeft: 1,
        hintLeft: 1,
        status: LadderStatus.active,
        hiddenOptions: const <int>{},
        hintVisible: false,
        won: false,
      );

      final LadderState shown = withHint.revealHint();
      expect(shown.hintVisible, isTrue);
      expect(shown.hintLeft, 0);

      final LadderState again = shown.revealHint();
      expect(identical(again, shown), isTrue);
    });
  });

  group('bank (walking away at a pit stop)', () {
    test('keeps the score and finishes without winning', () {
      final LadderState state = _correctStreak(10).bank();

      expect(state.status, LadderStatus.finished);
      expect(state.score, 150);
      expect(state.won, isFalse);
      expect(state.correctCount, 10);
    });
  });
}
