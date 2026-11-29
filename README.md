# MindRace 🏁

> **Learn daily. Race your mind. Win big.**
> A gamified daily-learning app for Indian school students (Class 6–10), in Telugu + English.

MindRace turns studying into a daily **Lap**: 3 healthy-habit tasks + a 15-question
quiz ladder + a brain game. Streaks, levels, badges and class-wise leaderboards keep
students coming back — while a "race with yourself" framing keeps the struggling
student safe from shame.

**Business:** free tier + parent premium (₹79/mo, ₹649/yr) + school plan.
**Platform:** Flutter (Android first), Firebase, India-first, built for the Google Play
Families policy and India's DPDP Act, 2023.

---

## Status

| Phase | Deliverable | Status |
|---|---|---|
| **0** | Product spec, flows, screens, data model, brand, compliance | ✅ Done |
| **1** | Flutter shell, theme, 5-tab nav, Firebase, parent auth + DPDP consent | ✅ **Done — code in repo** |
| **2** | Track + Daily Tasks + streak + points engine (Firestore transaction + rules, **no Cloud Functions**) | ✅ **Done — code in repo** |
| **3** | Koteswarudu-style quiz engine (15-question ladder, pit stops, lifelines, **no Cloud Functions**) | ✅ **Done — code in repo** |
| **4** | Games (memory, sequence, quick maths), 2 paid sessions/day, **no Cloud Functions** | ✅ **Done — code in repo** |
| **5** | Learn + flashcards + spaced revision (SM-2-lite, 40 XP practice cap) | ✅ **Done — code in repo** |
| **6** | Levels, badges, Pit Stop Pass (leaderboard, Weekly Grand Race and FCM moved to Phase 7 — they need a server to be trustworthy) | ✅ **Done — code in repo** |
| **7** | Analytics contract, error funnel, ledger reconciliation, executable rules tests (server-dependent items listed as **7b**, they need Cloud Functions) | ✅ **Done — code in repo** |
| **8** | Content pipeline: validator + manifest + safe remote refresh (**authoring** 500 questions / 30 habits is editorial work, see the doc) | ✅ **Done — code in repo** |
| **9** | In-app account deletion + erasure-safe rules, hosted privacy policy text, Data Safety answers, release runbook (the web `/delete` page and the legal-entity details are deploy-time items, listed in the runbook §8) | ✅ **Done — code + docs in repo** |
| **10** | Launch + growth: the parent's weekly report (code) + the launch/growth runbook | ✅ **Done — code + docs in repo** |
| 11 | Premium (Play Billing), ads (maybe), teacher dashboard | ⏳ |

---

## Run it in 15 minutes

```bash
# 1. platform folder (flutter create would overwrite lib/main.dart)
flutter create --org in.mindrace --project-name mindrace --platforms=android ../_scaffold
cp -r ../_scaffold/android . && rm -rf ../_scaffold

# 2. Firebase: create project, add Android app "in.mindrace.app",
#    drop google-services.json in android/app/, enable Email/Password auth,
#    create Firestore in asia-south1, then:
firebase deploy --only firestore:rules

# 3. build
flutter pub get && flutter analyze && flutter test
flutter run
```

Full step-by-step, the 12-step test walkthrough and 15 common errors with fixes:
**[`docs/PHASE1-SETUP.md`](docs/PHASE1-SETUP.md)**.

SDK-free sanity check (imports, ARB parity, bracket balance, leftover TODOs):

```bash
python3 tool/check_project.py
```

---

## What Phase 1 actually contains

| Area | Built |
|---|---|
| **Onboarding** | Welcome (language first) → neutral audience gate → parent sign-up → 18+ adult check → **DPDP consent notice** (Telugu/English, 1 required + 3 separate optional consents, grievance officer) → parent PIN → how-it-works → add child → Track |
| **Auth** | Email + password (no Google Sign-In — Play Families constraint), password reset, session stream |
| **Data** | `parents/{uid}`, `parents/{uid}/children/{cid}`, append-only `consents/{id}` — written in atomic batches |
| **Security** | Rules that scope every read/write to the owning parent and **refuse a child created with non-zero XP/coins** |
| **Shell** | 5 tabs (Track · Learn · Race · Play · Me), per-tab navigation stacks |
| **Theme** | Full token set: indigo/orange/gold palette, Telugu-aware type scale (+15% line height), buttons/cards/fields/avatars |
| **i18n** | 306 strings in English + Telugu, no hardcoded UI text |
| **Testing** | 13 test files, 120 cases: validators, PIN hashing, level maths, **router gate**, button widget, the Phase 2 lap engine (47 cases) and the Phase 3 quiz ladder (42 cases) — plus a static checker that runs without the Flutter SDK |
| **Not built (on purpose)** | Lap engine, quiz, games, badges, leaderboard, delete-account UI, ads, billing — each labelled in-app with its phase |

---

## What Phase 2 actually contains

| Area | Built |
|---|---|
| **Lap day** | 04:00 IST boundary in one pure function (`LapDay`), so a 12:30 am session still counts for yesterday; the key re-emits at the boundary so an open phone rolls over by itself |
| **Daily Tasks** | 10 habits in Telugu + English (`assets/content/daily_tasks.json`), 3 per day picked deterministically from `childId + dateKey` — same three on every device, every reinstall |
| **Points engine** | Pure-Dart `LapEngine` + `StreakRules`: task 10/5, lap bonus 25/25, streak bonus `5 × min(streak, 7)`, caps by construction, never paid twice |
| **Atomic write** | One Firestore transaction writes the lap, the append-only `pointEvents` ledger line(s) and the child totals — retry-safe, because ids are deterministic |
| **Security** | Rules referee the earn table: fixed amounts per kind, forward-only lap, append-only ledger, child counters bounded to one lap's worth per write |
| **Home** | Ring with `2/3`, streak pill, week strip, XP bar, three tickable habits, coach line that changes with real state, quiz/game rows labelled with their phase |
| **Not built (on purpose)** | quiz/game components (Phase 3/4 — one config flag flips completion to all three), badges, leaderboard, Pit Stop Pass, FCM nudges, analytics |

Why no Cloud Functions: Blaze is off the table right now. The transaction + rules
design keeps the same document shapes, so moving awarding to a callable later is
a §6 job in [`docs/PHASE2-LAP-ENGINE.md`](docs/PHASE2-LAP-ENGINE.md), with **no
data migration**.

---

## What Phase 3 actually contains

| Area | Built |
|---|---|
| **Ladder** | 15 questions, 5 easy (10 pts) → 5 medium (20) → 5 hard (40); pit stops after Q5 (bank 50) and Q10 (bank 150); one wrong answer or a timeout ends the run and **keeps what was earned** |
| **Rewards** | answer 10/20/40 XP + 2 coins, finish +10 XP/+15 coins, perfect +50 XP/+20 coins — 410 XP and 65 coins maximum per ladder, asserted in tests |
| **Lifelines** | free tier = 1 × 50-50 + 1 × Skip + 0 hints (hints stay premium/coin-bought in Phase 6, never a blocker) |
| **Timer** | 45 s (class 6–7), 35 s (8–9), 30 s (10+) with a draining pill; timeout is scored like a wrong answer, with kinder copy |
| **Content** | 45 questions in Telugu + English with hint **and** explanation each (`assets/content/questions.json`); maths 15, science 15, social 9, english 6 |
| **Determinism** | same child + same lap day → same 15 questions in the same order, on any device, after any reinstall (`StableRandom` + `stableHash`, no `dart:math`) |
| **Writes** | one small transaction per correct answer (background) + one settle transaction; `quiz.settled` is the one-rewarded-ladder-a-day latch; score is forward-only |
| **Security** | rules cap `quiz.score` (+40/write, ≤ 600) and `quiz.correctCount` (+1, ≤ 15), freeze the block after settle, and accept only the three new ledger kinds at their exact amounts |
| **Screen** | intro → question (4 calm answer tiles) → reveal with the explanation → pit-stop option → result (won / banked / lost) → "next ladder at 4:00 am" |
| **Honest gap** | `correctIndex` still ships in the bundle; Phase 7 moves grading behind a callable (plan in §8 of the phase doc) |

---

## What Phase 4 actually contains

| Area | Built |
|---|---|
| **Memory Match** | 6 pairs, 90 s, deterministic board per child + day; matching pair stays open, wrong pair shows for 800 ms; score = pairs × 10 |
| **Sequence** | 4 pads, 3 → 12 steps, 120 s; one miss forgiven at the start, then one mistake ends the run |
| **Quick Maths** | 10 questions, 60 s; `+ −` for class 6, `+ − ×` for 7, `+ − × ÷` for 8+; four near-miss options, exact division, no negatives |
| **Rewards** | 15 XP / 10 coins per paid session — **two distinct games a day**; every later session is practice (counted, never paid) |
| **Honesty** | the result card says "practice" instead of a fake +0; the hub shows "N paid sessions left today" |
| **Writes** | one transaction per finished session: `laps.game.*` + ledger line (paid only) + child counters; retries cannot pay twice |
| **Security** | rules cap `game.sessions` (+1, ≤ 12), `game.paidKinds` (+1, ≤ 2, whitelisted ids), `game.bestScore` ≤ 600, and accept `game_played` only at 15 XP / 10 coins |
| **Screens** | Play hub + three game screens, all reachable without leaving the bottom bar, shared result card |

---

## What Phase 5 actually contains

| Area | Built |
|---|---|
| **Deck** | 24 cards in Telugu + English (`assets/content/flashcards.json`) — maths 6, science 6, social 6, english 6, each with a one-line answer |
| **Scheduler** | SM-2-lite with three honest buttons: Again → tomorrow, Good → `interval × ease`, Easy → `interval × ease × 1.3`; ease clamped 1.3–2.8, interval 1–120 days |
| **Queue** | due cards first (most overdue wins), then up to 5 new cards for the child's class, 20 cards per session max |
| **Rewards** | 2 XP per card (25% of a task), **no coins**, hard-capped at 40 XP a day by the lap document — ledger kind `practice` |
| **Storage** | `parents/{uid}/children/{cid}/srs/{cardId}` per card, shape-bounded by rules (reps +1, ease 1.3–2.8, interval 1–120) |
| **Screens** | Learn tab (queue summary, practice XP left, subject counts, three study techniques) + revision screen (flip, rate, progress) |
| **Honesty** | the app says "practice XP left today" instead of silently paying nothing |

---

## What Phase 6 actually contains

| Area | Built |
|---|---|
| **Rank** | level name, progress bar and XP-to-next on the Me tab — levels are derived from lifetime XP, so they are never lost |
| **Badges** | 11 badges (laps, longest streak, ladders, games, XP) **derived** from counters already stored — no `badges` collection, nothing to forge |
| **Pit Stop Pass** | the only functional coin sink: 150 coins, hold max 2, freezes **exactly one** missed day, plus one free pass every 7-day streak |
| **Streak freeze** | `StreakRules` spends a pass on a one-day gap and leaves a longer break alone — tested for both |
| **Rules** | child coins may burn only `−150` and only with `passes + 1`; ledger kind `pass_purchase` is the only negative row |
| **Caught a real bug** | the `pointEvents` kind whitelist still listed only the Phase 2 kinds — quiz, game and practice writes would have been `permission-denied` in production. Fixed, and `tool/check_project.py` now cross-checks every `LapAward.kind*` against the rules |
| **Honest scope** | leaderboard, Weekly Grand Race and FCM are **not** faked in: a client-written leaderboard is spoofable and a children's ranking needs an opt-in + lawyer check. They move to Phase 7 with the callable |

---

## What Phase 7 actually contains

| Area | Built |
|---|---|
| **Analytics contract** | a closed list of 9 events, each with an allow-listed payload — numbers, booleans and short codes only, so a nickname or a school name **cannot** become an analytics field (`ArgumentError` at construction) |
| **Sink** | `AnalyticsService` interface + debug / in-memory implementations; `AppConfig.analyticsEnabled = false` until the vendor SDK is added and verified on a device |
| **Call sites** | quiz ladder settled, three games finished, card reviewed, revision completed, pass purchased |
| **Error funnel** | one `ErrorReporter` installed in `bootstrap()` — Crashlytics later is a one-line swap |
| **Reconciliation** | `LedgerCheck` proves `sum(pointEvents) == laps.{day}.xpEarned / coinsEarned` and prints a diff for a support ticket |
| **Rules tests** | 22 executable cases in `test/rules/` (Node + Firestore emulator) covering every money rule from Phases 2–6 — **written, not yet run** (no Java in this sandbox) |
| **Guard** | `tool/check_project.py` now fails if a `LapAward.kind*` constant is missing from the rules whitelist — the exact bug Phase 6 shipped and fixed |
| **Honest limit** | server-side quiz grading, leaderboard, Weekly Grand Race and FCM need Cloud Functions; each is specified with its future document shape in §6 of the phase doc |

---

## What Phase 8 actually contains

| Area | Built |
|---|---|
| **Pipeline gate** | `tool/build_content.py` validates every content file with the same rules the app enforces (4 distinct options, both languages, tier minimums…) and writes `assets/content/manifest.json` with a version + sha256 |
| **Manifest** | pure-Dart model with a validity check and version comparison |
| **Safe refresh** | `ContentLoader` parses the **bundled** copy first, then a remote copy (3 s timeout) and keeps it only if it parses — a half-uploaded CDN file cannot empty a child's deck |
| **Source** | `dart:io` `HttpClient`, no new package, no plugin; `AppConfig.contentBaseUrl = ''` means offline-only today |
| **Wiring** | one `contentSourceProvider` feeds the quiz bank, the flashcards and the daily habits |
| **Review gate** | `reviewStatus: draft` — a question no teacher has checked is parsed, validated and then **dropped** (`AppConfig.showDraftQuestions = false`); the content tool enforces its minimums on reviewed questions only |
| **Honest scope** | 45 reviewed + 100 drafts today. Authoring the rest and getting Telugu review is editorial work, not a code phase |

---

## What Phase 9 actually contains

| Area | Built |
|---|---|
| **Delete account** | `AccountDeletion` walks the tree in batches (SRS → laps → pointEvents → children → parent → Auth user **last**), behind the parent PIN, with a progress sheet nobody can dismiss mid-delete |
| **Erasure in the rules** | owners may now delete their own laps, ledger lines, children and profile — the DPDP right to erasure, and a Play requirement |
| **Anti-cheat after erasure** | deleting a record and replaying it pays **nothing**: `LapEngine.payOnlyNew` drops any award whose deterministic ledger id already exists |
| **Privacy policy** | [`docs/PRIVACY-POLICY.md`](docs/PRIVACY-POLICY.md) — hostable, Telugu summary, matches what the code does, names what is *kept* (consent record, tax records) |
| **Release runbook** | [`docs/PHASE9-RELEASE.md`](docs/PHASE9-RELEASE.md) — the 6 Play blockers, Data Safety answers line by line, content rating, store copy (te + en), release train, 30-minute hand-test |
| **Tests** | 4 more Dart cases (`payOnlyNew`) + 4 rules cases (deletion permissions) |
| **Still missing** | web `/delete` form, legal entity details, Telugu review of the policy — listed in the runbook §8, not hidden |

---

## What Phase 10 actually contains

| Area | Built |
|---|---|
| **Weekly report** | Me → "This week" → PIN: 7 days per child — active days, laps, XP, coins, quiz accuracy, games, best day, one bar per day |
| **Pure model** | `WeeklyReport` / `ReportDay` — no Firestore in the maths, 8 unit cases (month/year boundaries, missing days, accuracy only over settled ladders, tie-breaking) |
| **Zero-index reads** | seven `get`s by deterministic id (`laps/{childId}_{dateKey}`): no composite index, no query, a missing day is one cheap read |
| **Deliberate limits** | the report answers "did the habit stick?", never "when was the child on the phone" — we do not collect that, so we do not show it |
| **Runbook** | [`docs/PHASE10-GROWTH.md`](docs/PHASE10-GROWTH.md) — sequenced launch checklist, growth loops that are not dark patterns, the metrics that gate Phase 11, an honest 30-day plan |

---

## What Phase 11 actually contains

Scope was A + B + C. Phase 7b (Cloud Functions) is **not** started — there is no
Blaze plan, and receipt verification needs a server.

| Area | Built |
|---|---|
| **Premium (A)** | ₹79/month, ₹649/year as config constants; `in_app_purchase` behind a `PremiumGateway` interface; `AppConfig.premiumEnabled = false` so no store call, no price and no button exist today |
| **Where the money is** | every purchase path is behind the parent PIN (`openPremium`); a child never sees a buy button; no coin is ever sold for rupees (spec §7.2) |
| **Gates (spec §9)** | children 1 → 3, new cards/day 5 → 20, deeper weekly report. Quiz/game day ceilings stay in `firestore.rules` — lifting them from the client would be coin farming, so they wait for the Phase 7b allowance |
| **Why it is a no-op today** | flag false ⇒ `PremiumLimits` returns the generous values, and the paywall says "not on sale yet". A beta family loses nothing for a product that does not exist |
| **KNOWN RISK** | entitlement is client-side: nothing verifies a Play receipt, so a modified client can show Premium for free. `serverVerified` exists as a field precisely so Phase 7b can flip it |
| **Teacher (B)** | `TeacherClassReport` (pure, 4 cases) + a read-only screen behind `teacherEnabled = false`; aliases and a week of habit only. No route, no rule |
| **Why the teacher view stays off** | a teacher seeing a child's week is a *second purpose* under DPDP and needs fresh per-child consent; `docs/PHASE11-TEACHER.md` carries the model, the rules sketch (deliberately not in `firestore.rules`) and the questions for a lawyer |
| **Billing runbook (C)** | [`docs/PHASE11-BILLING.md`](docs/PHASE11-BILLING.md) — payments profile, products + 7-day trial, licence testers, a 13-step test plan, cancel/refund flow, 8 risks |
| **Tests** | 37 new cases (`test/premium`, `test/teacher`): ₹649/12 = ₹54/month, 31% saving rounded down, expiry boundary belongs to free, corrupt cache degrades to free, flight mode never downgrades a paid period, sign-out clears the tier |
| **Guard** | `tool/check_project.py` now fails if `in_app_purchase` appears outside `lib/features/premium/` |

---

## Documents

| # | File | What's inside |
|---|---|---|
| — | [`docs/V2-JOURNEYS.md`](docs/V2-JOURNEYS.md) | The V2 design: goal packs, placement, roadmap, readiness, pack 1 = Police Constable |
| — | [`docs/V2-DECISIONS.md`](docs/V2-DECISIONS.md) | The decisions that shaped V2 (two flavors, 30-day promise, draft-only content) and where they can be overruled |
| — | [`docs/V2-FLAVORS.md`](docs/V2-FLAVORS.md) | One codebase, two apps: `in.mindrace.app` (Kids) vs `in.mindrace.goals` (18+), the Gradle block, two Data Safety forms |
| — | [`docs/V2-CONTENT-SCALE.md`](docs/V2-CONTENT-SCALE.md) | What a second/third exam pack actually costs, and the two things that would make that number a lie |
| — | [`docs/RELEASE-BUILD.md`](docs/RELEASE-BUILD.md) | Signing, minSdk, the permission list, icon/splash config, and the reminder wiring that is deliberately unfinished |
| — | [`docs/GAP-LIST.md`](docs/GAP-LIST.md) | Spec vs code, row by row, with who can finish each gap and what a beta actually needs |
| — | [`docs/LAUNCH-CHECKLIST.md`](docs/LAUNCH-CHECKLIST.md) | Every human-only task between here and the Play Store, **in dependency order**, with the exact commands |
| — | [`docs/NEXT-AI-HANDOFF.md`](docs/NEXT-AI-HANDOFF.md) | A paste-ready prompt for a fresh AI session: repo state, rules, known risks, next steps |
| — | [`docs/V2-VERIFY-CHECKLIST.md`](docs/V2-VERIFY-CHECKLIST.md) | **Read before trusting any of V2**: analyze/test commands, 8 device walks, rules/emulator, blockers |
| — | [`docs/AGENT-HANDOFF.md`](docs/AGENT-HANDOFF.md) | **Start here in a new chat**: branch map, what has never been compiled, the earn table, the three off switches, the TODO list |
| 00 | [`docs/00-product-spec.md`](docs/00-product-spec.md) | Vision, personas, the Lap, economy, features, metrics, risks, roadmap |
| 01 | [`docs/01-user-flows.md`](docs/01-user-flows.md) | Onboarding/consent, daily loop, quiz, games, SRS, paywall, deletion |
| 02 | [`docs/02-screen-inventory.md`](docs/02-screen-inventory.md) | 43 screens: purpose, states, priority, phase |
| 03 | [`docs/03-data-model.md`](docs/03-data-model.md) | Firestore collections, IDs, indexes, access matrix, anti-cheat, cost model |
| 04 | [`docs/04-brand-guide.md`](docs/04-brand-guide.md) | Logo, colour, Telugu typography, **Puli** mascot brief, motion, tone of voice |
| 05 | [`docs/05-compliance-and-safety.md`](docs/05-compliance-and-safety.md) | Play Families + DPDP mapped to code, data inventory, breach runbook, **lawyer checklist** |
| 06 | [`docs/06-metrics-and-instrumentation.md`](docs/06-metrics-and-instrumentation.md) | North star (WLAS), funnel, event taxonomy, BigQuery SQL |
| 07 | [`docs/07-open-decisions.md`](docs/07-open-decisions.md) | 14 decisions + assumptions + honest risks |
| — | [`docs/RUN-ON-PHONE.md`](docs/RUN-ON-PHONE.md) | **Windows, first time: Firebase project → rules → USB → `flutter run`, on the free Spark plan** |
| — | [`docs/PHASE1-SETUP.md`](docs/PHASE1-SETUP.md) | **Run, verify, troubleshoot** (Phase 0–1) |
| — | [`docs/PHASE2-LAP-ENGINE.md`](docs/PHASE2-LAP-ENGINE.md) | **Lap engine, earn table, rules model, tests, Functions migration path** |
| — | [`docs/PHASE3-QUIZ-ENGINE.md`](docs/PHASE3-QUIZ-ENGINE.md) | **Quiz ladder, pit stops, lifelines, timers, quiz rules, server-grading plan** |
| — | [`docs/PHASE4-GAMES.md`](docs/PHASE4-GAMES.md) | **Three games, paid-session cap, game rules, practice honesty** |
| — | [`docs/PHASE5-LEARN-SRS.md`](docs/PHASE5-LEARN-SRS.md) | **Flashcards, SM-2-lite spacing, queue rules, practice XP cap** |
| — | [`docs/PHASE6-PROGRESS.md`](docs/PHASE6-PROGRESS.md) | **Rank, badges, Pit Stop Pass, the ledger-kind bug, why the leaderboard waits** |
| — | [`docs/PHASE7-HARDENING.md`](docs/PHASE7-HARDENING.md) | **Analytics contract, error funnel, reconciliation, rules tests, what needs Functions** |
| — | [`docs/PHASE8-CONTENT.md`](docs/PHASE8-CONTENT.md) | **Content validation, manifest, safe CDN refresh, what is left to author** |
| — | [`docs/PHASE9-RELEASE.md`](docs/PHASE9-RELEASE.md) | **Play blockers, Data Safety answers, store listing, release train, hand-test** |
| — | [`docs/PRIVACY-POLICY.md`](docs/PRIVACY-POLICY.md) | **The hosted privacy policy (English + Telugu summary)** |
| — | [`docs/PHASE10-GROWTH.md`](docs/PHASE10-GROWTH.md) | **Launch checklist, growth loops, metrics gates, first 30 days** |
| — | [`docs/PHASE11-BILLING.md`](docs/PHASE11-BILLING.md) | **Play Console setup, licence testers, 13-step billing test plan, refund/cancel flow, 8 risks** |
| — | [`docs/PHASE11-TEACHER.md`](docs/PHASE11-TEACHER.md) | **Design only: class report data model, DPDP consent problem, rules sketch (not deployed)** |
| — | [`docs/SAMPLE-QUIZ-NO-ACCOUNT.md`](docs/SAMPLE-QUIZ-NO-ACCOUNT.md) | **Design (no code): try 3 questions before sign-up while collecting nothing, + legal risk note** |
| — | [`docs/design-tokens.json`](docs/design-tokens.json) | Machine-readable tokens (feeds the theme) |
| — | [`docs/assets/puli-concept.png`](docs/assets/puli-concept.png) | Mascot concept reference (not final art) |

---

## Architecture (as built)

```
lib/
├── main.dart                  # entry point
├── app/
│   ├── bootstrap.dart         # Firebase + App Check, friendly failure screen
│   ├── app.dart               # MaterialApp.router, locale, theme
│   ├── router.dart            # routes + pure, unit-tested onboarding gate
│   └── theme/                 # colours, typography, spacing, ThemeData
├── core/
│   ├── config/app_config.dart # app name, consent version, economy constants
│   ├── constants/             # avatars, legal summaries (te/en)
│   ├── analytics/             # Phase 7: closed event schema, sinks, error funnel
│   ├── content/               # Phase 8: manifest, sources, validated loader
│   ├── errors/                # Firebase exceptions → 8 localisable kinds
│   ├── providers/             # auth, firestore, prefs, repositories
│   ├── services/              # SharedPreferences + Keystore PIN store
│   ├── utils/                 # validators, PIN hashing, error → text, stable PRNG
│   └── widgets/               # button, card, text field, avatar, banners
├── features/
│   ├── auth/                  # domain, data (repositories), presentation
│   ├── onboarding/            # 8 onboarding screens
│   ├── shell/                 # 5-tab shell
│   ├── lap/                   # Phase 2: day maths, streak, engine, repository, providers
│   ├── quiz/                  # Phase 3: question model, ladder rules + state, bank, screen
│   ├── games/                 # Phase 4: memory / sequence / quick maths + paid-session rules
│   ├── learn/                 # Phase 5: flashcards, SM-2-lite scheduler, revision queue
│   ├── progress/              # Phase 6 + 10: badges, Pit Stop Pass, weekly report
│   ├── track/                 # Track (home) + Daily Tasks + ring/tile widgets
│   ├── profile/               # Phase 9: settings, privacy, delete_account.dart
│   ├── premium/               # Phase 11: plans, entitlement cache, PIN-gated paywall
│   ├── teacher/               # Phase 11: class report model + screen (flag off)
│   └── settings/              # locale provider
└── l10n/                      # app_en.arb, app_te.arb
assets/content/daily_tasks.json # 10 habits, Telugu + English (CDN in Phase 8)
assets/content/questions.json  # 45 reviewed + 100 draft questions, Telugu + English
assets/content/flashcards.json # 24 study cards, Telugu + English
assets/content/manifest.json   # version + sha256 per file (tool/build_content.py)
test/                          # 35 test files, 290 cases
test/rules/                    # 25 Firestore rules cases (Node + emulator, not run here)
tool/check_project.py          # static checks without the Flutter SDK
tool/build_content.py          # content validator + manifest writer
hosting/                       # static /privacy + /delete + landing page (no JS, no cookies)
firestore.rules                # Phase 1–9 access control (Functions-ready, see PHASE7 §6)
```

**Principles that the code enforces (not just documents):**

1. **The rules are the source of truth.** No client can mint progress: amounts come
   from the earn table, ids are deterministic, and the ledger is append-only.
2. **Consent before collection.** No child document, no token, no event exists
   before `consents/*` is written.
3. **One redirect function** decides the entire onboarding state machine.
4. **No `Ref` in actions or repositories** — dependencies are plain objects, so
   they're testable and version-proof.
5. **Every string is translated.** `tool/check_project.py` fails the build if an
   ARB key is missing in Telugu.

---

## Ground rules

- Work in phases; one phase at a time.
- Child safety > growth: no chat, no UGC, no real money, no behavioural ads.
- Content is data, not code.
- Before every Play submission: re-run the compliance release gate
  (`docs/05-compliance-and-safety.md` §13).
