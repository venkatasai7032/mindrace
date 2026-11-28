# Phase 4 — Play: Memory Match, Sequence, Quick Maths

**Goal:** a child opens the Play tab, plays a real 60–90 second brain game, and
earns **15 XP / 10 coins** for the first two *distinct* games of the lap day.
Everything after that is honest practice: it still counts as "played", it just
does not pay.

**No Cloud Functions.** Same design as Phases 2–3: the money decision lives in
pure Dart (`GameRules`), the write is one Firestore transaction, and
`firestore.rules` refuses anything the earn table does not allow.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Game ids + session lengths | `lib/features/games/domain/game_kind.dart` | 3 games, ids whitelisted in rules |
| Money rules (15/10, 2 paid/day) | `lib/features/games/domain/game_rules.dart` | pure Dart, 9 unit tests |
| Memory Match engine | `lib/features/games/domain/memory_board.dart` | pure Dart, 7 unit tests |
| Sequence engine | `lib/features/games/domain/sequence_round.dart` | pure Dart, 9 unit tests |
| Quick Maths engine | `lib/features/games/domain/quick_maths_round.dart` | pure Dart, 8 unit tests |
| Ledger write | `lib/features/lap/data/lap_repository.dart` → `completeGame` | 1 transaction, paid or practice |
| Providers | `lib/features/games/presentation/game_providers.dart` | seed, paid-sessions-left, action |
| Hub | `lib/features/games/presentation/games_screen.dart` | 3 tiles, "N paid sessions left" |
| Game screens | `lib/features/games/presentation/play/*` | memory, sequence, quick maths |
| Result card | `lib/features/games/presentation/widgets/game_result_card.dart` | one shape for all three |
| Rules | `firestore.rules` → `game_played`, `laps.game.*` | see §4 |
| Tests | `test/games/*.dart` (4 files, 33 cases) | `flutter test test/games` |

**Deliberately not in Phase 4** (each has a home): Brain Score aggregation and
its history (Phase 7 analytics), leaderboards (Phase 6), adaptive difficulty
beyond the class band (Phase 7), ad/nudge hooks (Phase 6).

---

## 2. The three games

### Memory Match — 6 pairs, 90 s
Twelve cards, six pairs, deterministic from `stableHash(childId|dateKey|game|memory)`.
Tap to flip; a matching pair stays open, a wrong pair stays visible for 800 ms
then closes. Score = pairs found × 10. No penalty for a slow brain.

### Sequence — 4 pads, 3 → 12 steps, 120 s
The app flashes a growing pattern; the child repeats it. **One miss is forgiven
at the start** (reset to step 1, life consumed) so a stray tap does not end a
6-year-old's game; from the second miss the run ends. Score = levels completed.

### Quick Maths — 10 questions, 60 s
Operations by class: 6 → `+ −`, 7 → `+ − ×`, 8+ → `+ − × ÷` with wider operands.
Four multiple-choice answers (no keyboard on a cheap phone). Subtraction never
goes negative, division is always exact, and the three wrong answers are
plausible near-misses (±1, ±2, ±3, ±10) so guessing does not pay.

---

## 3. Money: exactly two paid sessions a day

```dart
xp   = GameRules.xpFor(paidToday: lap.gamePaidKinds.length,
                       alreadyPaidKind: lap.gamePaidKinds.contains(kind.id));
coins = GameRules.coinsFor(...);            // 15 XP / 10 coins, or 0
```

* at most **two distinct** game kinds pay per lap day (spec §9, free tier)
* replaying a kind that already paid is practice (no ledger line at all)
* practice sessions still bump `laps.game.sessions` (≤ 12/day) so effort is visible
* `gameBestScore` keeps the day's best score for the hub/analytics

The UI never decides money: the game screens send only `gameId` + `score`.

---

## 4. Writes and rules

```
PUT  laps/{childId}_{dateKey}.game.{status, sessions, paidKinds, bestScore}
PUT  pointEvents/{childId}_{dateKey}_game_played_{gameId}   (paid sessions only)
PUT  parents/{uid}/children/{childId}.{xp, coins, level, stats.gamesPlayed, lastActiveDateKey}
```

Rules added:

```
game.sessions  <= previous + 1        and <= 12
game.paidKinds <= previous + 1 entry  and <= 2
game.paidKinds hasAll(previous)  hasOnly(['memory','sequence','quick_maths'])
game.bestScore <= 600
awardIsFromEarnTable: kind 'game_played' → xp == 15 && coins == 10
lap day ceilings raised to 600 XP / 130 coins
(tasks 90 + quiz 410 + games 30 + practice 40 = 570; 40 + 65 + 20 = 125)
```

Because the ledger id contains the game id, a retried write cannot pay twice,
and a *third* game writes no ledger line at all.

### What this does not stop (be honest)

A modified APK could call the "first two paid games" logic on a fake `score`
(a high score is not money — `bestScore` is capped at 600 and only feeds
analytics), or play the same game on two phones at the same second (one write
wins the ledger id). Neither mints coins beyond two sessions.

---

## 5. Data model deltas

`laps/{childId}_{dateKey}.game` is now:

```jsonc
"game": {
  "status": "not_started" | "done",
  "sessions": 2,                       // every session today
  "paidKinds": ["memory", "quick_maths"],  // ≤ 2, no duplicates
  "bestScore": 60
}
```

Child `stats.gamesPlayed` increments per session (paid or practice).
No new collection. `docs/03-data-model.md` §4 carries the Phase 4 amendment.

---

## 6. How to test on your laptop

### 6.1 Automated

```bash
flutter pub get
flutter analyze
flutter test test/games     # 33 cases
flutter test                # all 153
python tool/check_project.py
```

Highlights: a board clears for 60; a wrong pair blocks further flips until it is
resolved; one forgiven miss in Sequence; a 200-question maths round always draws
all four operations; the second paid session is the last one that pays.

### 6.2 On the phone (8 minutes)

1. Play tab → "2 paid sessions left today" → play **Memory Match** to the end →
   result card shows +15 XP / +10 coins.
2. Back to the hub → the Memory tile is now ticked ("✔"), "1 paid session left".
3. Play **Quick Maths** → pays. Play **Sequence** → result card says *practice*
   (no coins), and `laps.game.sessions` went up.
4. Play Memory again → practice. Nothing in the ledger for it.
5. Kill the app mid-game → reopening starts a fresh session (nothing is written
   until a game finishes — a half game pays nothing).
6. Airplane mode → finish a game → the warning line appears, no XP; the next
   online session still pays (the ledger is idempotent, not lost).

### 6.3 Rules Playground checks

| Attempt | Expected |
|---|---|
| `game.paidKinds: ['memory','sequence','quick_maths']` | deny (max 2) |
| `game.paidKinds: ['chess']` | deny (not whitelisted) |
| `game.sessions: 13` | deny |
| `pointEvents/..._game_played_memory` with `coins: 15` | deny (must be 10) |
| `pointEvents/..._game_played_chess` | deny (`refId` not whitelisted — the rule checks `hasOnly`) |

---

## 7. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| Every game says "practice" | the child already played two kinds today | expected; a new lap day resets at 4:00 am IST |
| Result card shows 0 XP but no warning | practice session | by design (`practiceOnly` copy) |
| Sequence never shows a pattern | timer finished before the first flash | check `_showSequence()` is awaited after `initState` |
| Memory board identical every day | `dateKey` empty (no active child) | the router should not let the Play tab render without a child |
| Rules deny a second paid game | `paidKinds` grew by more than one | one game = one write; never batch two sessions |

---

## 8. Cost

One game session = 1 transaction (2 reads + 1–3 writes). Twelve sessions in a
day is still ~24 reads — negligible against the 50k/day free tier. The games
themselves are pure client-side: no content downloads, no images.
