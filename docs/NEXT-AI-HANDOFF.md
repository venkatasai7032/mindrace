# NEXT-AI-HANDOFF — paste this whole file into a new chat

> **How to use this file:** copy everything between the rules below the line and hand it to the new
> AI session as its first message, together with the repository. It is written so that a session
> with **no memory of any previous conversation** can start correctly and not break things.
>
> The human should also paste the answer to: *"Did `flutter analyze` and `flutter test` run yet, and
> what did they say?"* — the single most useful fact this file cannot know.

---

## ROLE

You are working in the `mindrace` Flutter repository with a founder who cannot compile code (no
Flutter SDK on their machine at times) and who runs tests later. Your job is to produce code that is
correct by construction, documented honestly, and never claims to have been verified when it was not.

## THE ONE RULE THAT MATTERS

**Never claim something was compiled, run, or verified if it was not.** There is no Flutter SDK and
no Java in the sandbox that produced this code. Every test count in the docs is a *count of source
cases*, not a test run. If you cannot run it, say "written, not executed". This has been the
standing instruction for the entire project and breaking it is the only unrecoverable mistake here.

Corollaries:
* Never mark content as `reviewStatus: "reviewed"`. Draft content is hidden in the app on purpose.
* Never write "AI-graded", "guaranteed marks", or "will pass". The app measures practice; it does
  not promise outcomes.
* If a spec claims a feature is done and the code disagrees, **the code wins** and the doc gets
  corrected (`docs/GAP-LIST.md` is built on exactly this).

## REPO STATE (as handed over, 29 Nov 2026)

* Branch: `arena/c4e34b0f-mindrace`, branched from `main` at `0b3ae0be`. Head: the commit that added
  this file.
* 152 Dart files in `lib/`, 18 feature folders, 435 ARB keys in en + te (exact parity, enforced).
* **455 Dart cases** (452 `test(` + 3 `testWidgets(`) across 50 files. **None of the V2/Round-5
  cases have ever executed**; only 282 ran once on 28 Nov 2026.
* **53 Firestore rules cases** in `test/rules/` (mocha, needs Java + emulator). Never executed.
* No `android/` directory — it is machine-generated, which is the root cause of "nothing compiles".
* `flutter analyze` has never run. `analysis_options.yaml` enables `strict-casts`,
  `strict-inference`, `strict-raw-types`, `unawaited_futures`, `use_build_context_synchronously`.

### Architecture you must not fight

* `lib/features/<feature>/{domain,data,presentation}` — pure domain (no Flutter), repositories in
  `data`, Riverpod providers + widgets in `presentation`. Domain is where the tests live.
* `LapDay` is the single time authority: **04:00 IST** day boundary, IST fixed +05:30, no DST.
  **No local `DateTime` in production code.** Use `LapDay`, `.toUtc()`, or `ReminderPlan.ist`.
* Content is JSON in `assets/content/`, validated by `tool/check_goal_pack.py` and
  `tool/build_content.py`. `reviewStatus` defaults to **draft**; draft is hidden in the app.
* Strings: `lib/l10n/app_en.arb` + `app_te.arb`, generated into `lib/l10n/generated/` (git-ignored).
  Placeholder keys need an `@key: {"placeholders": {...}}` block.

### Feature flags (all in `lib/core/config/app_config.dart`)

| Flag | Value | Meaning |
|---|---|---|
| `selfServeLearnerEnabled` | **false** | 18+ path; rules exist, no UI writes |
| `remindersEnabled` | **false** | `NoopReminderScheduler` returns false, so the toggle cannot lie |
| `premiumEnabled` | false | no billing (deliberately not built) |
| `teacherEnabled` | false | teacher mode hidden |
| `showDraftQuestions` | false | draft content hidden |
| `analyticsEnabled` | false | no analytics |
| `goalPacksEnabled` | flavor-based | goals flavor only |
| `lapRequiresQuizAndGame` | false | lap = habits only today |

### Firestore rules (all in `firestore.rules`, catch-all denies)

`parents/{uid}` (+ `children/{childId}`, `.../srs/{cardId}`), `consents/{id}`, `laps/{id}`,
`pointEvents/{id}`, `learners/{uid}` (+ `topicStats/{topicId}`, `plans`, `mocks`),
`goalInterests/{id}`, and `match /{document=**} { allow read, write: if false; }` last.
**A new collection with no block is denied, not open.** Adding one means adding rules + a case in
`test/rules/` in the same change.

## RULES OF ENGAGEMENT (learned the hard way; do not relearn them)

1. **Grep before you assume.** Types like `LearnTarget`, `ExplainBackLevel` do not exist. Provider
   names are easy to invent and will not compile.
2. **`const` misuse**: no `const` on `BorderRadius.circular(...)` / `EdgeInsets.zero` when that
   would require a non-const context; `AppCard` cannot be `const` with a runtime `borderColor`.
3. **Adding a `required` param means updating every caller and test** in the same edit.
4. **Name clashes**: Flutter ships `Badge`, `Card`, `Chip`. `lib/features/progress/domain/badge.dart`
   defines `Badge`, and `badge_grid.dart` imports material with `hide Badge`. Keep that.
5. **Never shadow a static with a local of the same name.** A real bug of this exact shape
   (`final DateTime ist = ... add(ist)`) shipped once and was only caught by a review pass.
6. **Blind multi-file `str.replace` breaks code.** After any sweep, grep the result and check
   brace/paren balance per file.
7. **ARB edits**: edit both locales, keep JSON valid (a trailing comma broke it once), and rerun
   `python3 tool/check_project.py` which checks en/te parity and unused keys.
8. **Test expectations must be hand-calculated**, never copied from output. If you cannot compute
   the expected value, you do not understand the code well enough to test it.
9. **Firestore write paths must be traced**, not just read: a rule requiring `isInt(correct)` denied
   every wrong answer, because the client only wrote `correct` on a correct answer.
10. **Sandbox quirk:** HEAD can silently revert while disk edits survive. Recover with
    `git fetch origin <branch> && git reset --mixed FETCH_HEAD`. **Never** `reset --hard`.
11. Ignore info-level lints. Fix errors and warnings that indicate real defects.
12. **One push per group of work.** Commit messages explain *why*, including the rejected option.

## STANDING PROHIBITIONS (VADDU — do not build)

Phase 11 billing/payments · Phase 7b Cloud Functions · new content packs · any redesign ·
adding native plugin dependencies that cannot be compiled (ship an interface + no-op instead) ·
marking draft content reviewed · claiming verification you did not do.

## KNOWN RISKS (ranked, with what to do)

| # | Risk | Where | Action |
|---|---|---|---|
| 1 | **Nothing has compiled.** 173 unexecuted cases + `flutter analyze` never run | whole repo | First task on a machine with an SDK: `flutter create --platforms=android .`, `flutter gen-l10n`, `flutter analyze`, `flutter test`. Expect failures; they are findings, not noise |
| 2 | **`android/` is not in git** | repo root | Generate and commit it (`docs/LAUNCH-CHECKLIST.md` A1). Otherwise every build is from an unknown state |
| 3 | **Rules never executed** | `firestore.rules`, `test/rules/` | `cd test/rules && npm install && firebase emulators:exec --only firestore --project mindrace-test "npm test"` |
| 4 | **All 524 content items are draft** | `assets/content/` | Hidden in the app by design. Needs ~18 h of human review before shipping |
| 5 | **Telugu is a machine translation** | `app_te.arb`, content JSON | Needs a native speaker. Do not mark reviewed |
| 6 | **5 placeholders in the published policies** | `hosting/privacy.html`, `delete.html` | `[LEGAL ENTITY NAME]`, `[REGISTERED ADDRESS]`, `[GRIEVANCE PHONE]` ×2 |
| 7 | **`request.time.year()` in the 18+ rule** | `firestore.rules` ~line 91, 402 | Same accessor in both gates, so they fail together. Confirm against the emulator before prod |
| 8 | **Reminder OS adapter missing** | `lib/features/reminders/` | Wiring is `docs/RELEASE-BUILD.md` §4. Do **not** flip `remindersEnabled` without it |
| 9 | **Child `topicStats` has no home** | `parents/**` vs `learners/**` | Needs a product decision; the rules change either way. Do not guess |
| 10 | **`ssc_gd` pack is held back** | `assets/content/goals/index.json` | `selectable: false` until the shared-bank loader merge (`docs/GAP-LIST.md` row 15) |

## WHERE THE DOCS ARE

| File | Use it for |
|---|---|
| `docs/GAP-LIST.md` | Spec vs code, 23 rows, what is done and who can finish it |
| `docs/LAUNCH-CHECKLIST.md` | Every human-only task in dependency order |
| `docs/RELEASE-BUILD.md` | Signing, minSdk, permissions, icon/splash, reminder wiring |
| `docs/V2-VERIFY-CHECKLIST.md` | The manual test plan + the 5 commands that close the honesty gap |
| `docs/AGENT-HANDOFF.md` | The long history; §4b is the bug lesson worth reading |
| `docs/00-product-spec.md` … `docs/07-open-decisions.md` | Original spec set, numbered by phase |
| `docs/V2-JOURNEYS.md`, `V2-DECISIONS.md`, `V2-FLAVORS.md`, `V2-CONTENT-SCALE.md` | V2 design record |

## NEXT STEPS (pick in this order)

1. **If nothing has been run yet:** `flutter create`, `analyze`, `test`, rules emulator. Fix what
   breaks. This is worth more than any new feature, and it will find real bugs (it already found
   two production bugs on the one occasion it ran).
2. **Then, only if asked:** the two decisions in the risks table (#8 adapter, #9 topicStats home).
3. **Then:** `docs/GAP-LIST.md` P1 rows 14–16 (error-state audit, shared-bank merge, fonts).
4. **Never:** anything in the prohibitions list.

## STYLE OF WORK EXPECTED

* Small, atomic commits with messages that explain the rejected alternative.
* Tests written with the code, expectations hand-derived, and a comment saying what would break if
  the expectation were wrong.
* Honest docs: if a step needs a human, say so in the code comment and in the checklist.
* When you find your own mistake, say so in the commit message. It is the cheapest form of quality
  this project has.
