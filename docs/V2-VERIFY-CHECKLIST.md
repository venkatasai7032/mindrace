# V2 verification checklist

**Nothing in V2 has been compiled, run or seen on a screen.** No `flutter` or `dart` binary
exists in the environment where this was written. Every Dart file below is *uncompiled by
definition*; the only things that actually ran are the three Python gates.

Read this page top to bottom on the laptop. It is ordered so the cheapest failures surface
first — a `flutter analyze` error on line 40 of a widget costs a minute, a wrong readiness
percentage costs a parent's trust.

---

## 0. What DID run (and still passes)

```bash
python3 tool/check_project.py          # static gate: ARB parity, brackets, TODO ledger, packs
python3 tool/build_content.py --check  # school content + goal packs
python3 test/goal_pack_validator_test.py
```

Last output in the build environment:

```
✅ All static checks passed.
content ok: 10 tasks · 145 questions · 24 cards
goal packs: 2 pack(s) · 0 reviewed · 524 draft (hidden until a reviewer marks them)
goal-pack validator ok (34 problems caught on the bad fixture, 2 shipped pack(s) clean)
```

These three ARE the regression net for content and l10n. They are not a substitute for
`flutter test`.

---

## 1. Analyse and test (do this first, in this order)

```bash
flutter pub get
flutter gen-l10n                    # 40+ new ARB keys were added; generated files must be rebuilt
flutter analyze                     # expect the 2 known phaseRaceBody2/3 warnings, nothing else
flutter test                        # 418 expected cases
```

If `gen-l10n` complains about a placeholder, the likely cause is one of the new keys whose
`@`-metadata is only in `app_en.arb`. That is correct (`app_te.arb` carries translations only),
but a *typed* placeholder must exist in the English metadata — all 21 new ones do.

### Timezone independence (do not skip)

Every new date path uses `LapDay` keys (`yyyyMMdd`), never a local `DateTime`:

```bash
flutter test                                     # UTC
TZ=Asia/Kolkata flutter test                     # IST
TZ=America/New_York flutter test                 # behind UTC, crossing DST
TZ=Pacific/Kiritimati flutter test               # ahead of UTC, +14
```

New files that must pass all four:

- `test/goal/goal_plan_test.dart` — plan generation from `20261128`
- `test/goal/placement_test.dart`
- `test/goal/goal_selection_store_test.dart`
- `test/mastery/mastery_test.dart`, `test/mastery/topic_attempt_store_test.dart`
- `test/mock/mock_scoring_test.dart`

Known trap: `GoalPlanScreen` calls `LapDay.dateOfKey(todayKey)` and `showDatePicker` returns a
**local midnight**. `LapDay.keyOfDate` is the only conversion used. If a plan starts one day
early on a machine behind UTC, that conversion is the prime suspect — not the plan builder.

### One known-fragile spot to look at first if a test fails

`test/goal/goal_plan_test.dart` asserts `plan.days.last.dateKey == '20261227'` for a 30-day
horizon from `20261128`. Worked by hand: 28,29,30 Nov (3 days) + 1..27 Dec (27 days) = 30.
If that fails, the builder is off by one, not the test.

---

## 2. Screens to walk on a device (no emulator shortcuts)

Build the goal flavor **and** the school flavor; the goal surface must be invisible in school.

```bash
flutter run --dart-define=APP_FLAVOR=goals
flutter run --dart-define=APP_FLAVOR=school
```

### School build (must be unchanged)

- [ ] Me tab has **no** goal row and **no** readiness row.
- [ ] `/start`, `/me/goal`, `/me/readiness` are not reachable from any visible control.
- [ ] A deep link to `/start` renders "not available in this version", and **writes nothing**.
- [ ] Nothing in the school content changed: 10 tasks, 145 questions, 24 cards.

### Goals build

| # | Screen | What to check |
|---|---|---|
| 1 | Me → goal | Picker lists **Police Constable** and **SSC GD** as selectable; Group II shows "coming soon" and a local "register interest" that says *saved*, not *counted* |
| 2 | Target date | Picker bounded 14 days .. 186 days from today; picking a past date is impossible; the note says the road map covers **30 days**, and says it in Telugu too |
| 3 | Road map | 30 rows; today marked; day 30 is "Milestone test"; the two days before it are "Revision"; the weekly test lands on **Sunday**; the "next month opens when its content is ready" line appears |
| 4 | Session | Lesson card with 3 tap-through steps; questions come from the placement band; a wrong answer shows the explanation, not a red X only |
| 5 | Placement | 15 questions, no timer, no running score; answering 2 of the first 6 correctly stops it; the result screen shows a level and says what happens next; a second attempt the same day is refused with "try again tomorrow" |
| 6 | Explain-back | The screen says it is **self-check** and that the app does not read the answer; picking level 3 pays at most 2 XP |
| 7 | Readiness | Before 5 attempts in any topic it says "not enough practice yet", **not 0%**; afterwards the number, the coverage and the disclaimer are on one card |
| 8 | Mock | Intro says the paper is a **half** mock and that the timer is on the phone; the paper gives no feedback mid-way; the result shows marks, the split and the worst 3 topics |

### The three things to try to break

1. **Draft gate.** Set `AppConfig.showDraftQuestions = true` temporarily: content should appear.
   Set it back to `false`: **every** goal question, lesson, placement item and mock must
   disappear — all 524 are drafts. If anything survives, the gate leaks (see §4).
2. **XP cap.** Answer 30 goal questions correctly in one day. Practice XP must stop at
   `practiceXpPerDay` (40) and every write must use the `practice` kind — check the
   `pointEvents` documents, not the UI.
3. **Clock.** Move the device clock past the target date and reopen the plan. The plan must
   clamp at `progressAt == 1.0`, not throw and not show day 31 of 30.

---

## 3. Content review gates (business, not code)

- [ ] **Nothing may be marked `reviewed`.** Both packs have `index.json.syllabusVerifiedOn: ""`,
      so the validator **fails** any `reviewed` question. That is deliberate.
- [ ] A native Telugu reviewer reads: 524 stems/options/explanations/hints, 26 lessons, 9 rubrics.
- [ ] The 6 general-awareness facts in `ssc_gd` and 8 in `police_constable` get a **dated**
      official source (`sourceNote` is currently a paraphrase).
- [ ] Topic weights stay `indicative: true` until a notification is checked and dated.

---

## 4. Firestore, rules, emulator

**`firestore.rules` was NOT edited in V2.** If `git diff` shows changes there, something went
wrong.

```bash
firebase emulators:start --only firestore
# in another shell, with Java installed:
firebase emulators:exec --only firestore "cd rules_test && npm test"
```

- [ ] Existing rules tests still pass (unchanged).
- [ ] No new collection is written by the goal flow. Confirm in the emulator UI: picking a goal,
      taking placement and answering questions must produce **zero** writes to `learners/**`.
      All goal state is device-local (SharedPreferences).

### Blockers before a real parent sees this

1. **`learners/{uid}/topicStats` is required.** Readiness and the parent report currently read
   device-local counters. A new phone, a reinstall or "clear data" silently resets a child's
   measured progress to "not enough practice yet". Moving them needs a rules change **and** a
   DPDP note — both were out of scope for this build on purpose.
2. **`ssc_gd`'s shared bank is a declaration, not a runtime feature.** `pack.json.sharedBank`
   names three topics owned by `police_constable`, but `GoalPackRepository` loads one folder, so
   those three topics currently have **no questions** in `ssc_gd`. Do not switch `ssc_gd` on in a
   listing until the loader merges the shared bank (see `docs/V2-CONTENT-SCALE.md` §2).
3. **Account deletion for a learner.** `AccountDeletion.deleteLearner()` exists and is tested for
   tree coverage, but the `learners` collection does not exist and no rules cover it. Until it
   does, the 18+ path must stay off.
4. **`selfServeLearnerEnabled` must stay `false`** until the Play review of the goals listing and
   the legal read of the no-parent consent path are done. A test asserts it is false.

---

## 5. Play / listing steps (both listings)

- [ ] Kids listing (`in.mindrace.app`): goal surface absent; Data Safety unchanged.
- [ ] Goals listing (`in.mindrace.goals`): declare the local storage of goal/practice data,
      the 18+ declaration (when enabled), and that mock scores are device-local.
- [ ] `docs/V2-FLAVORS.md` §3 has the Gradle `productFlavors` block — `android/` is per machine,
      so this is applied locally, not committed.
- [ ] Telugu review of every new store-listing string and of the 47 new ARB keys.

---

## 6. Honest list of what is unverified

| Area | State |
|---|---|
| All Dart in `lib/features/{goal,mastery,mock,learner}` | **never compiled** |
| All Dart in `test/{goal,mastery,mock,learner,reminders}` | **never run** (455 cases counted, 0 executed) |
| `flutter analyze` | never run on V2 |
| Screens 1–8 above | never rendered |
| Widget/router tests | `computeRedirect` was NOT extended for goals — the goal flow is reached from Me, so the redirect function is untouched |
| Telugu copy | written by the agent, never read by a native speaker; strings are literal translations |
| Arithmetic answers in the 484-question bank | computed from the operands, but only the Python sanity checks (4 distinct options, index in range) ran |
| GK facts | paraphrased, needs a reviewer and a dated source |
| XP behaviour | the call shape matches `LearnRepository.awardPractice` as read, never executed |
| Firebase anything | not run; emulator not started |
| **Round 5 rules** (`learners/**`, `goalInterests`) | **never run** — 28 written cases + 25 existing; needs Java + `cd test/rules && npm install && npm test` |
| **`OfflineNotice`** | never rendered; the `isFromCache` path has never been observed on a device |
| **Reminder Settings row** | never rendered; the refusal snackbar path has never been seen |
| **`/me/help`** | never rendered |
| **`TopicStatsRepository`** | `join` is unit-tested; `record()` has never written to Firestore (needs an emulator) |
| **`goalInterests` write** | never written end to end; the create-once rule is tested but the client path is not |

---

## 7. Round 5 — the five commands that close the gap

Nothing below was executed in the sandbox that wrote it (no Flutter SDK, no Java). Run in this
order; each is independent.

```bash
# 1. the whole Dart suite (455 cases)
flutter gen-l10n && flutter test

# 2. static analysis, including strict-casts / strict-inference / unawaited_futures
flutter analyze

# 3. the two timezones, which is what the reminder maths claims to be immune to
TZ=Asia/Kolkata flutter test
TZ=America/New_York flutter test          # if a case fails here, a local DateTime slipped in

# 4. the rules suites (53 cases: 25 phase 7 + 18 learners + 10 goalInterests)
cd test/rules && npm install && firebase emulators:exec \
  --only firestore --project mindrace-test "npm test"

# 5. the content gates
python3 tool/check_project.py && python3 tool/check_goal_pack.py
```

**What a failure means**, in priority order:

1. `flutter analyze` errors → the code is wrong; fix it, don't relax the lint.
2. A reminder test failing only under `TZ=America/New_York` → a local `DateTime` escaped; grep
   `DateTime.now()` in `lib/`.
3. A rules case failing → read the rule before the test. Every case maps to a line in
   `firestore.rules`; the rule is the one that protects the data.
4. A Dart expectation disagreeing with the code → read both and decide which is wrong. The
   expectations were hand-worked from the spec, so a mismatch is information either way.
5. A content gate failing → do not ship that pack; `selectable: false` is the escape hatch.
