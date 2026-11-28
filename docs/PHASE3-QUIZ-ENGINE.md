# Phase 3 — The Race: 15-question ladder, pit stops, lifelines

**Goal:** a child opens the Race tab, gets **today's** 15 questions (easy → medium
→ hard, 5 each), can walk away at a pit stop with 50 or 150 points, can burn a
50-50 or a Skip, and is paid **exactly once** — even after a dropped connection,
a double tap, or a phone restart.

**No Cloud Functions.** The grading still happens on the device; earning is
bounded by `firestore.rules` and by deterministic ledger ids (§5). Phase 7 moves
grading behind a callable so `correctIndex` never reaches the phone — §8 says
what has to change, and nothing in the data model has to move.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Question model (te + en, hint, explanation) | `lib/features/quiz/domain/quiz_question.dart` | pure Dart, defensive `fromJson` |
| The numbers of the ladder (10/20/40, pit stops, timers) | `lib/features/quiz/domain/ladder_rules.dart` | pure Dart, 9 unit tests |
| The turn-by-turn state machine | `lib/features/quiz/domain/ladder_state.dart` | pure Dart, 17 unit tests |
| Question bank loader + ladder builder | `lib/features/quiz/data/quiz_bank.dart` | deterministic per child + day |
| Quiz content (45 questions, te + en) | `assets/content/questions.json` | 15 easy / 15 medium / 15 hard |
| Ledger writes (answers + settle) | `lib/features/lap/data/lap_repository.dart` | `submitQuizAnswer`, `settleQuiz` |
| Providers | `lib/features/quiz/presentation/quiz_providers.dart` | bank, today's ladder, two actions |
| Race screen | `lib/features/quiz/presentation/quiz_screen.dart` | intro → questions → result |
| Answer tile widget | `lib/features/quiz/presentation/widgets/answer_tile.dart` | 4 calm states, no red X storm |
| Shared deterministic PRNG | `lib/core/utils/stable_random.dart` | one generator for laps **and** quizzes |
| Rules | `firestore.rules` → `laps.quiz.*`, quiz ledger kinds | see §4 |
| Tests | `test/quiz/*.dart` (4 files, 42 cases) + `test/lap/*.dart` (47) | `flutter test` |

**Deliberately not in Phase 3** (each has a home): the coin shop and
hint purchases (Phase 6 — a free child gets 1 × 50-50 and 1 × Skip, and 0 hints,
so nothing is behind a paywall that blocks play), leaderboards (Phase 6),
question images (Phase 8, CDN), server-side grading (Phase 7), spaced
repetition (Phase 5 — it re-uses the same bank).

---

## 2. The ladder, exactly as the spec says

```
Q1 – Q5   easy    10 pts each   → pit stop: 50 guaranteed
Q6 – Q10  medium  20 pts each   → pit stop: 150 guaranteed
Q11 – Q15 hard    40 pts each   → 350 + 50 perfect = 410 XP
```

* one wrong answer (or a timeout) ends the run; **points already earned are
  never taken away** — that is why `LadderState.answer()` passes the segment XP
  into `_finished()` even on the last question
* coins: 2 per correct answer (30) + 15 for finishing + 20 for a perfect run =
  **65 max**, and 410 XP max (`LadderRules.maxXpPerLadder` /
  `maxCoinsPerLadder`, both asserted in `test/quiz/ladder_rules_test.dart`)
* after **Q10** a wrong answer still keeps 150 — the "Champion's Exit" the
  product spec describes
* lifelines: `useFiftyFifty()` hides the two **lowest-indexed wrong** options
  (deterministic, so a resumed run behaves the same), `skip()` moves on without
  paying, `revealHint()` shows the authored hint

Timer: 45 s (class 6–7), 35 s (8–9), 30 s (10+) — `AppConfig.quizSecondsPerQuestion`.
A timeout is scored exactly like a wrong answer, with kinder copy.

---

## 3. Why the ladder is deterministic

`QuizBank.ladder()` seeds `StableRandom(stableHash('$childId|$dateKey|quiz'))`,
shuffles each difficulty tier with a hand-written xorshift PRNG and takes 5 + 5
+ 5. Consequences, all of them wanted:

1. a resume after an app kill shows the **same** ladder — no free reroll
2. the ids written to `pointEvents` are reproducible, so a retry cannot pay twice
3. "Q7 was wrong" bug reports can be replayed exactly
4. SDK upgrades cannot change the draw (no `dart:math` `Random(seed)` ordering
   dependency)

The pool is filtered to `classLevel <= childClass + 1` (current class plus a
little stretch). If a tier is thin — early content days — the closest
difficulties backfill the segment, so a child never sees "no questions today".

Existing bank: 45 questions, every one with `q/options/explain/hint` in **both**
languages, subjects maths 15 / science 15 / social 9 / english 6. Phase 8 grows
this to 100+ per class band from the CDN; the loader does not change.

---

## 4. Writes: two small transactions, no double pay

```
PUT  laps/{childId}_{dateKey}.quiz.{status, score, correctCount, settled}
PUT  pointEvents/{childId}_{dateKey}_quiz_answer_{questionId}
PUT  parents/{uid}/children/{childId}.{xp, coins, level, stats, lastActiveDateKey}
```

* **one transaction per correct answer** (`submitQuizAnswer`) — the UI never
  waits for it; the score on screen is the truth the child sees, the ledger
  catches up in the background
* **one transaction closes the ladder** (`settleQuiz`) — finish bonus
  (+ perfect bonus), `quiz.status = 'finished'`, `quiz.settled = true`
* `quiz.settled` is the day's one-rewarded-ladder latch: after it, any further
  answer or settle call returns with **no awards** (both methods check it first)
* the ledger id contains the question id, so replaying an answer writes nothing
  new (`_commit()` reads the event document first, exactly like Phase 2)
* `score` / `correctCount` are **forward-only** (`_atLeast()`), so a stale client
  cannot lower the day's best

### What the rules enforce (`firestore.rules`)

```
quiz.score        <= previous + 40, and <= 600 (15 × 40)
quiz.correctCount <= previous + 1,  and <= 15
once quiz.settled == true  → score / correctCount / status cannot move
quiz.settled flips once, and only when status == 'finished'
a new lap starts with relaxed/empty quiz fields
```

Ledger kinds added to `awardIsFromEarnTable`:

```
quiz_answer   coins == 2, xp ∈ {10, 20, 40}
quiz_finish   xp == 10, coins == 15
quiz_perfect  xp == 50, coins == 20
```

Day ceilings raised to match the earn table: `laps.xpEarned <= 500`,
`laps.coinsEarned <= 105` (90 + 410 / 40 + 65). *Phase 4 raised these to 600 /
130 once games (30/20) and a practice budget joined the day.* Per-write ceilings: 70 XP,
40 coins (the settle writes 60 XP / 35 coins in one go).

### What this does and does not stop (be honest)

| Attack | Result |
|---|---|
| double tap / retry the same answer | blocked — same event id |
| two devices answering at once | one write wins the event id, the other is a no-op |
| edit the app to send `xp: 999` | blocked — rules compare against the earn table |
| edit the app to send `score: 600` every answer | partially — score is capped at 600 and +40/write, but the **ledger** stays authoritative for XP |
| a teenager extracts `correctIndex` from the bundle | **not blocked in Phase 3** — see §8 |
| replaying yesterday's lap doc | blocked — the doc id contains the date key, and yesterday's child counters only grow |

---

## 5. Data model deltas

`laps/{childId}_{dateKey}` gained:

```jsonc
"quiz": {
  "status": "not_started" | "finished",
  "score": 0,               // in-ladder points (sum of 10/20/40)
  "correctCount": 0,
  "settled": false          // true = today's ladder has been rewarded
}
```

`pointEvents` gained the three kinds above; the document shape is unchanged
(`kind, xp, coins, refId, childId, dateKey, parentUid, streakDay, createdAt`).
The child document needed **no** new fields — `stats.quizzesCompleted` already
existed from Phase 2 (`docs/03-data-model.md` §9 is the quiz amendment).

---

## 6. Screen flow (what a child actually sees)

1. **Intro** — one card: "15 questions, 3 levels, 2 lifelines, one mistake ends
   the run, you keep every point". One big Start button.
2. **Question** — progress bar, question counter, timer pill (seconds + a thin
   draining bar), the question card, four answer tiles, three lifeline chips
   with their remaining counts. No negative feedback while thinking.
3. **Reveal** — the right answer in green, the wrong pick marked calmly, the
   authored **explanation** in the child's language, and Continue. On a pit-stop
   question the card also offers "Take 50 / 150 points and stop".
4. **Result** — trophy or finish flag, score, correct count, today's XP and
   coins, and Done. A failed sync is shown as one line, never a pop-up storm.
5. **Done today** — the card says when the next ladder opens (4:00 am).

---

## 7. How to test on your laptop

### 7.1 Automated (no Firebase, no emulator)

```bash
flutter pub get
flutter analyze
flutter test test/quiz        # 42 cases
flutter test                  # everything (lap + quiz + router + level)
python tool/check_project.py  # offline static checks (rules↔config↔content)
```

Expected quiz highlights:

* perfect run = 350 + 10 + 50 = 410 XP, 65 coins
* wrong on Q1 → 0 points, no win
* wrong on Q11 → 150 points kept
* 50-50 hides exactly two wrong options and never the right one
* a thin bank still yields 15 unique questions
* same child + same day → same 15 ids, twice in a row

### 7.2 On the phone (10 minutes)

1. `flutter run` → Race tab → **Start the ladder**.
2. Answer Q1 deliberately wrong → run ends, "Not this time", your 0 points.
3. New lap day or a second child → answer Q1–Q10 correctly → after Q10 the
   pit-stop button appears → walk away → you keep 150 and the result says so.
4. Third child: go for the perfect run → 410 XP, 65 coins, trophy.
5. Turn on airplane mode, answer a question → the small warning line appears,
   the run still finishes, the score is what you see.
6. Kill the app mid-ladder, reopen → the tab shows "today's ladder is done" or
   the intro, never a second payout.

### 7.3 Rules check without a device (Firebase console → Firestore → Rules Playground)

Path `/laps/{childId}_20261128`, authenticated as the child's parent:

| Attempt | Expected |
|---|---|
| `quiz.score: 610` | deny (cap 600) |
| `quiz.correctCount: 16` | deny (cap 15) |
| `quiz.settled: true` while `status: 'not_started'` | deny |
| second change after `settled: true` | deny |
| `pointEvents/..._quiz_answer_q_e01` with `xp: 30` | deny (not 10/20/40) |
| `pointEvents/..._quiz_finish` with `coins: 30` | deny (must be 15) |

### 7.4 Content check (2 minutes)

```bash
python - <<'PY'
import json
d = json.load(open('assets/content/questions.json', encoding='utf-8'))
qs = d['questions']
assert len(qs) == 45 and len({q['id'] for q in qs}) == 45
for q in qs:
    assert len(q['options']['en']) == 4 == len(q['options']['te'])
    assert 0 <= q['correct'] <= 3
    assert q['q']['te'] and q['explain']['te'] and q['hint']['te']
print('ok', len(qs))
PY
```

---

## 8. Phase 7 will move grading to a callable (the plan, so nothing is a surprise)

Today the bundle contains `correctIndex`. A rooted phone plus 20 minutes of
reverse engineering can read today's answers. The rewards are still bounded
(rules + ledger), so the worst case is a child who knows the answers of a bank
they could also just learn.

The fix, already shaped for:

1. `QuizBank.load()` keeps the questions but strips `correctIndex` when a remote
   flag is on (`AppConfig.quizGradingRemote`).
2. `submitQuizAnswer` becomes `httpsCallable('gradeQuizAnswer')`, which returns
   `{correct, xp}` and writes the ledger **server-side**; `firestore.rules` then
   sets `allow write: if false` on `pointEvents` / `laps.quiz.*`.
3. The client keeps `LadderState` as-is — it already takes `correct` as an
   input to the reveal screen, so only the source of truth changes.

---

## 9. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| Race tab shows "question bank could not load" | `assets/content/` missing from `pubspec.yaml` | it is registered; re-run `flutter pub get` after editing |
| Every child gets the same ladder | `childId` or `dateKey` passed as `''` | check `lapTargetProvider` (needs an active child + auth) |
| Score on screen but XP not growing | answer write failed (offline) | stays visible as the warning line; `settle` still pays the finish bonus |
| Second ladder in one day pays nothing | `quiz.settled` latch working as designed | expected |
| Rules deny a normal answer | `quiz.score` jumped by more than 40 | only possible if two answers were batched into one write — write per answer |
| `Bad state: no element` on `ladder.current` | `LadderState.start` with fewer than 15 questions | the bank loader rejects short banks; check the asset |

---

## 10. Cost check (Spark plan, 50k reads/day free)

One ladder = ~17 transactions. Each transaction reads 2 documents (lap, child)
plus one ledger document per award (≤ 2). So a full day for one child ≈ 40
reads, 25 writes — about **1% of the free tier for 10 children a day**.
The question bank is a bundled asset (0 reads); Phase 8 moves it to Hosting,
which is also free at this size.
