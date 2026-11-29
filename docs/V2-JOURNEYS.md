# V2 — Journeys (goal packs, roadmap, placement)

**Status:** design only. **No code in this document is written.** `lib/` is untouched by V2.
**Written:** 29 Nov 2026, against `a1dc2de` (Phases 0–11 complete, 290 tests).
**Audience:** founder + next agent. Read [`AGENT-HANDOFF.md`](AGENT-HANDOFF.md) first if you are new.

---

## 0. What V2 is, in one page

Phases 0–11 built a **habit** product: a daily Lap, points, streaks, a parent report.
V2 turns the same daily loop into a **goal** product: the child is preparing for one
entrance/exam goal, on a dated roadmap, and every day's work is visibly one step toward it.

| | V1 (shipped) | V2 (this document) |
|---|---|---|
| Question the child asks | "what do I do today?" | "am I on track for **my** exam?" |
| Content unit | a shared 45-question bank | a **Goal Pack** (JSON) per goal |
| Who the child is | a sub-profile of a parent (`ChildProfile`, class 6–10) | same, **plus** an 18+ self-serve learner |
| Day shape | 3 habits + ladder + game | goal task + micro-lesson + quiz + explain-back |
| Measurement | XP, streak, badges | + master per topic, weekly test, mock, readiness % |
| Server | none (Spark) | none. **Still no Blaze, still no AI.** |

### The two hard constraints, and what they force

1. **No AI API for the first 6 months.** Everything that "feels smart" must be
   deterministic code over hand-authored content: placement, weak topics, readiness,
   pacing, explain-back grading. No LLM tutor, no generated questions, no generated
   feedback. This is a *design constraint*, not a temporary cut — see §9 R2 for why it
   is also the more defensible product.
2. **No Blaze, so no Cloud Functions.** All logic stays on-device in pure Dart, and
   `firestore.rules` remains the referee. V2 adds **no new writable economy** (§3), which
   keeps that possible.

### The one-line thesis

> A goal pack is **data**, not a feature. Adding Police → Group-2 → SSC is a JSON file,
> a validator run, and a Hosting deploy — **no app release, no code change**.

That is the only way a solo founder can serve several government-exam goals with no
server and no AI. Everything below is in service of that sentence, including the places
where I say "do not build this".

---

## 1. Pack schema + validator

### 1.1 Shape

A pack is a folder, fetched and validated exactly like today's content files. Nothing new
is invented: `ContentLoader` already does *bundled-first, remote-only-if-it-parses* with a
3-second timeout ([`content_loader.dart`](../lib/core/content/content_loader.dart)), and
`manifest.json` already carries a version + sha256 per file.

```
assets/content/goals/
  index.json                 ← the catalogue: what exists, what is "coming soon"
  police_constable/
    pack.json                ← metadata, subjects, topics, plan skeleton, rubric ids
    syllabus.json            ← official syllabus map (topics + weightage)
    questions.json           ← the bank, tagged topic + difficulty + skill
    lessons.json             ← micro-lessons (goal task + explanation + 3 min read)
    placement.json           ← 15 questions, fixed order, one per topic bucket
    mocks/
      mock_01.json           ← 100 Q, timed, sections
    rubrics.json             ← explain-back self-check rubrics (v1: 3 levels)
```

Sizes are deliberate: `questions.json` will be the only big file (target ≤ 1.5 MB for MVP,
see §5). Files are fetched **lazily, per file, with the manifest as the index**, so the
first screen does not wait on a mock paper.

### 1.2 `index.json` — the catalogue and the demand counter

```jsonc
{
  "schemaVersion": 1,
  "updatedAt": "2026-11-29",
  "goals": [
    {
      "id": "police_constable",
      "name":        { "en": "Police Constable",        "te": "పోలీస్ కానిస్టేబుల్" },
      "blurb":       { "en": "Reasoning, arithmetic, GK, English", "te": "…" },
      "state": "active",                      // active | coming_soon | retired
      "packVersion": 3,
      "packPath": "police_constable",
      "examBodies": ["tslprb", "slprb_ap"],   // where the syllabus came from
      "syllabusSourceUrl": "https://…",       // official notification PDF
      "syllabusVerifiedOn": "2026-11-20",     // a human checked it, see §6.3
      "minDays": 60,                          // shorter plans are not offered
      "notifyCount": 0                        // NOT in this file — see below
    },
    {
      "id": "group2",
      "name": { "en": "Group II Services", "te": "గ్రూప్ II" },
      "state": "coming_soon",
      "expectedBy": "2027-Q1"                 // honest, or omit
    }
  ]
}
```

**`notifyCount` is not read from the pack.** It lives in Firestore (`goalDemand/{goalId}`)
and is incremented by an existing-style transaction, because a counter in a CDN file
would be a server-ish write behind a static JSON. "Notify me" in v1 is a **local flag +
one demand increment**, and the *notification itself* waits for Phase 7b (no FCM without
a server — already documented in PHASE6 §5). Copy must therefore say "we will tell you
when it opens" only if the parent has opted into notifications; until then the button is
"register my interest" and the confirmation says exactly that. **No fake urgency, no
"only 100 seats".**

### 1.3 `pack.json`

```jsonc
{
  "schemaVersion": 1,
  "packId": "police_constable",
  "version": 3,
  "reviewStatus": "draft",             // draft | reviewed — same gate as questions
  "reviewedBy": "…",                   // omit while draft
  "langs": ["te", "en"],
  "defaultLang": "te",                 // Telugu-first, per the request
  "durationDays": 180,
  "weeklyTestDay": 0,                  // 0 = Sunday, on the lap clock
  "milestones": [
    { "month": 1, "nameKey": "phase_foundation", "testId": "milestone_01" },
    { "month": 3, "nameKey": "phase_core",       "testId": "milestone_03" },
    { "month": 6, "nameKey": "phase_mock",       "testId": "milestone_06" }
  ],
  "phases": [
    { "id": "foundation", "months": [1, 2], "topics": ["arith_basic", "reason_series"] },
    { "id": "core",       "months": [3, 4], "topics": ["arith_percent", "gk_ap"] },
    { "id": "practice",   "months": [5, 5], "topics": ["__all__"] },
    { "id": "mock",       "months": [6, 6], "topics": ["__all__"] }
  ],
  "subjects": [
    { "id": "reasoning", "name": { "en": "Reasoning", "te": "రీజనింగ్" } },
    { "id": "arithmetic" }, { "id": "gk" }, { "id": "english" }
  ],
  "topics": [
    { "id": "arith_basic", "subject": "arithmetic",
      "name": { "en": "Number system", "te": "సంఖ్యా వ్యవస్థ" },
      "weightPct": 8, "minQuestions": 60, "placementBucket": 1 }
  ],
  "lessonsPerDay": 1,
  "quizPerDay": 10,
  "rubricIds": ["rb_reasoning_why", "rb_arith_steps"]
}
```

### 1.4 `questions.json` — decide ONE thing first

Today a question is a `Question`: `classLevel 6–10`, `subject`, `difficulty 1–3`, `topic`.
A goal bank is *not* class-shaped (a 22-year-old doing police reasoning does not have a
"class level"). But the child path is class 6–10, and they must share the engine.

**Decision (recommended): do not fork the model.**
* Keep `classLevel`, and set it to the **exam band** the question belongs to; for goal packs
  use `classLevel = 10` and let the pack's own `topic` + `difficulty` drive selection.
* Keep `difficulty 1–3` = beginner / intermediate / advanced. This is the same 3 levels the
  placement test assigns (§4), so no second scale exists.
* Add **optional** fields, all backward-compatible (missing = today's behaviour):
  `goalId`, `skill` (e.g. `reason_series`), `answerType` (`mcq` only in v1),
  `explainLevels` (see 1.6), `sourceNote` (see §7.3).

Why this matters: `QuizBank` selection is seeded by `stableHash(childId|dateKey)`, filters
`classLevel <= childClass + 1`, and back-fills thin tiers. Reusing that machinery means the
goal quiz needs **no new selection engine** — only a topic filter upstream. Forking the
model means a second `Question`, a second parser, a second validator, and two ways for the
same bug to exist.

### 1.5 Validator rules (extends `tool/build_content.py`)

The existing tool is a script with `check_questions()` / `check_tasks()` /
`check_flashcards()` and a global `problems` list. V2 adds `check_goal_pack(pack_dir)` and
wires it into `main()` **without touching the three existing checks** (they stay exactly as
they are, so `questions.json` for the school product keeps working).

| # | Rule | Why |
|---|---|---|
| V1 | `schemaVersion` known; unknown = fail | a future pack must not silently half-load on an old app |
| V2 | Every `id` unique **within the pack**, and namespaced (`pc_q_0001`) | two packs share the CDN folder; `pointEvents` ids and analytics keys depend on stable ids |
| V3 | Every text field bilingual `en` + `te`, non-empty | `tool/check_project.py` already fails the build on ARB drift; content gets the same rule |
| V4 | `correct` ∈ 0..3, 4 **distinct** options per language | existing rule, reused |
| V5 | `topic` must exist in `pack.json.topics`; `subject` in `pack.json.subjects` | a typo would create an invisible topic and a false "weak" signal |
| V6 | Per topic: `count(reviewed) >= minQuestions`; per (topic, difficulty): `>= 20` | a phase that cannot be served is worse than no phase |
| V7 | `reviewStatus` respected: drafts validated but **never** counted | same gate as Phase 8 (`AppConfig.showDraftQuestions = false`) |
| V8 | `placement.json` = exactly 15 questions, ≥ 1 per `placementBucket`, no duplicates, mixed difficulty (≥ 3 each) | §4 depends on this shape |
| V9 | Every `mock_*.json`: declared `questionCount`, `secondsPerQuestion`, `sections[]` sum to the total, all topic ids valid | a broken mock is discovered on exam day otherwise |
| V10 | `rubricIds` in `pack.json` all exist in `rubrics.json`; every rubric has **exactly 3 levels** with bilingual copy for each | the explain ladder (§1.6) |
| V11 | `syllabusSourceUrl` present **and** `syllabusVerifiedOn` ≤ 12 months old | §6.3, §7.3 |
| V12 | No string in the pack may match a banned-claims list (§7.2), case-insensitive | "guaranteed", "100% selection", "confirmed job" |
| V13 | Total pack size ≤ `maxPackBytes` (MVP: 2 MB), and `index.json` ≤ 8 KB | first-run budget on a 2 GB phone |
| V14 | Optional `sourceNote` on any question that paraphrases a published paper | §7.3 — this is a legal control, not metadata |
| V15 | Duplicate **stem** detection (normalised text) across the pack | the most common content bug in a hand-built bank |

V12 and V15 are the two that earn their keep: one protects the store listing, the other
protects the child from seeing the same question twice in a week.

**Effort:** ~250 lines added to the tool, plus a `pack` fixture in `test/` that proves a bad
pack fails. The tool stays dependency-free Python (no pip) so it runs on the founder's
Windows laptop.

### 1.6 Explain Ladder v1 (3 levels) — content + rubric, not AI

The child explains the answer; the app cannot grade free text without AI, **and must not
pretend to**. So explain-back is a **self-check against a rubric the pack author wrote**:

```jsonc
// rubrics.json
{
  "rb_arith_steps": {
    "title": { "en": "Did your explanation have these?", "te": "…" },
    "levels": [
      { "n": 1, "label": { "en": "I said the answer only", "te": "…" },
        "copy": { "en": "Try again and say *why*.", "te": "…" }, "xp": 0 },
      { "n": 2, "label": { "en": "I said the steps", "te": "…" },
        "copy": { "en": "Good. Now name the rule you used.", "te": "…" }, "xp": 1 },
      { "n": 3, "label": { "en": "I said the steps AND the rule", "te": "…" },
        "copy": { "en": "That is how a topper explains it.", "te": "…" }, "xp": 2 }
    ],
    "checklist": [
      { "en": "I wrote what is given", "te": "…" },
      { "en": "I wrote the operation", "te": "…" },
      { "en": "I named the concept/rule", "te": "…" }
    ]
  }
}
```

* The child taps the checklist items (not free text — no keyboard on a ₹6k phone, and no
  text to store, which is a privacy win), then picks their level 1–3.
* **XP is capped at 2 and paid once per question per day.** That is 20% of a task — small
  enough that a child cannot farm it, large enough to be visible. It goes through the
  **existing** `practice` ledger kind at 2 XP / 0 coins (§3.3), so **no rules change**.
* The reward is for *attempting the explanation*, not for claiming level 3. Copy says so.
  Self-reported level is stored as `explainLevel` for the parent report only — it is
  never used for readiness % (§3.5), because a child can inflate it.
* Free-text typed explanations are **Phase V2.4+** and need either a server or on-device
  understanding. Do not ship a "we will check your English" promise.

---

## 2. Current-code impact (file level)

Legend: **R** reuse as-is · **C** change (small, named) · **N** new.

### 2.1 Routes, onboarding, shell

| File | | What |
|---|---|---|
| `lib/app/router.dart` | **C** | Add V2 routes (`/start` age gate, `/goal`, `/goal/:id/target`, `/placement`, `/roadmap`, `/session`, `/mock/:id`) and **one new step** in `computeRedirect` after step 6: *child/learner has no goal → `/goal`*. That function is pure and has 8 tests — extend the tests, do not rewrite the function. |
| `lib/app/router.dart` | **C** | The age gate moves **first**. Today: welcome → audience → sign-up → adult check. V2 wants age **before** sign-up. Keep `/welcome` → `/audience`; split the existing `AudienceGateScreen` answer into two routes: `under18` → today's parent path, `18plus` → new learner path. **Do not delete the adult check** — a self-declared 18+ still needs a real 18+ check for purchases and for DPDP verifiable consent (§7.1). |
| `lib/features/onboarding/presentation/audience_gate_screen.dart` | **C** | Pass the answer forward (route param or a small provider), instead of a decorative gate. Today it only routes; check its current handler before changing. |
| `lib/features/onboarding/presentation/adult_check_screen.dart` | **R** | Reused for the self-serve learner. |
| `lib/features/onboarding/presentation/*` (consent, pin, sign-in, sign-up, add-child) | **R** | Unchanged. Consent copy gains one optional checkbox (§3.6). |
| `lib/features/shell/presentation/app_shell.dart` | **C** | Fifth tab stays; `Track` becomes the goal-aware home. No new tab in MVP (a 6th tab on a 360 dp screen is a mistake). |
| `NEW lib/features/onboarding/presentation/basic_details_screen.dart` | **N** | Name, age, current studies, daily time. Writes to the learner profile (§3.1). |

### 2.2 Goal + roadmap

| File | | What |
|---|---|---|
| `NEW lib/features/goal/domain/goal_pack.dart` | **N** | Pure models: `GoalPack`, `GoalTopic`, `GoalPhase`, `Milestone`, `PackIndex`. Defensive `fromJson` like `Question`/`LapState`. |
| `NEW lib/features/goal/domain/goal_plan.dart` | **N** | Pure: given pack + start date + daily minutes + target date → 180-day skeleton, phases, weekly/monthly test days, per-day topic allocation. **Zero Flutter imports** (the rule from AGENT-HANDOFF §3). |
| `NEW lib/features/goal/domain/roadmap.dart` | **N** | The "Goal Highway": a list of waypoints with status (done / today / locked), derived, never stored. |
| `NEW lib/features/goal/data/goal_pack_repository.dart` | **N** | `ContentLoader` per file + cache. Reuses `contentSourceProvider`. |
| `NEW lib/features/goal/presentation/goal_picker_screen.dart` | **N** | Active packs selectable; others "Coming soon — register interest" + demand increment. |
| `NEW .../target_date_screen.dart`, `.../roadmap_preview_screen.dart`, `.../roadmap_screen.dart` | **N** | |
| `lib/core/content/content_manifest.dart` | **C** | Manifest already walks `files`; add pack files. Verify it tolerates unknown entries (PHASE8 says junk entries are ignored — that behaviour is now load-bearing). |

### 2.3 Session (the daily Lap, goal edition)

| File | | What |
|---|---|---|
| `lib/features/lap/domain/lap_engine.dart` | **C** | `isLapComplete()` gains a goal branch. **`AppConfig.lapRequiresQuizAndGame` flips to `true` at that moment** — PHASE2 §3 already says to reset beta streaks once when that happens. |
| `lib/features/lap/domain/lap_state.dart` | **C** | `goalId`, `goalTopicId`, `sessionKind` (`mini`\|`power`\|`test`), `explainLevel`. Additive fields with defaults — old documents parse unchanged. |
| `lib/features/lap/data/lap_repository.dart` | **C** | One `startSession` / `completeSession` pair. **No new ledger kind** (§3.3). |
| `NEW lib/features/session/domain/session_plan.dart` | **N** | Pure: builds today's *Power Session* (60 min: 1 goal task + 1 micro-lesson + 10 Q quiz + explain-back + weak-topic drill) or *Mini Lap* (15 min: 5 Q + explain-back). |
| `NEW lib/features/session/presentation/power_session_screen.dart`, `mini_lap_screen.dart` | **N** | |
| `NEW lib/features/session/presentation/explain_back_screen.dart` | **N** | Checklist + 3-level self-check (§1.6). |
| `lib/features/quiz/presentation/quiz_screen.dart` | **C** | Accept a `topicFilter` and a *quiz length* (10, not 15). The ladder stays for the school path; the goal path uses a shorter, topical set. **Do not fork the screen.** |
| `lib/features/quiz/presentation/quiz_providers.dart` | **C** | Filter by pack topics; keep `stableHash` determinism. |
| `lib/features/track/presentation/track_screen.dart` | **C** | Goal header (goal, day N of 180, countdown) + today's session card. The ring stays. |

### 2.4 Weak topics, readiness, mocks

| File | | What |
|---|---|---|
| `NEW lib/features/mastery/domain/topic_mastery.dart` | **N** | Pure: per-topic accuracy + recency → mastery 0–1 (an SM-2-flavoured schedule, §3.4). |
| `NEW lib/features/mastery/domain/readiness.dart` | **N** | Pure: Goal Readiness % (a **practice** indicator, §3.5) + honest copy keys. |
| `NEW lib/features/mastery/domain/pacing.dart` | **N** | Pure: countdown pacing — "you are 2 topics behind / on track", never "you will fail". |
| `lib/features/learn/domain/srs_review.dart` | **R** | Reused **as-is** for topic review scheduling (it is `LapDay`-backed since the timezone fix). |
| `NEW lib/features/mock/domain/mock_paper.dart`, `mock_scoring.dart` | **N** | Pure: sections, negative marking (configurable per pack, default 0), time limits, score report with per-topic breakdown. |
| `NEW lib/features/mock/presentation/mock_*_screen.dart` | **N** | |

### 2.5 Profile, parent report, settings

| File | | What |
|---|---|---|
| `lib/features/profile/presentation/weekly_report_screen.dart` | **C** | Add a goal section: sessions done, topics mastered, weak topics, weekly test score. Same "did the habit stick" discipline — still no per-minute timeline. |
| `NEW lib/features/profile/presentation/topic_report_screen.dart` | **N** | Per-topic table for the parent (behind the PIN, like the weekly report). |
| `lib/core/config/app_config.dart` | **C** | New flags, all **off** by default: `goalPacksEnabled = false`, `selfServeLearnerEnabled = false`, `mockTestsEnabled = false`. Same discipline as `premiumEnabled`/`teacherEnabled`. |
| `lib/core/config/app_config.dart` | **C** | `lapRequiresQuizAndGame` → `true` with the streak reset note. |

### 2.6 Content, tooling, tests

| File | | What |
|---|---|---|
| `tool/build_content.py` | **C** | `check_goal_pack()` + `--goal` flag + pack entries in `write_manifest()` (§1.5). |
| `assets/content/goals/**` | **N** | The pack (§6). |
| `NEW test/goal/*.dart`, `test/mastery/*.dart`, `test/mock/*.dart`, `test/session/*.dart` | **N** | Target ≥ 90 new cases: placement thresholds, plan generation across month lengths, readiness monotonicity, negative marking, mini vs power budgets. |
| `test/router_redirect_test.dart` | **C** | +3 cases for the goal step. |

**Nothing in `firestore.rules` is edited by V2 MVP** (§3). That is a deliberate design
output, not luck: the only new writes are to *learner profile fields* the rules already
allow, plus one counter collection (§3.2).

---

## 3. Data model, Firestore rules, earn table, consent

### 3.1 Three shapes of user (this is the riskiest part of V2)

| Shape | Who | Account | Where the daily loop lives |
|---|---|---|---|
| **A. Child (shipped)** | 6–10th class, parent-managed | `parents/{uid}` + `children/{cid}` | `children/{cid}` + `laps/{cid}_{dateKey}` |
| **B. Self-serve learner (new)** | 18+ declared, goal-bound, no parent | `learners/{uid}` (a **parent-shaped** doc for the same owner) | `learners/{uid}` + `laps/{uid}_{dateKey}` |
| **C. Parent's under-18 with a goal** | e.g. a 17-year-old after the same police exam | A + goal fields on the child doc | unchanged + `goalId` |

Shape **A/C** must not be broken: existing rules, existing `laps` ids and the existing
parent report all key off `parents/{uid}/children/{cid}`.

**Recommendation: make B a sibling root, not a child.**
```
learners/{uid}
  displayName, birthYear, declared18On, studiesNow, dailyMinutes,
  goalId, goalStartedOn, targetDateKey, placementLevel, medium,
  consentVersion, createdAt, updatedAt
learners/{uid}/plans/{goalId}         ← the materialised 180-day plan (read-mostly)
learners/{uid}/mastery/{topicId}      ← per-topic state (accuracy, streak, dueDateKey)
learners/{uid}/mocks/{mockId}         ← one result per attempt
```
Reusing `parents/{uid}` for an 18+ learner and storing them as their own "child" would
work with zero rules changes, but it lies in the data model — every future query would
have to know that `parents/*` sometimes means "me". A sibling collection with its own
rules block is ~40 lines and is honest.

**Rules sketch (design, do not merge until V2.1 lands):**
```
match /learners/{uid} {
  allow read, create, update, delete: if signedIn() && request.auth.uid == uid
    && (create only: no goal/mastery fields pre-set beyond defaults)
  // mirrors the child-document guards: no client-writable counters
}
```
The `declared18On` flag is **not** a claim that we verified age — see §7.1.

### 3.2 Collections in Firestore (device-writable)

| Path | Writer | Why a client can be trusted |
|---|---|---|
| `learners/{uid}` | the learner | only profile fields; points/coins are not here (§3.3) |
| `learners/{uid}/plans/{goalId}` | the learner | regenerable from (pack version, start date, daily minutes); a tampered plan changes **what is shown**, never what is earned |
| `learners/{uid}/mastery/{topicId}` | the learner | shape-bounded like `srs/{cardId}`: accuracy 0–100, streak +1, dueDateKey format-checked |
| `learners/{uid}/mocks/{mockId}` | the learner | score ≤ `questionCount × marksPerQuestion`, one doc per mock id |
| `goalDemand/{goalId}` | any signed-in user | **the only shared write**: `count` may increase by exactly 1 per write, never decrease; add a per-uid guard doc so one account cannot spam it |

`goalDemand` needs a rule like `pointEvents`: `count == resource.count + 1` on update,
`count == 1` on create, and a per-user marker `goalDemand/{goalId}/voters/{uid}` that can
only be created once. Three writes, all bounded, no server. **This is the one place a
determined user can inflate a number that we might show publicly — so we never show the
raw number in the store listing.** It is internal roadmap input only.

**New indexes:** zero. Every read above is by deterministic id, matching the existing
"no composite index" principle.

### 3.3 Earn table — V2 adds nothing

**Do not add XP kinds for goals.** The temptation is real (new feature → new points), and it
is exactly what phase 6's bug and the coin-farming risk taught us to avoid. Mapping:

| V2 action | Paid as | Amount | Ledger kind |
|---|---|---|---|
| Goal task (a lesson) | practice | 2 XP, 0 coins | `practice` (existing) |
| Micro-lesson read | *nothing* | — | — |
| Quiz answers (goal path) | quiz answer | 10/20/40 XP + 2 coins | `quiz_answer` (existing) |
| Quiz finish / perfect | quiz finish / perfect | existing | `quiz_finish` / `quiz_perfect` |
| Weekly / monthly / mock test finish | quiz finish | 10 XP + 15 coins | `quiz_finish` (existing) |
| Explain-back (any level) | practice, once per question per day | 2 XP, 0 coins | `practice` (existing) |

Consequences, all good:
* `firestore.rules` `awardIsFromEarnTable` is **unchanged**.
* `tool/check_project.py`'s ledger-kind ↔ rules cross-check keeps passing (it would fail
  immediately if someone added `kindGoalTask` without touching the rules — that is the
  guard working as designed).
* Day ceilings (600 XP / 130 coins) hold, because a 60-minute power session is
  ~2 + 10×40 (capped by the 15-answer ladder) — the ladder's own caps already bound it.
* A **mock test is not a coin faucet**: it pays the *same* `quiz_finish` line once per day,
  and its score is not XP.

If the founder later wants goal-specific XP, the change is: new `kind` + rules amount +
`AppConfig` constant + a test — one commit, gated like Phase 6.

### 3.4 Mastery (reuse SRS, do not invent a second scheduler)

`SrsReview` already models "reps, ease, interval, dueDateKey" and is `LapDay`-backed (fixed
in `a1dc2de`). Reuse its *shape* per topic:

```
mastery/{topicId}: { attempts, correct, lastSeenDateKey, dueDateKey, easeClamped, streak }
accuracy = correct / attempts            (attempts >= 5 before it counts, see below)
```

* Weak-topic list = topics with `attempts >= 5` and `accuracy < 0.6`, ordered by
  `weightPct × (1 − accuracy)` — i.e. **important and weak first**, which is the only
  ordering a student can act on.
* A topic is "due" using the same interval maths as flashcards, so a mastered topic is
  revisited on a widening interval instead of being forgotten. **Same `LapDay.addDays`
  calls, same tests.**
- Topics with `attempts < 5` are **not** called weak and **not** called mastered. They are
  "not measured yet". Showing "weak" after one wrong answer is the fastest way to lose a
  child's trust.

### 3.5 Goal Readiness % — a practice indicator, not a prediction

```
readiness = Σ (topicWeight × topicAccuracy)   over topics with attempts >= 5
            / Σ (topicWeight over those same topics)

coverage  = Σ weight of measured topics / Σ weight of all topics
```

Display rule (enforced by copy, and by a test on the formatter):

> **"Practice readiness: 62% — based on 780 questions you have answered. This is not a
> prediction of your exam result."**

* Never label it "chance of selection", "your rank", "you will pass", or a score out of 100
  that reads like a mark sheet.
* Always show `coverage`. 62% over 20% of the syllabus is a different sentence from 62%
  over 90%, and hiding that is dishonest.
* Readiness is **derived**, never stored — same rule as badges (`docs/PHASE6`): nothing to
  forge, nothing to migrate when the formula changes.
* It must be **monotonic in a plausible way**: more correct answers with a stable weight
  set cannot lower it. That is a unit test, not a hope.

### 3.6 Consent flow — unchanged; one optional line

`consens/{id}` records, `consentVersion`, the 3 booleans and the parent PIN stay exactly as
they are. V2 adds **nothing required**. Two optional, off-by-default additions, both of
which need their own consent version bump:

1. **Goal interest sharing** (for shape C): may we tell your school which goal pack your
   child selected? Default off. Same DPDP second-purpose logic as the teacher dashboard
   (`docs/PHASE11-TEACHER.md §3`) — and the same answer: *not before the lawyer*.
2. **Demand counter** (§3.2) — writes only a goal id + an increment, no child id. That is
   aggregate data with no personal element; even so it is disclosed in the privacy policy.

The **18+ self-serve learner** is a genuinely new consent path: no parent, so *they* are the
data principal. Required: a real 18+ declaration screen (not the audience gate), the same
DPDP notice, and the erasure flow must cover `learners/{uid}` (§7.1).

---

## 4. Placement + adaptive logic (pure Dart, testable)

### 4.1 Placement test

`placement.json`: 15 questions, fixed order, one per `placementBucket`, mixed difficulty
(3 easy / 6 medium / 6 hard — V8 enforces it). Adaptive-lite, two phases:

```
Phase 1  (Q1–6, all easy/medium)   →  score s1
  if s1 <= 2  →  stop early, level = Beginner        (never make a weak child take 15 Qs)
Phase 2  (Q7–15, medium/hard)      →  score s2
level = Beginner     if total <= 5
        Intermediate if 6..10
        Advanced     if >= 11
```

Properties we can test without a device:
* **Deterministic**: same pack + same answers → same level, always (no RNG).
* **Short for the struggling**: a child who gets 2 of the first 6 answers never sees the
  hard half. Placement must not feel like a punishment.
* **No ceiling effect**: 15 questions can only resolve 3 buckets; document that placement
  is "a starting point, corrected by the first 2 weeks of real answers" and make the plan
  **re-place monthly** (a monthly test that moves the level up, never down mid-week).
* **Abandonment** is not failure: quitting a placement is "not measured yet" →
  Beginner with a "we will adjust" line, and the child can retake once per day.

Outputs are 3 levels (matching `difficulty 1–3`), so **no second scale exists** (§1.4).

### 4.2 Adaptive quiz selection

Reuse `QuizBank`'s tier backfill, but order by mastery instead of by tier alone:

```
plan(day) = 2 topics due (weak/due first, weight-ordered)
          + 1 topic from the current phase (new material)
          → 10 questions, mixed difficulty weighted by level
```

Pure function `SessionPlan.build(...)` with inputs (pack, plan, mastery, dateKey, level,
minutes). Tests: never repeats a question inside a day; always fills 10 (backfill from
adjacent topics if a topic is thin); a Beginner gets ≤ 1 hard question per session; a
"Power Session" at 60 min is ≤ 10 Q + 1 lesson + 1 explain-back (so a slow phone and a slow
reader both finish inside the promised hour).

### 4.3 Timed mocks (no server, so honest about it)

* The clock is local. A modified client can pause it. **Therefore: mock scores never grant
  XP beyond the existing daily `quiz_finish` line, and never appear in any leaderboard.**
  (No leaderboard exists — PHASE6 §5.)
* Sections + countdown + negative marking live in `mock_scoring.dart`, pure and tested.
* A mock result is stored once per `mockId` per learner (`learners/{uid}/mocks/{mockId}`),
  so a replay cannot create a second result — same deterministic-id trick as `pointEvents`.
* After a mock: per-topic breakdown → the next week's plan is regenerated around the worst
  3 topics. That loop (mock → weak topics → plan) is the **real** product, not the score.

---

## 5. Content volume maths, and the MVP that fits

### 5.1 Per-pack arithmetic (6 months, 180 days)

| Line | Assumption | Per pack |
|---|---|---|
| Daily quiz | 10 Q × 180 days, 25% repeat-tolerant | **1,600** unique questions |
| Weekly test | 25 Q × 26 weeks | **650** |
| Monthly milestone | 50 Q × 6 | **300** |
| Mocks | 100 Q × 6 mocks (no reuse inside a mock) | **600** |
| Placement | 15 (can come from the bank) | 15 |
| **Question total** | at ~35% overlap between tests and the bank | **≈ 2,600–3,000** |
| Micro-lessons | 1/day, but topics repeat → 1 lesson per **sub-skill** | **≈ 120–150** |
| Explain-back rubrics | 1 per sub-skill family | **≈ 25** |
| Topics | weighted syllabus map | **≈ 40–60** |

At 3 minutes of human review each (Telugu read + answer check), 2,800 questions is
**~140 hours of reviewer time ≈ ₹35–50k at the rates in `07-open-decisions.md`** — and that
is *after* someone writes them. This is the single biggest number in this document, and it
is why the MVP is not a 6-month pack.

### 5.2 MVP: engine + ONE pack, Month 1 only

Ship a pack that is honest about being short, rather than a 180-day promise with 200
questions behind it.

| Deliverable | Volume | Reviewer time |
|---|---|---|
| Engine (models, validator, plan, mastery, readiness, session, mock shell) | 0 content | — |
| **Month 1 of Police Constable**: 6 topics, Foundation phase | **400 questions** (reviewed) + 200 drafts | ~25 h |
| Micro-lessons for those 6 topics | **20** | ~6 h |
| Explain-back rubrics | **8** | ~3 h |
| Weekly tests (4) | **100 Q**, reusing bank | ~4 h |
| One milestone test | **50 Q** | ~3 h |
| One mock (60 Q, shortened, labelled "half mock") | **60 Q** | ~4 h |
| Placement | **15 Q** | ~1 h |
| **Total** | **≈ 460 questions + 28 lessons/rubrics** | **≈ 45 h ≈ ₹12–18k** |

The plan is generated for **Month 1 only** and says so: *"Your road map covers 30 days.
Month 2 opens when we finish its content."* That is a weaker promise than 6 months and a
much stronger product than a 6-month plan that runs dry on day 22. Every later month is
another ~460 questions, so **content, not code, is the release cadence**.

`.gitignore` note: packs are big-ish but must be in git for the build to bundle them
(MVP: ≤ 2 MB, under any sane limit). If a pack ever exceeds ~10 MB, move it to
external storage and keep only `index.json` + manifest in git.

### 5.3 Offline cache (asked for, and cheap)

* Bundled copy = the pack that shipped with the app (offline works on day 1).
* Remote copy = newer pack per `manifest.json`; fetched per file, validated, else keep the
  bundled one (existing `ContentLoader` behaviour — do not write a second cache).
* **Mock papers are fetched on demand** and cached in memory only; a 600 KB file times a
  school's shared phone is not worth pinning.
* The plan and mastery are local model + Firestore; a completely offline week still works,
  and the recap syncs when the phone sees a network.

---

## 6. Pack 1 recommendation: Police Constable (Telugu states)

### 6.1 Why Police Constable first

| Reason | Detail |
|---|---|
| **Largest realistic demand in AP/TS** | tens of thousands of aspirants per cycle, and the exams are announced with a public syllabus |
| **Syllabus is small and stable** | reasoning, arithmetic, GK, English — 4 subjects, and 3 of them overlap the school product |
| **Overlap with existing content** | arithmetic + reasoning reuse the maths engine and the topic taxonomy; the school bank's `maths` questions are a starting draft set |
| **Reusable for the next 3 packs** | the same reasoning/arithmetic bank serves Group-II, SSC CGL-style and bank-clerk-style goals; only GK/current-affairs differs. **This is the real reason**: one bank, many pack fronts |
| **Short plans are plausible** | a 60–90 day plan is realistic for a notification that gives 2–3 months; it fits the MVP content volume better than a 180-day engineering goal |
| **No practical/physical test in our scope** | the physical test is out of scope and must be said so plainly (§7.2) |

Alternatives considered and rejected for pack 1: **Doctor/NEET** (syllabus is huge, coaching
market is saturated, a wrong claim is high-stakes), **Engineering/EAMCET** (same, plus
state-syllabus churn), **Group-II** (great overlap, but the exam date is far and the demand
is more "graduate optional" than urgent), **TET/teacher** (paper-2 syllabus is big).

### 6.2 Subjects and weightage (indicative — **verify per §6.3**)

| Subject | Share | Notes |
|---|---|---|
| Arithmetic | 30% | number system, percentages, ratio, time-work, interest, mensuration |
| Reasoning | 30% | series, coding, blood relations, directions, syllogism, non-verbal (v1 = text only) |
| General studies / GK | 25% | AP/TS polity, geography, history, **current affairs (perishable — see risk R4)** |
| English | 15% | grammar, vocabulary, comprehension |

Non-verbal reasoning needs images. **v1 is text-only**, so non-verbal is a `coming soon`
tag inside the pack — not a silently missing 15% of the paper.

### 6.3 The syllabus must be verified from the official notification, by a human

This is a **gate, not a step**. `syllabusSourceUrl` + `syllabusVerifiedOn` (V11) are required
by the validator, and PHASE10-style honesty applies:

* The pack's syllabus map is a **paraphrase**, never a copy of the notification text.
* Each topic carries `verifiedBy` + `verifiedOn`; the app shows "Syllabus checked against
  the official notification dated DD-MM-YYYY" on the roadmap screen.
* If a notification changes the pattern (e.g. adds a section), the pack version bumps and
  the app shows "your plan was updated" — the plan is regenerable (§3.2), so this is safe.
* **Never** say "exact exam pattern" or "as per the 2026 notification" unless the date is
  on screen.

---

## 7. Compliance

### 7.1 Minors, age gating, and the parent

| Risk | Rule |
|---|---|
| A 17-year-old self-signing up as 18+ | The age gate is **self-declared** and we say so in the notice. It is not verification. Mitigations: goal packs that are exam-oriented are 18+ by default in the catalogue (a 15-year-old is not sitting a constable exam), purchases are PIN-gated and health/ID data are never collected, and the report to a parent is unchanged. **Do not build a "verify with ID" flow** — storing ID documents is the liability (`07-open-decisions.md` D3). |
| A child uses a parent-managed account for a goal pack | Allowed, no new consent needed: it is the **same purpose** (studying) on data we already hold. |
| 18+ learner is also a data principal | Their own DPDP notice, their own erasure path (`learners/{uid}` + Auth user last), their own grievance route. **The erasure flow must be extended before shape B ships** (`account_deletion.dart` currently walks `parents/**` only). |
| DPDP children's provisions (from 13 May 2027) | No behavioural tracking, no targeted ads, verifiable parental consent — we already have none of the first two, and consent is per-child. V2 must not add inference about a child ("this child is weak at maths") beyond the topic mastery the child produced by answering. That is *their own* answer history, shown to their own parent. Keep it that way. |
| Play Families / target audience | The store listing's target audience stays 6–10th class for the school product. A **goal-pack surface aimed at 18+** is a separate listing decision: either a separate app, or an "18+ section" the reviewer must be told about. **Ask before shipping** — this is the biggest Play risk in V2. |

### 7.2 No "guaranteed success" claims — a copy rule with teeth

Banned everywhere (validator V12 fails content; a code review fails UI copy):

| Never say | Say instead |
|---|---|
| "guaranteed selection", "100% success", "job guaranteed" | "practice, planned" |
| "we predict your rank / score / chance" | "practice readiness, based on N questions you answered" |
| "toppers use this", "rank 1 method" | "a weekly plan you can follow" |
| "last date, hurry, only N seats" | the real notification date, or nothing |
| "clear the exam in 30 days" | "30 days of foundation practice" |
| anything about the **physical/medical test** | "MindRace does not prepare you for the physical test" — stated once, on the pack page |

The readiness screen carries the disclaimer **on the same screen as the number**, not behind
an ⓘ. A test asserts the formatter always includes the disclaimer string.

### 7.3 Copyright: no previous papers, no coaching material

| Do | Don't |
|---|---|
| Write original questions to the **published syllabus** | Copy "previous year question papers" from a coaching institute's PDF |
| Paraphrase a *fact* from a government notification | Reproduce a question verbatim from any paper |
| Use the official syllabus **structure** (topic names are facts) | Copy explanatory text, tables, or question stems |
| `sourceNote` on anything that closely follows a public paper | Assume "it is on the internet, so it is free" |

Government exam papers are **not** automatically public domain in India, and many are
reproduced by coaching institutes claiming copyright over their compilation. Practical
controls:

1. V14: any question marked `sourceNote` gets a human legal read before `reviewStatus:
   reviewed`.
2. No PDFs, no scanned papers, no coaching logos or names anywhere in the app or CDN.
3. GK/current affairs is written from first principles by our reviewer, citing a public
   source in `sourceNote` — never scraped wholesale.
4. If a rights-holder complains, the pack is version-bumped and the questions removed via
   the CDN without an app release (that is what the pipeline is for).

---

## 8. Phased plan, risks, and what not to build yet

### 8.1 Phases (each one shippable, each one small)

| Phase | Ships | Gate to enter | Rough size |
|---|---|---|---|
| **V2.0** | `docs/V2-JOURNEYS.md` + pack schema + **validator skeleton** with 1 fixture pack (no UI) | this doc approved | 1–2 days |
| **V2.1** | Pack models + loader + `index.json` + goal picker (active/coming-soon) behind `goalPacksEnabled` | V2.0 validator green | 3–4 days |
| **V2.2** | Basic details, target date, **plan generator** (Month 1 only), roadmap preview + Highway map | pack with 1 month of content reviewed | 4–5 days |
| **V2.3** | Placement test + level, session plan (Power/Mini), explain-back v1, track integration | 400 reviewed questions | 5–6 days |
| **V2.4** | Mastery + weak topics + readiness + parent topic report | V2.3 in the hands of 5 students | 4–5 days |
| **V2.5** | Weekly test + milestone + timed (half) mock + mock report → plan regen | mock content reviewed | 4–5 days |
| **V2.6** | **18+ self-serve learner** (new rules block, own erasure path) | **legal + Play answer** (§7.1) | 4–6 days |
| **V2.7** | Pack 2 (same reasoning/arithmetic bank, new GK front) — proves "a goal is data" | V2.5 live, pack 1 stable | 3 days + content |

The order is deliberate: **engine before content scale, one pack before two, and the 18+
account last** because it carries the legal and Play risk that could change the shape of
everything above it.

### 8.2 Honest risks (ranked by how much they can hurt)

| # | Risk | Why it is real | Mitigation | Residual |
|---|---|---|---|---|
| **R1** | **Content volume is the product, and it is not a code problem.** 2,800 questions/pack ≈ 140 reviewer-hours. | `07-open-decisions.md` risk #4 said this about the school bank; V2 makes it 6× bigger. | MVP = Month 1 only; weekly/monthly cadence is content, not releases; hire 2 reviewers before V2.3 | **High** — this decides whether V2 ships at all |
| **R2** | **"No AI" is a ceiling on perceived intelligence.** No adaptive tutoring, no free-text grading, no generated explanations. | A competitor with an LLM tutor will feel smarter in a demo. | Lean into determinism: placement, weak topics, pacing and readiness are *rule-based and explainable*, which is what a parent paying ₹79 trusts more than a chatbot. Explain-back is honest self-check, not fake grading. | Medium — product positioning, not a bug |
| **R3** | **Self-declared 18+ is not age verification.** | A determined minor can pick 18+. | Exam packs are 18+ by default, no purchases without PIN, no ID storage, disclosure in the notice | **Accepted, disclosed** |
| **R4** | **Current affairs rot.** GK/staleness has a shelf life of weeks. | A pack that is 3 months old teaches wrong facts. | `updatedAt` per topic, "current affairs as of <date>" on screen, monthly content bump via CDN, and keep current affairs ≤ 10% of GK in MVP | Medium |
| **R5** | **Readiness % becomes a promise** in a parent's WhatsApp forward. | One screenshot of "82% ready" next to "selected" is a legal and trust problem. | Disclaimer on-screen (test-enforced), never a rank/percentile, `coverage` always shown, no share card that strips the caveat | Medium |
| **R6** | **Exam pattern changes mid-plan.** | Notifications change sections/negative marking. | Plan is regenerable; pack version bump; "your plan was updated" notice; never hard-code the pattern in Dart | Low |
| **R7** | **Play policy on a mixed-audience app.** | Child product + 18+ exam surface in one listing is a reviewer question at best. | V2.6 gated on a legal/Play answer; possibly a second app or an age-gated section | **High if ignored** |
| **R8** | **Two user shapes in one codebase.** `parents/*` and `learners/*` double the paths that can drift (see the timezone bug: one shared helper stopped a whole class of bug). | Divergence shows up as "works for my daughter, not for me". | Share the domain layer (`LapDay`, `SrsReview`, plan, mastery) and never fork it; one `laps`-shaped writer; tests against both shapes | Medium |
| **R9** | **Deterministic placement can be gamed** (clear cache, retake) | A child can retake and "look advanced". | Once-per-day retake, level can move **up only** on weekly tests, and level only changes *which questions* you see — never points | Low |
| **R10** | **`goalDemand` is inflatable.** | Three bounded writes still allow a determined user to vote once. | Per-uid voter guard, never show the number publicly | Low |

### 8.3 What NOT to build yet (and why)

| Do not build | Why not | Revisit when |
|---|---|---|
| **LLM tutor / generated questions / free-text grading** | The constraint, and also: a wrong AI explanation to a 16-year-old studying for a job exam is worse than no explanation | After 6 months, if retention proves the demand |
| **Leaderboard / rank / percentile** | Client-written scores are spoofable without a server (PHASE6 §5). A public ranking of minors is a consent problem | Phase 7b + lawyer |
| **Teacher's view of goal progress** | Second purpose under DPDP; needs per-child consent (`PHASE11-TEACHER.md`) | After the fiduciary answer |
| **Payments for goal packs** | `premiumEnabled` is already off with no receipt verification. Adding a second price to a client-side entitlement doubles an existing risk | Phase 7b |
| **Full 6-month plan for an unreviewed pack** | A plan that runs dry is worse than a 30-day plan | When 3 months of content is reviewed |
| **Non-verbal reasoning with images** | Needs an image pipeline + CDN size budget + alt text | V2.5 at the earliest |
| **Push notifications for the goal** | No FCM without a server (PHASE6 §5) | Phase 7b |
| **Daily "study time" tracking** | We promised *not* to collect when the child is on the phone (`PHASE10 §1`). A "time studied" graph invites exactly that collection | Never, for a child account |
| **Mock leaderboards, "all India rank", predicted cut-offs** | Fabricated precision; no data behind it | Never without a server + real data + a lawyer |
| **A second quiz engine for goals** | Duplicate parsers, duplicate bugs | Never — filter, don't fork |

### 8.4 Definition of done for V2 MVP

1. `tool/build_content.py --check` validates a pack and fails a deliberately broken one.
2. A student can go age gate → sign-up → details → goal → target date → placement →
   roadmap → **one Power Session** and see the day counted on Track.
3. Week 2 works with the phone in airplane mode.
4. Readiness shows a number **and** its coverage **and** the disclaimer.
5. Parent sees goal progress in the weekly report, with no new data collected.
6. Zero changes to `firestore.rules`, the earn table or the consent record for the MVP path.
7. 5 real students finish 14 days without the founder in the room.

---

## 9. Decisions this document needs from you

| # | Question | My recommendation | Reversible? |
|---|---|---|---|
| V1 | Separate 18+ app/listing, or one app with an 18+ section? | One app for MVP (goal packs aimed at 18+ only in the catalogue), decide the listing split before V2.6 | Expensive later |
| V2 | Is the MVP "Month 1 only" acceptable publicly? | **Yes** — honesty beats a 180-day plan that runs dry | Yes |
| V3 | Pack 1 = Police Constable? | Yes, because the reasoning/arithmetic bank resells into 3 more packs | Yes |
| V4 | Explain-back = checklist self-check (no free text)? | Yes for v1 | Yes |
| V5 | Do under-18 children get goal packs at all? | Yes (same consent), but the catalogue leads with "after 17+" framing | Yes |
| V6 | Does readiness appear on the parent report? | Yes, with coverage + disclaimer | Yes |
| V7 | Who verifies the syllabus, and how often? | A named reviewer, per pack, ≤ 12 months (validator V11) | No — make it a person |

---

## 10. Copy bank (Telugu-first, so nothing is invented at the last minute)

| String | Telugu (draft — needs native review) | English |
|---|---|---|
| Goal picker title | మీ లక్ష్యాన్ని ఎంచుకోండి | Choose your goal |
| Coming soon | త్వరలో వస్తుంది | Coming soon |
| Register interest | ఆసక్తి నమోదు చేయండి | Register my interest |
| Interest saved | మీ ఆసక్తి నమోదు అయింది. ప్యాక్ సిద్ధమైనప్పుడు యాప్‌లో కనిపిస్తుంది. | Saved. The pack will appear in the app when it is ready. |
| Placement intro | 15 ప్రశ్నలు. ఇది పరీక్ష కాదు — మీ స్థాయిని తెలుసుకోవడానికి. | 15 questions. Not an exam — just to find your level. |
| Placement early exit | సరే, ఇక ఇబ్బంది పెట్టను. ఇక్కడి నుంచి మొదలుపెడతాం. | That is enough — we will start from here. |
| Readiness | సాధన సిద్ధత: {n}% — మీరు జవాబిచ్చిన {q} ప్రశ్నల ఆధారంగా. ఇది ఫలిత అంచనా కాదు. | Practice readiness: {n}% based on the {q} questions you answered. This is not a prediction of your result. |
| Coverage | ఇది సిలబస్‌లో {c}% మాత్రమే. | This covers only {c}% of the syllabus. |
| Explain-back | మీ మాటల్లో చెప్పండి | Say it in your own words |
| Explanation level 1/2/3 | జవాబు మాత్రమే / స్టెప్పులు / స్టెప్పులు + నియమం | Answer only / steps / steps + rule |
| Not measured yet | ఇంకా కొలవలేదు | Not measured yet |
| Plan horizon | మీ రోడ్ మ్యాప్ 30 రోజులకు. 2వ నెల కంటెంట్ సిద్ధమైనప్పుడు తెరుచుకుంటుంది. | Your road map covers 30 days. Month 2 opens when its content is ready. |
| No guarantee | మేము ఉద్యోగ హామీ ఇవ్వము. సాధన మాత్రమే. | We do not guarantee a job. We guarantee practice. |

---

## 11. Open technical questions (for whoever builds it)

1. **`_read` in `lap_repository.dart` assumes a `children/{cid}` shape.** A learner-shaped
    daily loop needs either a second reader or a small adapter. Decide in V2.1, before the
    session screen exists — this is the most likely place for R8 divergence.
2. **`QuizBank.ladder()` is 15-question and tier-shaped.** The goal path needs 10 questions
    filtered by topic. Extend the selector with an optional `topics`/`length` argument
    (default preserves today's behaviour and its 42 tests) rather than adding a method.
3. **Pack files under `assets/content/goals/` need `pubspec.yaml` asset registration** —
    the folder glob `assets/content/` may not recurse. Check in V2.1; if it does not, list
    the pack directory explicitly.
4. **`manifest.json` currently lists 3 files.** Either it grows to N pack files (simple) or
    each pack gets its own manifest (cleaner, more requests). Recommendation: one manifest,
    nested `packs: { police_constable: { v, files } }`, because `ContentManifest` already
    tolerates unknown entries.
5. **Hindi/other languages** are out of scope; `langs: ["te","en"]` is asserted by V3.
