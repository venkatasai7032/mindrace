# V2 — Decisions record

**Status:** recorded 29 Nov 2026. These are the answers the build runs on. Overrule any of
them by editing this file — the code reads its defaults from `AppConfig`, so a reversal is
a small change, not a rewrite.

Legend: **F** = founder decision · **A** = agent default (founder may change)

---

## D-V1 · Play listing split — **one codebase, two flavors** — **F**

| Flavor | App id | Listing audience | Contents |
|---|---|---|---|
| `school` | `in.mindrace.app` | **Play Families**, ages 6–10 class | Track · Learn · Race · Play · Me (today's product) |
| `goals` | `in.mindrace.goals` | **18+**, general audience | goal packs, placement, roadmap, sessions, mocks, readiness |

Why two listings and not one: a Families listing cannot hold an 18+ exam-prep surface, and
an 18+ listing is not allowed to target children. One listing cannot honestly be both. Two
flavors keep one codebase.

What that costs: two listings to maintain, two sets of Data Safety answers, two release
trains. What it buys: the school product keeps its Families status (the thing that took
Phase 9 to earn), and the goal product can say "18+" without a reviewer argument.

Implementation: `APP_FLAVOR` is a compile-time constant (`--dart-define`), read once in
`AppConfig`. **No runtime toggle** — a flag that can flip at runtime would mean the school
build contains an 18+ surface it must never show. Details and the exact Gradle blocks:
[`V2-FLAVORS.md`](V2-FLAVORS.md).

Consequence recorded here so it is not rediscovered later: **the `goals` flavor does not
show the school Lap** (habits/games) and the `school` flavor does not show goal packs.
Sharing is at the domain layer (economy, day maths, SRS, plan, mastery), where sharing is
free of policy risk.

## D-V2 · Month-1-only public promise — **YES** — **F**

The roadmap screen states its horizon: *"Your road map covers 30 days. Month 2 opens when
its content is ready."* Enforced by data, not optimism: `pack.json.planHorizonDays = 30`
and the plan generator refuses to emit days it has no content for.

## D-V3 · Pack 1 = Police Constable — **YES** — **F**

Chosen because the reasoning + arithmetic bank resells into Group-II, SSC-style and
bank-clerk-style packs; only GK/English differ. `syllabusVerifiedOn` is **empty** in the
shipped pack (a validator gate, §1.5 rule V11), and every weight is marked `indicative`.

## D-V4 · Explain-back = rubric self-check, no free text — **A (default kept)**

Three levels, checklist taps, XP capped at 2 via the existing `practice` ledger kind. No AI,
no free-text grading, no claim that we understood what the child wrote. A free-text box
would store a child's writing for no measurement — a privacy cost with no benefit.

## D-V5 · Under-18 children may use goal packs — **A**

Same purpose (studying), same consent, no new data. The catalogue does not lead with exam
claims for a 15-year-old: goal packs are labelled "after 17+" on the picker, and the
`school` flavor surfaces them only through the parent's Me tab.

## D-V6 · Readiness % appears on the parent report — **A**

With `coverage` and the disclaimer **on the same screen**, never as a rank or a prediction.
The formatter is unit-tested to always emit the disclaimer.

## D-V7 · Syllabus verification — **A**

A named human per pack, re-checked at least every 12 months (validator V11). Not automatable:
the source is a government notification in PDF form. The reviewer's name and date ship in
`pack.json`; the app shows "syllabus checked against the official notification dated …".

## D-V8 · Earn table untouched by V2 — **A**

Every V2 action maps onto an existing ledger kind (`practice`, `quiz_answer`,
`quiz_finish`, `quiz_perfect`). No new kind, no `firestore.rules` change on the MVP path,
day ceilings unchanged. Rationale in `V2-JOURNEYS.md` §3.3: a new kind would need a rules
change, a new `AppConfig` constant and a new test — and the coin-farming risk that cost us
Phase 6 is exactly what that gate protects.

## D-V9 · `learners/{uid}` is a sibling of `parents/{uid}` — **A**

An 18+ learner is not their own child. Reusing `parents/*` would work with zero rules
changes but would lie in the data model forever. One small rules block instead.

## D-V10 · Adult path ships **off** — **F**

`AppConfig.selfServeLearnerEnabled = false` until the legal/Play answer lands. The
parent-managed path (a child with a goal) is **on** for beta, because it needs no new
consent and no new rules.

---

## Flags introduced by V2 (all read once, compile-time)

| Flag | Default | Meaning |
|---|---|---|
| `AppConfig.appFlavor` | from `--dart-define=APP_FLAVOR` | `school` \| `goals` |
| `AppConfig.goalPacksEnabled` | `true` on `goals`, `false` on `school` | goal surfaces exist |
| `AppConfig.selfServeLearnerEnabled` | `false` | 18+ sign-up path |
| `AppConfig.mockTestsEnabled` | `true` (goals flavor) | timed mocks |
| `AppConfig.showIndicativeSyllabus` | `true` | show the "indicative weights" line |

## What is still open (not blocked by V2 code)

1. The lawyer's answer on the fiduciary question (teacher surface, and now the 18+ path).
2. Play Console: second app creation, `goals` Data Safety answers, 18+ content rating.
3. Content: 460 drafts exist, **0 reviewed**. A Telugu-speaking reviewer must approve before
   any of it reaches a child (`AppConfig.showDraftQuestions == false` already enforces it).
