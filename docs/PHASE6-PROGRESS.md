# Phase 6 — Levels, badges, Pit Stop Pass

**Goal:** the child can see how far they have come (rank), what they have
collected (badges), and spend coins on the one thing that actually helps — a
streak freeze. No shop full of cosmetics yet (Phase 11), no leaderboard that
cannot be trusted yet (Phase 7), no push notifications that need a server
(Phase 7).

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Rank card | `lib/features/profile/presentation/widgets/rank_card.dart` | level name, progress, XP to next, "levels are never lost" |
| Badge catalogue (11) | `lib/features/progress/domain/badge.dart` | pure Dart, 9 unit tests |
| Badge shelf | `lib/features/profile/presentation/widgets/badge_grid.dart` | earned / locked + progress |
| Pit Stop Pass rules | `lib/features/progress/domain/pit_stop_pass.dart` | pure Dart, 5 unit tests |
| Streak freeze | `lib/features/lap/domain/streak_rules.dart` | one missed day covered by a pass |
| Free pass at 7 days | `lib/features/lap/domain/lap_engine.dart` | +1 pass every 7th consecutive lap, max 2 |
| Coin sink (buy) | `lap_repository.dart` → `buyPitStopPass` | 150 coins, 1 transaction, ledger `pass_purchase` |
| Providers | `lib/features/progress/presentation/progress_providers.dart` | badge snapshot + buy action |
| Me screen | `lib/features/profile/presentation/me_screen.dart` | rank + badges + pass card |
| Rules | `firestore.rules` → child coins may burn 150 for exactly +1 pass | see §4 |
| Tests | `test/progress/*` (14 cases) + `test/lap/streak_pass_test.dart` (9) | `flutter test` |

---

## 2. Badges are derived, never stored

There is **no `badges` collection**. Every badge is computed from counters the
app already keeps (`laps`, `streakLongest`, `quizzesCompleted`, `gamesPlayed`,
`xp`), so:

* nothing to write, nothing to retry, nothing to forge
* a hand-edited document cannot invent a badge (it would have to fake the
  counters, which the rules already bound)
* adding a badge later needs no migration — just a new entry in `Badges.all`

| Badge | Metric | Target |
|---|---|---|
| First lap / 7 laps / 30 laps | laps | 1 / 7 / 30 |
| 3-day / 7-day / 30-day streak | longest streak | 3 / 7 / 30 |
| 10 / 50 ladders | quizzes completed | 10 / 50 |
| 10 games | games played | 10 |
| Driver / Champion | lifetime XP | 1,000 / 5,000 |

---

## 3. Pit Stop Pass (the only functional coin sink)

| Rule | Value | Why |
|---|---|---|
| Price | 150 coins | ≈ four good days of earning |
| Hold | max 2 | a pass is a safety net, not a stockpile |
| Covers | exactly **one** missed lap day | a pit stop, not a time machine |
| Free | every 7th consecutive lap | keeps long streaks alive without coins |
| Consumed | automatically on the next completed lap | no manual "use" button to forget |

Implementation is two pure functions plus one transaction:

```dart
// freeze decision (StreakRules)
missedDays = LapDay.daysBetween(lastLapDateKey, lapDateKey) - 1;
if (missedDays == 1 && passes > 0) { streak + 1; passes - 1; }

// free pass (LapEngine, on lap completion)
if (PitStopPass.earnsFreePass(newStreak)) passes = min(passes + 1, 2);
```

---

## 4. Rules (the money part)

The child document has always been *monotonic* (`xp` and `coins` may only grow).
Buying a pass is the single exception, and it is written as narrowly as possible:

```
coins == previous.coins - 150
  AND streak.passes == previous.streak.passes + 1
  AND previous.streak.passes < 2
```

plus `streak.passes <= 2` for every write, and a ledger line
`kind: 'pass_purchase', xp: 0, coins: -150`. Nothing else in the app can lower
`coins`, and `awardIsFromEarnTable` refuses any other negative amount.

### A bug this phase caught

The `pointEvents` create rule still whitelisted only the Phase 2 kinds
(`task`, `lap_bonus`, `streak_bonus`). Quiz, game and practice ledger lines
would have been **denied in production** even though every unit test passed.
Fixed here, and `tool/check_project.py` now greps every `kind*` constant in
`lap_engine.dart` and fails if one is missing from the rules whitelist.

---

## 5. Why the leaderboard, Weekly Grand Race and FCM are **not** in this phase

This is a deliberate, documented deviation from the roadmap row "Levels, badges,
leaderboard, Weekly Grand Race":

| Feature | Why it waits for Phase 7 |
|---|---|
| **Leaderboard** | every score would be written by the child's own device; with no server validation a single modified APK takes first place and the board becomes a joke. It needs the Phase 7 callable + weekly aggregation. A public child ranking also needs an opt-in and a nickname-only rule — a compliance decision that should be made with the lawyer checklist, not squeezed in. |
| **Weekly Grand Race** | needs a server-issued session, a 25 s/question clock the client cannot fake, one-attempt enforcement and timing-anomaly flags. None of that exists without Functions. |
| **FCM push** | sending to a topic requires a server (Functions), and a children's app needs quiet hours + DO_NOT_DISTURB first. Shipped as *no dead toggle* rather than a switch that does nothing. |

What **is** ready for them: the weekly score is already derivable from
`laps.xpEarned` (one document per day per child), the counters live on the child
document, and `docs/03-data-model.md` already describes the `weeklyScores`
shape.

---

## 6. How to test on your laptop

### 6.1 Automated

```bash
flutter test test/progress                   # 14 cases
flutter test test/lap/streak_pass_test.dart  # 9 cases
flutter test                                 # all 205
python tool/check_project.py                 # includes the ledger-kind guard
```

Highlights: a one-day gap with a pass continues the streak and spends exactly
one pass; a two-day gap never spends one; the 7th consecutive lap hands over a
free pass and the shelf never exceeds two; a brand-new racer has zero badges.

### 6.2 On the phone (5 minutes)

1. Me tab → Rank card shows you level and XP to the next rank.
2. Badge shelf → "1 of 11 earned" after your first lap.
3. Pit Stop Pass card → with fewer than 150 coins the button is disabled and
   says "Not enough coins yet".
4. Earn 150 coins (a few days of laps, or temporarily set the Firestore `coins`
   field by hand in the console for the test) → Buy → the card shows "1 of 2" and
   the coin total drops by exactly 150.
5. Skip a day (or move the phone clock forward two days) → complete today's lap
   → the streak **continues** instead of resetting, and the pass count is 0.
6. Skip two days → the streak resets even with a pass held.

### 6.3 Rules Playground

| Attempt | Expected |
|---|---|
| child update `coins: previous - 100` | deny (only −150 exists) |
| child update `coins: previous - 150` without `passes + 1` | deny |
| child update `passes: 3` | deny |
| `pointEvents/..._pass_purchase_pitstop` with `coins: -50` | deny |
| `pointEvents/..._quiz_answer_x` with `xp: 30` (2nd check) | deny |

---

## 7. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| "Not enough coins yet" with 150+ coins | passes already at 2 | expected — the hold cap |
| Buying twice in one day | ledger id is one per day | expected (idempotent) |
| Streak reset despite a pass | the gap was 2+ days | by design |
| `buyPitStopPass` throws `permission-denied` | rules not deployed after this phase | `firebase deploy --only firestore:rules` |
| Badge count stuck | `stats.*` not written by the older build | badges read the same fields the engine writes; re-run a lap |

---

## 8. Cost

The shop is one read + one write per purchase, plus one settings-free read of the
child document already open on the Me tab. Badges cost nothing: they are computed
in memory from data the screen already has.
