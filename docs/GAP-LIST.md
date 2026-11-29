# GAP-LIST — spec vs code, 29 Nov 2026

Every row was checked against `lib/` or `firestore.rules` in this repo, not against a phase
doc's claim. Where a doc says "done" and the code says otherwise, the code wins and the note
says so.

**Who can finish:** `agent` = code + tests in this repo, no external service.
`Blaze` = needs Cloud Functions / a paid Firebase plan. `human` = a person, money or a legal
read is required (store listing, reviewer, emulator run, device).

## P0 — a beta user hits this in week one

| # | Feature | Spec | Code status | Who | Priority |
|---|---|---|---|---|---|
| 1 | Daily reminder (07:30 / last call 20:30) | 00-product-spec §5 timetable; PHASE5 SRS notification | **done except the OS adapter** — IST-pinned `ReminderPlan` (15 cases), `ReminderController` refuses to claim "on" when the platform refuses, `NoopReminderScheduler` is the default. Wiring: `docs/RELEASE-BUILD.md` §4 | agent (adapter) + human (Android 13 prompt on a device) | P0 |
| 2 | Revision due-card notification | 00-product-spec §5, SRS | **blocked by a product decision** — the same 1001/1002 id scheme can carry it, but revision due-cards only exist once `SrsCard` has a due date per topic; nothing schedules it today | agent (after the SRS due-date exists) | P0 |
| 3 | `learners/**` rules | V2-JOURNEYS §3.1 shape B | **done** — owner-only block, immutable 18+ declaration, forward-only `topicStats`; 18 cases in `test/rules/learners.rules.test.js` (not yet executed) | agent (run them on a laptop) | P0 |
| 4 | topicStats persistence | V2 §3.5 + V2.4 note | **half done** — `TopicStatsRepository` (incremental writes, clamped read) ships behind `selfServeLearnerEnabled`; the PARENT path still uses the device-local store because a child has no `learners/{uid}` document | agent (needs the `parents/**` collection decision) + human (say yes/no to that collection) | P0 |
| 5 | `ssc_gd` pack selectable in the picker | V2.7 | **partially ship-able** — pack validates, but `sharedBank` is a declaration only, so 3 of its 4 topics have no questions | agent (hide it) / agent (merge banks in the loader) | P0 |
| 6 | Loading / empty / error states on the V2 screens | 02-screen-inventory (every screen lists all three) | **done** — `AsyncStateView` (loading / empty / error + retry) applied to readiness, placement, session and explain-back | agent | P0 |
| 7 | Release build config (signing, minSdk, permissions) | PHASE9 §6 release train | **missing** — `android/` is not in git; no signing, no `minSdk`, no `INTERNET`/notification manifest notes | agent (docs) + human (keystore, `flutter create .`) | P0 |
| 8 | Launcher icon + splash config | PHASE9, brand guide | **missing** — no `flutter_launcher_icons` / `flutter_native_splash` config, no icon PNGs (founder supplies) | agent (config) + human (artwork) | P0 |

## P1 — expected, but a beta can start without it

| # | Feature | Spec | Code status | Who | Priority |
|---|---|---|---|---|---|
| 9 | Local notification scheduling behind the 04:00 IST clock | LapDay rule | **done in the pure layer** — `ReminderPlan.istDayKey` / `nextAtIst` use the same 04:00 IST boundary as `LapDay`; the OS adapter is the only gap (see row 1) | agent | P1 |
| 10 | Settings: notification time, help/about row, version | PHASE1 / settings screen | **done** — language ✅, PIN ✅, privacy ✅, about ✅, reminder row with an honest refusal snackbar ✅, help/FAQ row ✅ | agent | P1 |
| 11 | Help / about screen | 02-screen-inventory | **done** — `/me/help`: how the day works, 4 FAQ expansions (offline, XP cap, data, the goal) and the two honest limits (no AI grading, no guarantee). Text only, so it works offline | agent | P1 |
| 12 | "Coming soon — notify me" counter | V2 §3.2 | **done** — `goalInterests/{uid}_{goalId}`, create-once (a second tap is refused, so demand cannot be inflated), rules + 10 cases; no rollup document by design (an aggregate needs a Blaze trigger) | agent (needs a rules block for `goalInterest/{goalId}`) | P1 |
| 13 | Offline behaviour statement + test | 03-data-model, content loader | **done** — the banner states it, and `OfflineNotice` derives it from Firestore's `isFromCache` (the data's answer, not the radio's). The content loader was already bundled-first | agent | P1 |
| 14 | Error/empty state audit for the school screens | 02-screen-inventory | **mostly done** — track/learn/me have banners; quiz has an error screen. Not audited end-to-end here | agent | P1 |
| 15 | `ssc_gd` shared-bank runtime merge | V2-CONTENT-SCALE §2.1 | **missing** — `GoalPackRepository` loads one folder | agent | P1 |
| 16 | App icon/splash doc + brand font bundling | PHASE1 step 8 | **config written, artwork missing** — `docs/RELEASE-BUILD.md` §5 has the exact `flutter_launcher_icons` / `flutter_native_splash` blocks; the three PNGs and the font files must come from the founder, so the generators are deliberately not run | human (artwork + font licence) | P1 |

## P2 — after beta

| # | Feature | Spec | Code status | Who | Priority |
|---|---|---|---|---|---|
| 17 | Class-wise / weekly leaderboard | 00-product-spec §4 "Race your class" | **missing by design** — PHASE6 §5 says no leaderboard exists; V2-JOURNEYS §8 bans it for V2 | Blaze (+ a product decision) | P2 |
| 18 | Weekly Grand Race (Sat 18:00, FCM) | 00-product-spec §5 | **missing by design** — needs FCM + a server tick | Blaze | P2 |
| 19 | Server-side grading / receipt verification | PHASE7, PHASE11 §5 | **missing** — client-side entitlement, documented as a known risk | Blaze | P2 |
| 20 | Teacher dashboard | PHASE11-TEACHER | **flag-off** (`teacherEnabled = false`), blocked on a legal answer | human (lawyer) | P2 |
| 21 | Premium receipt verification (R1–R3) | PHASE11-BILLING §5 | **flag-off** (`premiumEnabled = false`) | Blaze | P2 |
| 22 | 18+ self-serve learner | V2 §3.1 shape B | **flag-off** (`selfServeLearnerEnabled = false`) — screen + deletion path exist | human (Play review + legal) | P2 |
| 23 | Push notifications that shame / rank children | PHASE10 §"will not do" | **correctly absent** — do not add | — | — |

## Notes that are not rows

- **`computeRedirect` was not extended for goals.** Goals hang off the Me tab, so the router
  function and its 8 tests are untouched. A "no goal → /goal" step is a product choice, not a bug.
- **Firestore rules were not edited at all before this round.** The earn table, consent flow and
  existing `parents/**` matchers are untouched; `rules` additions are new `learners` and
  `goalInterest` blocks only.
- **Nothing here is compiled.** 455 Dart cases counted, 0 executed. This table describes what the
  CODE is, not what the app does.


## Round 5 — what changed, and what is left

Closed in this round (each with tests, nothing executed here — see below):

| Row | What shipped |
|---|---|
| 1, 9 | `ReminderPlan` (IST-pinned, 15 cases) + `ReminderController` + `NoopReminderScheduler` + Settings row + `docs/RELEASE-BUILD.md` §4 |
| 3 | `learners/**` rules + 18 cases (immutable 18+ declaration, forward-only `topicStats`) |
| 4 | `TopicStatsRepository` (incremental writes, clamped read) behind `selfServeLearnerEnabled` |
| 6 | `AsyncStateView` on readiness / placement / session / explain-back |
| 10, 11 | Settings reminder + help rows; `/me/help` with FAQ and the two honest limits |
| 12 | `goalInterests` write-once counter + rules + 10 cases + 3 Dart cases |
| 13 | `OfflineNotice` from `Firestore.isFromCache` |
| 16 | Icon/splash + signing + minSdk + permission list in `docs/RELEASE-BUILD.md` |

Still open, and honestly so:

* **The OS notification adapter** (row 1). Six steps are written down; they need a machine with
  a Flutter SDK. Not a design gap — a dependency that cannot be compiled in this sandbox would
  have turned into a first-launch crash.
* **The parent path for topicStats** (row 4). This needs a product decision, not code: does a
  child's counters live under `parents/{uid}/children/{cid}/topicStats`, or does the parent
  account get a `learners` document too? Whichever you pick changes the rules block, and the
  rules are the thing that must not be guessed.
* **Row 2 (revision due-card)** is blocked by the SRS having no per-topic due date. A
  notification for a card that does not exist yet would be a false promise.
* **Row 15 (`ssc_gd` shared-bank merge)** is a loader change; the pack is hidden until it lands,
  which is why the picker does not advertise it.

### Not executed

`flutter test` was never run in this sandbox (no Flutter SDK), and the rules suites were never
run (no Java/emulator). Every Dart expectation was hand-calculated; the rules cases were written
against the rule text and will need one review pass on a laptop. That is rows 1–16's remaining
risk, and it is one command each:

```bash
flutter test                                   # 455 cases
cd test/rules && npm install && npm test       # 53 cases (18 learners + 10 interests + 25 existing)
```
