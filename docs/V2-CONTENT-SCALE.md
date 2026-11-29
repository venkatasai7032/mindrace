# V2 — Content scale: what the second pack actually cost

**Status:** written in V2.7. Every number here comes from files in this repo, not from a
planning spreadsheet. Where a number is an assumption it says so.

The purpose of this page is to answer one question honestly:

> If we add a third exam, how much work is it?

## 1. What shipped

| Pack | State | Own questions | Shared from pack 1 | Lessons | Rubrics | Mock |
|---|---|---|---|---|---|---|
| `police_constable` | active | **484** (7 topics) | — | 20 | 8 | 1 × 60 Q half mock |
| `ssc_gd` | active | **40** (2 topics) | 3 topics (reasoning, arith_basic, arith_percent) | 6 | 1 | 1 × 30 Q half mock |

Total shipped: **524 draft questions, 26 lessons, 9 rubrics, 2 mocks.** Nothing is
`reviewed`; `index.json.syllabusVerifiedOn` is empty for both packs, so the validator would
reject a `reviewed` question even if one were added.

## 2. Why pack 2 is cheap, and where it is not

The second pack is **40 questions**, not 484, because of `pack.json.sharedBank`:

```jsonc
"sharedBank": { "packId": "police_constable", "topics": ["reason_series", "arith_basic", "arith_percent"] }
```

Reasoning and arithmetic are the expensive, exam-generic skills. They are named once in the
second pack and used from pack 1's bank. What is genuinely specific to SSC GD — general
awareness facts and the shape of its English section — is the 40 questions authored here.

This is the whole scaling argument in `docs/V2-JOURNEYS.md` §5, and it holds **only if the
shared topics really are shared**. Two honest caveats:

1. **The bank is not shared at runtime.** `GoalPackRepository` loads one pack folder.
   `sharedBank` is currently a *declaration*, used by the validator and this document, not
   by the loader. A session in `ssc_gd` today draws only from `ssc_gd/questions.json`. Making
   the loader merge a shared bank is a small change (one extra `loadQuestions` call plus a
   topic-name remap) but it is **not done**, and until it is done the 3 shared topics in
   `ssc_gd` will have **no questions at all** — which is why `planHorizonDays` is 30 and why
   this limitation must be closed before `ssc_gd` is switched on in a store listing.
2. **Review cost is per copy, not per pack.** A shared question is reviewed once, so the
   saving is real for the reviewer too — provided the reviewer trusts pack 1's bank. If each
   exam board's notification changes a topic name, the mapping has to be re-checked anyway.

## 3. Cost to add a third pack (arithmetic, from the files)

Assumption: the third pack shares reasoning and arithmetic, and needs its own general
studies + subject-specific section, plus Month-1 depth.

| Line | Count | Source |
|---|---|---|
| Own questions (Month 1, 4–6 topics not shared) | 250–400 | pack 1 shipped 484 for 7 topics; pack 2 shipped 40 for 2 |
| Lessons | 8–20 | pack 1: 20 for 7 topics |
| Rubrics | 3–8 | pack 1: 8 |
| Mock (half paper) | 30–60 Q, refs only | V16 means **zero** new copies: a mock is a list of ids |
| **Reviewer hours** | **25–35 h** | at 3 min/question (Telugu read + answer check) + 20 min/lesson |
| **Cost at ₹400/h** | **₹10–14k** | the rate used in `07-open-decisions.md` |

**The mock and the placement paper now cost nothing to author** — validator rule V16
(`check_reuse`) requires them to be `{"ref": "<bank id>"}` lists rather than copies, so
adding a paper is picking ids, and fixing a bank question cannot leave a mock stale.

## 4. Where the real cost is (not questions)

1. **Telugu review.** Every shipped stem, option, explanation, hint and lesson body has a
   `te` field written by the generator. A native reviewer is the gate between `draft` and
   `reviewed`, and nothing here claims that has happened.
2. **Syllabus verification.** Weights are `indicative: true` because no notification has been
   checked. This is cheap to fix (one date in `index.json`) and expensive to get wrong.
3. **Fact freshness.** GK items carry `sourceNote` asking for a dated official source.
   A fact is not "reviewed" because it looked right in a PDF.

## 5. What must happen before `ssc_gd` is switched on

- [ ] Share the bank at RUNTIME, not just in `pack.json` (see §2.1).
- [ ] Bring `ssc_gd` to Month-1 depth: `ga_india` and `english_basics` each need ≥ 20 reviewed
      questions before the validator's per-topic minimum lets any of it be `reviewed`.
- [ ] Native Telugu review of the 40 own questions and 6 lessons.
- [ ] A dated, official source for each of the 6 general-awareness facts.
