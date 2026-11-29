# AGENT-HANDOFF — read this first, in a new chat

> Purpose: everything a fresh agent needs to continue MindRace **without re-reading 5,700 lines
> of docs**. Written 28 Nov 2026 at commit `dc5ea1a` (Phases 0–11). If reality disagrees with this
> file, **reality wins** — fix this file in the same commit.

---

## 0. The one-paragraph brief

Nenu "MindRace" ane Flutter app build chesthunnanu (school students 6-10th class, Telugu+English,
parent-managed accounts, Firebase, DPDP/Play Families compliance). A child opens the app each day
and runs one **Lap**: 3 healthy-habit tasks + a 15-question quiz ladder + a brain game, earning XP,
coins, streaks, levels and badges. A parent owns the account and sees a weekly habit report.
Phase 7b (Cloud Functions) is **not started** — there is no Blaze plan.

---

## 1. Repo, branches, what is where

| Thing | Value |
|---|---|
| Repo | `github.com/venkatasai7032/mindrace` (public) |
| `main` | `0b3ae0b` — empty placeholder (`# mindrace` README only) |
| Work branch | `arena/caf24fa8-mindrace` → `dc5ea1a`, **PR #1 open** |
| All phases 0–11 | in `dc5ea1a`, fast-forward of `main` (no merge base divergence) |
| `android/` | **deliberately not in git** — created on the laptop with `flutter create .` (see `docs/RUN-ON-PHONE.md` §3) |
| Secrets | `google-services.json`, `lib/firebase_options.dart`, `.firebaserc`, keystores are gitignored — never commit them |

> ⚠️ **Branch reality check.** The Arena session branch (`arena/c4e34b0f-mindrace`) is often **not**
> the branch that holds the code. Always `git fetch origin`, then check where `dc5ea1a` (or newer)
> lives before writing anything. If the session branch sits on `main`'s empty commit, fast-forward
> it from the work branch **before** making changes, or the "fix" lands in a repo with no app in it.

Status of each phase: see the table at the top of [`README.md`](../README.md). Everything through 11
is "code in repo"; **nothing has ever been compiled** (see §4).

---

## 2. Actually read these (in this order)

| # | File | Why |
|---|---|---|
| 1 | [`README.md`](../README.md) | phase-by-phase "what actually shipped", architecture, ground rules |
| 2 | [`docs/00-product-spec.md`](00-product-spec.md) | the Lap, economy §7, gates §9, metrics |
| 3 | [`docs/07-open-decisions.md`](07-open-decisions.md) | 14 decisions; D2/D4/D7/D8 applied as defaults; 12 assumptions; 5 honest risks |
| 4 | [`docs/PHASE2-LAP-ENGINE.md`](PHASE2-LAP-ENGINE.md) | **the core**: 04:00 IST day, earn table, transaction, rules, Functions migration path |
| 5 | [`docs/PHASE3-QUIZ-ENGINE.md`](PHASE3-QUIZ-ENGINE.md) | ladder, pit stops, lifelines, deterministic draw, `correctIndex` honesty gap |
| 6 | [`docs/PHASE4-GAMES.md`](PHASE4-GAMES.md) · [`PHASE5`](PHASE5-LEARN-SRS.md) · [`PHASE6`](PHASE6-PROGRESS.md) | games, SRS, badges/Pit Stop Pass + the ledger-kind bug that shipped |
| 7 | [`docs/PHASE7-HARDENING.md`](PHASE7-HARDENING.md) | analytics contract, error funnel, **what needs Functions (7b)** |
| 8 | [`docs/PHASE8-CONTENT.md`](PHASE8-CONTENT.md) · [`PHASE9`](PHASE9-RELEASE.md) · [`PHASE10`](PHASE10-GROWTH.md) | content pipeline, Play blockers + Data Safety, launch runbook |
| 9 | [`docs/PHASE11-BILLING.md`](PHASE11-BILLING.md) · [`PHASE11-TEACHER.md`](PHASE11-TEACHER.md) | premium (flag off) and teacher (flag off, needs legal answer) |
| 10 | [`docs/RUN-ON-PHONE.md`](RUN-ON-PHONE.md) | Windows → Firebase → USB → `flutter run`, Spark plan only |

`docs/01`–`06` are the Phase 0 set (flows, screens, data model, brand, compliance, metrics). Read
`03-data-model.md` before touching Firestore; read `05-compliance-and-safety.md` before touching
anything a child can see.

---

## 3. Working rules for the agent (from the founder, verbatim in spirit)

1. **You cannot compile Flutter here.** Write compile-safe code. If in doubt, **do not add `const`**.
   Never `const BorderRadius.circular(...)`, never `const EdgeInsets.zero`.
2. No duplicate member names in a class. No clashing with Flutter built-ins (`Badge`, `Card`,
   `Chip`, `Text`…). When a constructor signature changes, **update every caller before pushing**.
3. No deprecated APIs — `withOpacity` → `withValues`, etc.
4. When fixing, decide **"code is wrong" or "test is wrong"** and say which. **Never change a test
   just to make it pass.**
5. **Do not change** `firestore.rules`, the earn table (`AppConfig` amounts / `EarnTable`), or the
   consent flow as a side effect of an unrelated fix. Those three are the product's spine.
6. Info lints (`trailing_commas`, `prefer_const_constructors`, unused ARB keys) are **ignored**.
   Errors and warnings are not.
7. Every deliverable ends with: **what changed, what was NOT verified, known risks.**
8. Push one deliverable at a time (tool-call limits are irrelevant; context is the limit).

---

## 4. The hard truth about verification

**No Flutter SDK exists in the agent sandbox.** `which flutter` is empty. Therefore:

| Command | Runs here? | Last known result |
|---|---|---|
| `python3 tool/check_project.py` | ✅ | **passes** (imports, ARB te/en parity, bracket balance, ledger-kind ↔ rules cross-check, `in_app_purchase` containment) |
| `python3 tool/build_content.py --check` | ✅ | **passes** — 10 tasks · 145 questions (45 reviewed + 100 draft) · 24 cards |
| `node test/rules` (Firestore emulator) | ❌ (no Java) | **never run** — 25 rules cases written |
| `flutter pub get` / `analyze` / `test` | ❌ | **never run on this code** |

So: **`flutter analyze` output is the source of truth for compile errors**, and the founder pastes it
in. Treat the first analyze run as a code review, not a formality. Expected first-failure surface,
in order of likelihood:

1. **i18n key drift** — a widget calls `l10n.someKey` that `lib/l10n/app_en.arb` lacks (the static
   checker only finds *unused* keys, not missing ones).
2. **`const` misuse** on `BorderRadius`/`EdgeInsets`/theme-derived values.
3. **Constructor drift** across `AppButton`, `AppCard`, `AppTextField`, `SectionHeader` callers.
4. **Strict-mode complaints** — `analysis_options.yaml` enables `strict-casts`, `strict-inference`,
   `strict-raw-types`, plus `unawaited_futures` and `use_build_context_synchronously` (the last one
   bites in every `await` → `context` sequence).
5. Then real logic. The domain layer is pure Dart with ~455 cases against it, so logic failures
   are rarer than wiring failures — but not impossible (see §4b).

**Documented vs actual numbers:** **452 `test(` + 3 `testWidgets(` = 455**, across 50 dart files
in `test/`. Counted from the source, not from a run. The 282 that passed on 28 Nov are the only
ones ever executed; **the other 173 have never run** — see `docs/V2-VERIFY-CHECKLIST.md`.

Per directory (counted 29 Nov 2026): analytics 9, content 12, games 33, goal 86, lap 66, learn 29,
learner 7, mastery 31, mock 18, premium 35, progress 24, quiz 46, reminders 24, teacher 4, widget 3.

**First real run (28 Nov 2026, Flutter 3.38.9, Windows, IST): 282 passed, 5 failed.** All five are
fixed; two of them were *production* bugs, not test bugs. The lesson is in §4b.

---

## 4b. The timezone rule (read before writing any date test)

The lap day is **04:00 IST**, and `LapDay` is the only place that converts. Three rules follow, and
breaking any of them is what caused the first five test failures:

1. **Instants are UTC.** Never `DateTime(2026, 11, 28)` in a test — that is *local* to the machine
   running the suite. Use `DateTime.utc(...)`. `2026-11-28 04:00 IST == 2026-11-27T22:30Z`, so a test
   written in local time passes on a UTC sandbox and is off by a day on an IST laptop.
2. **Date *keys* (`yyyyMMdd`) are calendar strings, not instants.** Move between them with
   `LapDay.addDays` / `LapDay.windowEndingAt` (UTC arithmetic), never `DateTime.parse` (local) plus a
   `Duration`. Two production bugs came from exactly that:
   * `WeeklyReport.lastDays` built a **local** `DateTime` per day, so the week ended a day early on
     any device whose offset differs from the test machine's, and did hand-rolled month rollover.
   * `SrsScheduler.addDays` parsed the key as **local** and added a `Duration`, which is absolute —
     on DST-transition dates the card came back a day early (verified: New York 2026-11-01,
     London 2026-10-25, Sydney 2026-04-05). India has no DST, which is exactly why it looked fine.
   Both now delegate to `LapDay`.
3. **Never hand-write a ledger id.** `pointEvents` ids are `childId_dateKey_kind_refId` (the rules
   rebuild the same string). The lap-bonus line ends in `_lap`, not `lap_bonus`; use
   `LapAward.eventId()` in tests or you will assert against a document that does not exist.

Writing a new date test: pick a UTC instant on each side of a boundary, assert the key, and say in a
comment which IST wall-clock time the instant is. New pure-Dart date logic must be checked under
`TZ=Pacific/Kiritimati` and `TZ=America/Los_Angeles`, not just IST.

---

## 5. Architecture in 12 lines

```
main.dart → bootstrap.dart (Firebase, App Check optional, error funnel) → app.dart (MaterialApp.router)
router.dart  — ONE pure redirect function = the whole onboarding state machine (unit-tested)
core/        config, constants, analytics (closed event enum), content (manifest + safe refresh),
             errors, providers, services (prefs, Keystore PIN), utils, widgets
features/    auth · onboarding · shell(5 tabs) · lap · quiz · games · learn · progress · track ·
             profile · premium · teacher · settings
Firestore    parents/{uid} · parents/{uid}/children/{cid} · parents/{uid}/children/{cid}/srs/{cardId}
             laps/{childId}_{dateKey} · pointEvents/{childId}_{dateKey}_{kind}_{refId}
assets/      content/{daily_tasks,questions,flashcards,manifest}.json   (content is DATA not code)
tool/        check_project.py (static gate) · build_content.py (validator + manifest)
```

**Five principles the code actually enforces** (not just documents):

1. **Rules are the source of truth.** No client mints progress: amounts come from the earn table,
   ledger ids are deterministic (a retry is a no-op), the ledger is append-only.
2. **Consent before collection.** No child document, token or event exists before `consents/*`.
3. **One redirect function** decides the whole onboarding state machine.
4. **No `Ref` in actions or repositories** — dependencies are plain objects, hence testable.
5. **Every string is translated**, and the checker fails the build on te/en drift.

---

## 6. Firepower: the economy and its referee

| Action | XP | Coins | Cap / rule |
|---|---|---|---|
| Daily task | 10 | 5 | 3 per lap, each task id once |
| Lap complete | 25 | 25 | `bonusAwarded` flips once |
| Streak bonus | `5 × min(streak,7)` | 0 | paid once, on the transition to complete |
| Quiz answer (easy/med/hard) | 10 / 20 / 40 | 2 | ≤ 15 answers |
| Quiz finish / perfect | +10 / +50 | +15 / +20 | `quiz.settled` latch = one paid ladder a day |
| Game (first 2 distinct kinds) | 15 | 10 | 3rd+ game = practice, no ledger line |
| Flashcard review | 2 | 0 | 40 XP/day practice cap |
| Pit Stop Pass | 0 | **−150** | max hold 2; the only negative ledger row |

Day ceilings in `firestore.rules`: **600 XP / 130 coins** per lap document, matching
`AppConfig.maxXpPerDayLap` / `maxCoinsPerDayLap`. `tool/check_project.py` cross-checks every
`LapAward.kind*` constant against the rules whitelist — that guard exists because Phase 6 actually
shipped a build where quiz/game/practice ledger writes were `permission-denied` in production while
every unit test passed. **Never remove that check.**

Known, accepted cheat vectors (documented, not bugs to "fix" casually):

| Vector | Status |
|---|---|
| Device clock change farms lap days | detectable via `createdAt = request.time`; real fix = Phase 7b |
| Modified APK loops the transaction | rules bound each write, not rate; real fix = Functions |
| `correctIndex` ships in the bundle | Phase 7b `gradeQuizAnswer` callable; plan in PHASE3 §8 |
| Premium entitlement is client-side | `serverVerified` field exists for Phase 7b |
| Erasure replay (delete a lap, redo it) | `LapEngine.payOnlyNew` pays nothing for an existing ledger id |

---

## 7. The three off switches (do not flip casually)

| Flag | Value | What flipping it means |
|---|---|---|
| `AppConfig.premiumEnabled` | `false` | Needs Play Console products + payments KYC + the 13-step test plan in PHASE11-BILLING §4. While false, `PremiumLimits` is a no-op and no price or buy button exists. |
| `AppConfig.teacherEnabled` | `false` | Needs **a lawyer's answer** on who is the Data Fiduciary + per-child consent toggle. Enabling before that is a DPDP breach, not a feature. See PHASE11-TEACHER §3/§7. |
| `AppConfig.analyticsEnabled` | `false` | Off until a real sink (`firebase_analytics` or first-party) is added and verified on a device. |

Also inert by design: `lapRequiresQuizAndGame = false` (Phase 2 semantics — flipping it to `true`
requires resetting beta streaks once, see PHASE2 §3), `showDraftQuestions = false` (100 authored
questions are hidden until a Telugu-speaking teacher marks them `reviewed`), `contentBaseUrl = ''`
(offline-only today).

---

## 8. Compliance is not decoration

- **DPDP:** consent record before any child data (`consents/{id}`, append-only), erasure via in-app
  delete (Auth user deleted **last**), grievance officer named in `AppConfig`, data in
  `asia-south1` (Mumbai).
- **Play Families:** no ads SDK, no AAID, no Google Sign-In (email+password only), no chat/UGC ever,
  no coin sales for money, parent PIN gates every purchase and every parent view.
- **Before any Play submission:** re-run the release gate in
  [`docs/05-compliance-and-safety.md`](05-compliance-and-safety.md) §13, and keep the Data Safety
  answers in PHASE9 §4 in sync with §7 of `05` **in the same commit**.
- Privacy policy wording lives in `docs/PRIVACY-POLICY.md` **and** `lib/core/constants/legal_texts.dart`.
  They must agree; both still need a native Telugu review.

---

## 9. Content: 45 reviewed, 100 drafts, 355 to write

The pipeline is done; the *questions* are the bottleneck. `python3 tool/build_content.py` validates
(4 distinct options, both languages, tier minimums) and writes `assets/content/manifest.json` with a
version + sha256. Drafts are parsed, validated, then **dropped** before a child sees them.

Honest framing from `07-open-decisions.md` risk #4: *a solo founder + AI tools can ship this UI in
10 weeks, but cannot ship 500 reviewed questions in 10 weeks.* Start content hiring in parallel with
code; do not list "500 questions" anywhere until `tool/build_content.py` prints it.

---

## 10. What the next chat should do, in order

> **NEXT STEP (as of V2.7, 29 Nov 2026):** V2.0–V2.7 are all built and pushed on
> `arena/c4e34b0f-mindrace` (head `4de99c8`). **Nothing has been compiled or run.** The immediate
> job is not more code — it is `docs/V2-VERIFY-CHECKLIST.md` §1: `flutter gen-l10n`, `flutter
> analyze`, `flutter test` in four timezones, then the eight screen walks. Fix what breaks before
> adding a ninth feature. The two known blockers before a real parent touches this are in that
> document §4: `learners/{uid}/topicStats` (a rules change) and the `ssc_gd` shared-bank loader.

1. `git fetch origin` → confirm where the session branch is → get the checkout onto it (§1 warning).
2. Run the three sandbox checks (`check_project.py`, `build_content.py --check`,
   `test/goal_pack_validator_test.py`) to confirm a clean base.
3. **Wait for the founder's `flutter analyze` output** (Windows, Flutter 3.38.9). Do not guess.
4. Triage analyze output: group by file, decide code-vs-config, fix in small pushes with a one-line
   reason each. Then `flutter test` output arrives — triage the same way, and **never** edit a test to
   make it pass without saying why the test was wrong.
5. Only after `analyze` + `test` are green: Phase 7b (Functions) or content growth. Not before —
   Phase 7b is a Blaze-plan decision, and the roadmap explicitly gates wider launch on D7 retention.

### Honest TODO list (nothing here is hidden in a doc)

- [ ] `flutter analyze` / `flutter test` have **never** run → first real signal pending
- [ ] Firestore rules tests written, never executed (needs Java + emulator)
- [ ] `android/` folder does not exist in git (created per machine by `flutter create .`)
- [ ] Web `/delete` form + legal entity/address/grievance phone → Play blockers (PHASE9 §8)
- [ ] Phase 7b: server grading, leaderboard, Weekly Grand Race, FCM — all need Blaze
- [ ] Premium receipt verification (R1–R3 in PHASE11-BILLING §5)
- [ ] Teacher dashboard: blocked on legal answer, not on code
- [ ] Telugu review of policy, `legal_texts.dart`, and every store listing string
- [ ] No brand fonts bundled yet (`pubspec.yaml` fonts block is commented out) → Telugu may render
      with the system font; device check needed
- [ ] Real-device profile run on a low-end phone (Redmi 9A class) before beta
- [ ] **V2: nothing compiled.** 455 cases counted, 0 executed. See `docs/V2-VERIFY-CHECKLIST.md`
- [ ] **V2: `learners/{uid}/topicStats` is required before a real parent sees readiness** —
      the counters are device-local today, so a reinstall wipes measured progress
- [ ] **V2: `ssc_gd` shares three topics from `police_constable` by declaration only** — the
      loader does not merge a shared bank yet, so those topics have no questions
- [ ] **V2: 524 questions are drafts.** No reviewer has read one line of them; the Telugu is
      agent-written and literal

---

## 11. Ready-made prompt for the next chat

```
MindRace (Flutter, classes 6-10, te+en, Firebase, DPDP/Play Families). Read docs/AGENT-HANDOFF.md
first, then README.md and the PHASE docs it lists. Code is at commit dc5ea1a on branch
arena/caf24fa8-mindrace (PR #1). You cannot compile Flutter — write compile-safe code, no extra
const, no deprecated APIs, never change firestore.rules / the earn table / the consent flow, and
never edit a test just to make it pass. Below is my flutter analyze output; group it, say which are
code vs config, fix in small pushes.
```


---

## Round 5 — gap list, code-complete (29 Nov 2026)

Branch `arena/c4e34b0f-mindrace`. `docs/GAP-LIST.md` is the map; this is the state of it.

**Shipped:** reminders (pure IST layer + controller + Settings row), `learners/**` rules with
18 cases, `TopicStatsRepository` behind `selfServeLearnerEnabled`, `AsyncStateView` on the four
V2 screens, help/FAQ at `/me/help`, `goalInterests` write-once counter with rules + tests,
`OfflineNotice` from Firestore's `isFromCache`, and `docs/RELEASE-BUILD.md` (signing, minSdk,
permissions, icon/splash config, and the reminder adapter's six wiring steps).

**Nothing was executed in this sandbox.** No Flutter SDK, no Java/emulator. So:

```bash
flutter test                                # 455 Dart cases (452 test + 3 testWidgets)
cd test/rules && npm install && npm test    # 53 rules cases
flutter analyze
```

The first `flutter test` run is a REVIEW, not a rubber stamp. If an expectation disagrees with
the code, read the two and decide which is wrong — the expectations were worked by hand from the
spec, so a mismatch is information either way.

**Two things need a person, not an agent:**

1. **Where does a child's `topicStats` live?** A parent-managed child has no `learners/{uid}`
   document; they live under `parents/{uid}/children/{cid}`. Either that subcollection gets its
   own blocks (and the readiness read switches over), or the parent account gets a `learners`
   document too. The repository is written and gated; the collection is the decision.
2. **The notification adapter.** `docs/RELEASE-BUILD.md` §4 is six steps. Do not flip
   `AppConfig.remindersEnabled` without an adapter: the switch would then claim "on" with
   nothing queued, which is worse than the current honest refusal.

**Do not** add `flutter_local_notifications` without doing §4 in the same change. The no-op
returns `false` on purpose so the UI cannot lie.

---

## FINAL — what is unverified, and what is risky (29 Nov 2026)

This is the honest closing statement. It supersedes anything above that sounds more confident.

### Never executed (not "probably fine" — never run)

| Thing | Count | Why it matters |
|---|---|---|
| `flutter analyze` | whole repo | Invalid Dart exists only in the sense that nobody has asked a compiler |
| `test/` Dart cases | **455** (452 `test` + 3 `testWidgets`) | 282 ran once on 28 Nov; the other **173 never have** |
| `test/rules/` cases | **53** | Needs Java + the Firestore emulator |
| `flutter gen-l10n` | 435 keys × 2 locales | The generated classes every screen imports do not exist until this runs |
| Any screen rendering | 8 V2 screens + `/me/help` + the reminder row | Never drawn on any device |
| Firestore writes | every repository method | `record()`, `register()`, `completeTask()` have never written to a live or emulated database |
| Offline path | `OfflineNotice` | The `isFromCache` transition has never been observed |
| Timezone claims | reminder maths | The 15 cases say IST, but no run has happened under a non-IST `TZ` |

### Known risks, ranked by what they would cost

1. **Compile errors on first build.** Highest probability by far. The mitigation is that the code was
   read line by line in a dedicated review pass that found 8 defects — but reading is not compiling.
2. **`android/` does not exist in git.** No build is reproducible from a clean clone.
3. **Rules never executed.** Unverified authorization is worse than unverified code, because it is
   the only thing between a modified client and another family's data.
4. **Content is 100% draft** (524 items). Correct by design — it is hidden — but it means the app has
   *no shippable content* today.
5. **Telugu is machine-translated.** Ships as translated-sounding Telugu until a native speaker
   rewrites it.
6. **5 unfilled placeholders** in the hosted policies (`[LEGAL ENTITY NAME]`, `[REGISTERED ADDRESS]`,
   `[GRIEVANCE PHONE]` ×2). Publishing with these is a false statement to a regulator.
7. **Two 18+ gates use `request.time.year()`** — same accessor in both, so they fail together. Verify
   on the emulator before prod rather than trusting the reading.
8. **No notification adapter.** `AppConfig.remindersEnabled = false` and the no-op returns `false`,
   so the UI cannot lie — but the feature is not shippable as-is.
9. **Child `topicStats` has no collection.** An architecture decision, not a bug.
10. **`ssc_gd` held back** (`selectable: false`) until the shared-bank loader merge lands.

### Two defects found while writing this page (worth recording)

* A review-pass edit **silently dropped the `request.time.year() - birthYear >= 18` condition** from
  the `learners` block while reverting a speculative change: the comments stayed, the check did not.
  A guard that reads as present but is not. Restored, and the two gates are again identical.
* `docs/GAP-LIST.md` said "418 cases" and `RELEASE-BUILD.md` said 441 — both stale. Counts are now
  generated from the source tree, not carried forward by hand.

The lesson is the same one §4b records: **a comment claiming a check exists is not a check.** Verify
the condition, not the sentence next to it.
