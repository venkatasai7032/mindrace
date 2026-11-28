# Phase 2 — Track (Home) + Daily Tasks + streak + points engine

**Goal:** a child can open the app, see today's lap, tick three real habits, earn
XP/coins **exactly once**, and end the day with a streak that survives a 3G
reconnect, a double tap, or a phone restart.

**No Cloud Functions.** Blaze plan is off the table for now, so the reward maths
runs on the device inside a Firestore transaction and the **security rules act as
the referee** (fixed amounts, forward-only lap, append-only ledger). Section 6
explains exactly how this moves to Functions later without touching client data.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Lap day maths (04:00 IST, dateKey) | `lib/features/lap/domain/lap_day.dart` | pure Dart, 14 unit tests |
| Streak state machine | `lib/features/lap/domain/streak_rules.dart` | pure Dart |
| Earn table + caps + ledger lines | `lib/features/lap/domain/lap_engine.dart` | pure Dart, 15 unit tests |
| Lap document model | `lib/features/lap/domain/lap_state.dart` | pure Dart, defensive parsing |
| Child totals model | `lib/features/lap/domain/child_progress.dart` | pure Dart |
| Habit content (10 tasks, te + en) | `assets/content/daily_tasks.json` | content, not UI strings |
| Deterministic task picker | `lib/features/lap/data/daily_task_catalog.dart` | same child+day → same 3 tasks forever |
| Firestore transaction | `lib/features/lap/data/lap_repository.dart` | lap + ledger + child, atomically |
| Providers | `lib/features/lap/presentation/lap_providers.dart` | live lap, today's key, action |
| Track screen (rewritten) | `lib/features/track/presentation/track_screen.dart` | ring, streak, week dots, XP bar, habit ticks |
| Daily Tasks screen | `lib/features/track/presentation/tasks_screen.dart` | `/track/tasks`, bottom bar stays |
| Ring widget | `lib/features/track/presentation/widgets/lap_progress_ring.dart` | hand-painted, no chart package |
| Task tile widget | `lib/features/track/presentation/widgets/task_tile.dart` | shared by both screens |
| Rules | `firestore.rules` → `laps`, `pointEvents`, child counters | see §4 |
| Tests | `test/lap/*.dart` (4 files, 47 cases) | run with `flutter test` |

**Deliberately not in Phase 2** (each has a home):
quiz + game components (Phase 3/4), badges (Phase 6), leaderboard (Phase 6),
Pit Stop Pass / Comeback Bonus (Phase 6 — needs the coin shop), FCM nudges
(Phase 6), analytics events (Phase 7), parent-confirmed task bonus (Phase 9 —
needs the parent-locked review screen).

---

## 2. The day: 04:00 IST, no exceptions

```dart
lapClock(now) = (now.toUtc() + 05:30) - 04:00   // its calendar date == dateKey
```

| Moment (IST) | dateKey | Why |
|---|---|---|
| 23:30 on the 28th | `20261128` | normal evening |
| 00:30 on the 29th | `20261128` | late-night study still counts for the 28th |
| 03:59 on the 29th | `20261128` | same |
| 04:00 on the 29th | `20261129` | new lap starts |

A `StreamProvider` re-emits the key at the next boundary, so a phone left open
overnight rolls over to the new lap on its own.

⚠️ **Known limitation:** `dateKey` is computed on the device. A child who changes
the phone clock can claim yesterday's/tomorrow's lap. Every ledger row carries
`createdAt = request.time` (server), so the anomaly is *detectable and
auditable*, and Phase 7 moves `dateKey` to the server. Worth fixing before beta,
not worth a Blaze plan today.

---

## 3. Points, exactly as the spec says

Earn table rows used in Phase 2 (`docs/00-product-spec.md` §7.1):

| Action | XP | Coins | Cap | Enforced by |
|---|---|---|---|---|
| Daily task completed | 10 | 5 | 3 / day | task id can only be added once; lap holds exactly 3 ids |
| Lap complete bonus | 25 | 25 | 1 / day | `bonusAwarded` flips once, only with `status: complete` |
| Streak bonus | `5 × min(streak, 7)` | 0 | 1 / day | paid only on the transition into `complete` |

Max day in Phase 2 = `3×10 + 25 + 35 = 90 XP` and `3×5 + 25 = 40 coins`. The rules
hard-code those ceilings (`xpEarned <= 90`, `coinsEarned <= 40`) — if someone
raises an award in `AppConfig` without touching the rules, the write is rejected
and `test/lap/lap_engine_test.dart` ("worst-case single write matches the
Firestore rules ceiling") fails first.

**Lap completion in Phase 2 is 3 tasks.** `AppConfig.lapRequiresQuizAndGame` is
`false` because the quiz (Phase 3) and games (Phase 4) do not exist yet. Flip it
to `true` in Phase 3: every ring, streak rule and lap rule then requires
"tasks + quiz + game" with no other code change. (Beta streaks earned before the
flip were tasks-only — reset them once at that point.)

### Streak rules implemented

| Situation | Result |
|---|---|
| first ever lap | `current = 1` |
| consecutive lap day | `current + 1` |
| same lap day twice | no change (idempotent) |
| a missed day | `current = 1`, `longest` kept |
| any lap | `longest = max(longest, current)`, `stats.laps + 1` |

---

## 4. Security model (read this before changing a rule)

Three layers, one truth:

```
LapEngine (Dart)  →  computes the awards
LapRepository     →  writes lap + ledger + child in ONE transaction
firestore.rules   →  refuses anything that does not match the earn table
```

**`laps/{childId}_{dateKey}`**
* create: owner only, id = `childId + '_' + dateKey`, exactly 3 task ids, all
  counters and `bonusAwarded` at zero, `createdAt == request.time`
* update: owner only; `tasks.ids` frozen; `completedIds` may only grow, by ≤ 1
  per write, and only with ids from the day's list; `xpEarned`/`coinsEarned`
  bounded; `status: complete` requires 3/3; `bonusAwarded` may only flip together
  with completion
* delete: never

**`pointEvents/{eventId}`** (append-only ledger)
* id must equal `childId_dateKey_kind_refId` (deterministic ⇒ a retried write is
  a no-op instead of a second payment)
* `kind` ∈ `task | lap_bonus | streak_bonus`
* amount must match the earn table exactly: task `10/5`, lap `25/25`, streak
  `0 coins, xp ∈ {5,10,…,35}`
* `source == 'client_txn'`, `createdAt == request.time`
* update/delete: never

**Child counters** (in `parents/{uid}/children/{cid}`)
* may only grow, and at most one lap's worth per write:
  `xp ≤ xp+70`, `coins ≤ coins+30`, `streak.current/longest ≤ +1`
* `parentUid` can never change

### What this does and does not stop (be honest)

| Attack | Result |
|---|---|
| Double tap / retry / offline replay | ✅ blocked (deterministic ids + lap state) |
| "Client says 10,000 XP" | ✅ blocked (rules bound the delta, ledger amount is fixed) |
| Claiming the lap bonus twice | ✅ blocked (`bonusAwarded` + status) |
| Marking 4 tasks | ✅ blocked (3 ids per lap, additions only) |
| A modified APK looping the transaction to mint 70 XP a minute | ⚠️ **not** blocked — rules bound *each* write, not the rate. Detection: Phase 7 nightly reconciliation (`sum(pointEvents.xp)` vs `children.xp`) + anomaly alerts. Real fix: Functions. |
| Changing the device clock to farm days | ⚠️ not blocked (see §2) |

Nothing here is a money risk — XP/coins are never cash, and the leaderboard
(Phase 6) writes its own `weeklyScores` from the lap events.

---

## 5. Data model deltas

```
laps/{childId}_{dateKey}
  lapId, parentUid, childId, dateKey, classLevel, medium,
  tasks { ids[3], completedIds[], total, points },
  quiz  { status: 'not_started'|'done', points },
  game  { status: 'not_started'|'done', sessions },
  status: 'open'|'complete', bonusAwarded, xpEarned, coinsEarned,
  createdAt, updatedAt, completedAt?

pointEvents/{childId}_{dateKey}_{kind}_{refId}
  eventId, parentUid, childId, dateKey, kind, refId,
  xp, coins, streakDay, source: 'client_txn', createdAt

parents/{uid}/children/{cid}   (existing doc, new writable fields)
  xp, coins, level, streak{current,longest,lastLapDateKey,passes},
  stats{laps,quizzesCompleted,gamesPlayed}, lastActiveDateKey
```

No new composite indexes are needed: every read is a single document by id.

---

## 6. Moving this to Cloud Functions later (the migration is boring, on purpose)

1. Port `LapEngine` + `StreakRules` to TypeScript (they are already pure
   functions with no Flutter imports).
2. Add a callable `awardTask({childId, dateKey, taskId})` that reads the lap,
   runs the port, writes the same three documents in a transaction with
   `source: 'server'` and `dateKey` from `request.time`.
3. In `firestore.rules`: `allow write: if false` for `laps` and `pointEvents`,
   and remove `xp/coins/level/streak/stats` from the child update allow-list.
4. Ship a client build that calls the callable (bump a Remote Config flag to
   move users gradually).

Because the document shapes and the ids do not change, **no data migration is
needed**: old client-written rows and new server-written rows sit side by side,
and the Phase 7 reconciliation already treats the ledger as truth.

---

## 7. How to test on your laptop

### 7.1 Automated (no Firebase, no emulator)

```bash
flutter pub get
flutter analyze          # expect: No issues found
flutter test             # expect: 31 old + 47 new = 78 passing
python3 tool/check_project.py
```

The new tests cover: 04:00 boundary (both sides + UTC input), countdown to the
next lap, streak increment / reset / idempotency / month rollover, bonus cap at
7 days, task amounts, duplicate-task no-op, lap bonus paid once, ledger sums
equal child totals, deterministic golden task pick, Telugu content present, and
"worst case == rules ceiling".

### 7.2 On the phone (10 minutes)

1. `firebase deploy --only firestore:rules` (rules changed — the app will get
   `permission-denied` until you do).
2. `flutter run`, sign in, land on **Track**.
3. Expect: ring `0/3`, "Start your streak today", week strip with today ringed.
4. Tap a habit row → row turns green with a check, snackbar `+10 XP · +5 coins`,
   header XP and coins go up, ring moves to `1/3`.
5. **Tap the same row again** → nothing happens (it is already done, the card is
   no longer tappable) — the ledger must still show one `task` row.
6. Tap the third habit → snackbar, ring `3/3`, card turns into "Lap complete",
   streak pill goes to `1`, week strip fills today's dot, "Lap complete!"
   banner appears on the Tasks screen.
7. Open **Tasks** from the button → same three habits, all ticked, green
   celebration card with "+25 XP lap bonus added".
8. Kill the app, reopen → still complete, streak 1 (nothing re-paid; check
   Firestore: `pointEvents` should have exactly **5** documents: 3 task + 1 lap
   bonus + 1 streak bonus).
9. Firebase console → `parents/{uid}/children/{cid}` → `xp` should equal the sum
   of `pointEvents.xp`.

### 7.3 Rules check without a device (Firebase console → Firestore → Rules Playground)

Simulate, authenticated as the parent uid:

| Simulate | Path | Expected |
|---|---|---|
| `create` | `laps/{cid}_20261128` with `xpEarned: 50` | ❌ denied (must be 0) |
| `create` | `pointEvents/{cid}_20261128_task_t1` with `xp: 999` | ❌ denied (earn table) |
| `create` | `pointEvents/{cid}_20261128_task_t1` with `xp: 10, coins: 5` | ✅ allowed |
| `update` | child doc with `xp: xp + 500` | ❌ denied (bound) |
| `update` | child doc with `xp: xp + 10` | ✅ allowed |
| `update` | `laps/...` removing a completed id | ❌ denied |

### 7.4 Day-boundary sanity (2 minutes, no waiting a day)

Temporarily override the clock in a scratch test, or simply check the maths:

```dart
// test/lap/lap_day_test.dart already proves this — no device needed.
LapDay.keyFor(DateTime.utc(2026, 11, 27, 22, 29)); // 03:59 IST on the 28th
```

---

## 8. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| `permission-denied` on every tick | old rules still deployed | `firebase deploy --only firestore:rules` |
| `permission-denied` only on the lap bonus | `xpEarned` above 90 / `coinsEarned` above 40 | you changed an award in `AppConfig`; update the rule ceilings too |
| `unavailable` on a tick | Firestore transactions need the network | retry when back online (deliberate: no offline replay, would double-pay) |
| Snackbar shows "Something went wrong" repeatedly | rules mismatch — check the exact rejection in Logcat (`PERMISSION_DENIED`) | compare `PodEvent` shape with §4 |
| Ring stuck at `0/3` but tasks ticked | lap listener error (rules on a missing doc) | ensure the `read` rule keeps `resource == null ||` |
| Tasks never appear | asset not registered | `flutter pub get` after `pubspec.yaml` change; check `assets/content/daily_tasks.json` exists |
| Telugu tasks show English | `languageCode` is not `te` | Settings → language toggle; the JSON carries both |
| `flutter test` fails at golden pick | picker algorithm changed | do not change it casually — laps in progress would no longer match their ids |

---

## 9. Cost check (Firebase Spark, 50k reads/day free)

One lap day for one child: 1 lap read + 1 child read (transaction) + 3 writes ×
(1 lap read + 1 child read + 1–3 ledger reads). ≈ **12 reads, 8 writes** per
completed day. A child playing daily for a month ≈ 360 reads — 100+ children fit
inside the free tier. Phase 7's reconciliation job is what will eventually need
Blaze.
