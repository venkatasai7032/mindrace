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
| 1 | Daily reminder (07:30 / last call 20:30) | 00-product-spec §5 timetable; PHASE5 SRS notification | **missing** — no `flutter_local_notifications` dependency, no scheduling code | agent + human (Android 13 notification permission prompt on a device) | P0 |
| 2 | Revision due-card notification | 00-product-spec §5, SRS | **missing** (same dependency) | agent + human | P0 |
| 3 | `learners/**` rules | V2-JOURNEYS §3.1 shape B | **missing** — `firestore.rules` has zero matches for `learners`; catch-all denies, so the 18+ path cannot write even if the flag flipped | agent | P0 |
| 4 | topicStats persistence | V2 §3.5 + V2.4 note | **stub** — device-local JSON in SharedPreferences, wiped by reinstall | agent (rules + repository behind `selfServeLearnerEnabled`) | P0 |
| 5 | `ssc_gd` pack selectable in the picker | V2.7 | **partially ship-able** — pack validates, but `sharedBank` is a declaration only, so 3 of its 4 topics have no questions | agent (hide it) / agent (merge banks in the loader) | P0 |
| 6 | Loading / empty / error states on the V2 screens | 02-screen-inventory (every screen lists all three) | **mixed** — picker/plan/session/mock have all three; placement + readiness + explain-back drop the error body to a bare string; goal rows in Me have no state | agent | P0 |
| 7 | Release build config (signing, minSdk, permissions) | PHASE9 §6 release train | **missing** — `android/` is not in git; no signing, no `minSdk`, no `INTERNET`/notification manifest notes | agent (docs) + human (keystore, `flutter create .`) | P0 |
| 8 | Launcher icon + splash config | PHASE9, brand guide | **missing** — no `flutter_launcher_icons` / `flutter_native_splash` config, no icon PNGs (founder supplies) | agent (config) + human (artwork) | P0 |

## P1 — expected, but a beta can start without it

| # | Feature | Spec | Code status | Who | Priority |
|---|---|---|---|---|---|
| 9 | Local notification scheduling behind the 04:00 IST clock | LapDay rule | **missing** | agent | P1 |
| 10 | Settings: notification time, help/about row, version | PHASE1 / settings screen | **partial** — language switch ✅, PIN ✅, privacy ✅, about block ✅; **no** notification row, **no** help/FAQ screen | agent | P1 |
| 11 | Help / about screen | 02-screen-inventory | **missing** — "How it works" exists in onboarding only; no reachable help after signup | agent | P1 |
| 12 | "Coming soon — notify me" counter | V2 §3.2 | **stub** — the register-interest button sets local `_interestSaved`; no write, no counter, and the copy deliberately says "saved", not "counted" | agent (needs a rules block for `goalInterest/{goalId}`) | P1 |
| 13 | Offline behaviour statement + test | 03-data-model, content loader | **done in content** (bundled-first, remote only if it parses); **not stated anywhere in the UI** — no offline banner, no "you are offline, your lap is saved locally" | agent | P1 |
| 14 | Error/empty state audit for the school screens | 02-screen-inventory | **mostly done** — track/learn/me have banners; quiz has an error screen. Not audited end-to-end here | agent | P1 |
| 15 | `ssc_gd` shared-bank runtime merge | V2-CONTENT-SCALE §2.1 | **missing** — `GoalPackRepository` loads one folder | agent | P1 |
| 16 | App icon/splash doc + brand font bundling | PHASE1 step 8 | **missing** — `pubspec.yaml` fonts block is still commented out | human (font licence + download) | P1 |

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
- **Nothing here is compiled.** 418 Dart cases counted, 0 executed. This table describes what the
  CODE is, not what the app does.
