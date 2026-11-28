# Phase 10 — Launch and growth (without the usual tricks)

**Goal:** get the app into 1,000 families in Andhra Pradesh, and keep them, without
dark patterns, fake urgency or data we promised not to collect.

This phase is mostly *operations* — but one product piece does the heavy lifting,
so it ships as code: **the parent's weekly report**.

---

## 1. What shipped in code

| Piece | Where | Why it matters |
|---|---|---|
| Weekly report (7 days per child) | `features/progress/domain/weekly_report.dart`, `data/weekly_report_repository.dart`, `profile/presentation/weekly_report_screen.dart` | the habit's proof-of-work for the person who pays |
| Pure aggregation model | `WeeklyReport`, `ReportDay` | testable without Firestore (8 cases) |
| Entry point | Me → "This week" → PIN | the week is the parent's view, not the child's |
| Index-free reads | 7 `get`s by deterministic doc id (`laps/{childId}_{dateKey}`) | no composite index to deploy, no query cost blow-up, missing day = one cheap read |

**Numbers shown:** active days, laps completed, XP, coins, quiz accuracy (finished
ladders only), games played, best day. **Never shown:** session times, device
activity outside the app, or a per-minute timeline — we did not collect it and the
report must not pretend otherwise.

Add to the beta review: a parent should be able to answer "did the habit stick this
week?" in under five seconds. If a line on that screen does not help answer it, it
does not belong there.

---

## 2. The launch checklist (sequenced, not a wish list)

**T−14 days**

- [ ] Legal entity, address and grievance phone filled into `docs/PRIVACY-POLICY.md`
- [ ] `/privacy` and `/delete` live and returning 200 (Play checks both)
- [ ] Telugu review of `legal_texts.dart`, the policy summary and all store copy
- [ ] Screenshots with a demo family named "Racer 1"/"Racer 2" — never a real child
- [ ] Play Console: Data Safety (§4 of `PHASE9-RELEASE.md`), content rating, target audience 6–10

**T−7 days**

- [ ] Closed test with 20 families (one per class band, mix of Telugu/English medium)
- [ ] Crash-free sessions ≥ 99% for 3 consecutive days
- [ ] Streak maths verified against real phones: changed timezone, phone off at 22:00, lap started at 23:50
- [ ] Support inbox has a canned first reply in Telugu and English

**T−1 day**

- [ ] `tool/build_content.py --check` green; question count printed and recorded
- [ ] `flutter test` green on a laptop with a device attached (the sandbox has no SDK — see the repo README)
- [ ] Rollback plan written: previous AAB in hand, 10% staged rollout

**T+0**

- [ ] Publish to 10% → watch crash-free, day-2 retention, refund rate for 72 h
- [ ] Answer every Play review within 24 h, in the reviewer's language
- [ ] Post in 3 Telugu parent WhatsApp/Telegram groups **as the founder**, not as an ad

---

## 3. Growth loops that fit the product

| Loop | Mechanic | Why it is not a dark pattern |
|---|---|---|
| **Weekly report → word of mouth** | the parent can share a *text* summary ("Racer 2 did 5 laps this week") from the report screen | shares the habit, not the child; no photos, no real names, no leaderboard link required |
| **Streak card** | a 1080×1080 card drawn locally (no upload) with the streak number and the app name | the child's own achievement, not a dare to friends |
| **Class-10 exam season** | content packs ("Board Revision Sprint") released via `contentBaseUrl` — new questions without an update | gives a reason to return that is about schoolwork, not coins |
| **Referral (later)** | one free month for both families after the invited child completes 5 laps | reciprocal and capped; never "invite 10 friends to unlock" |
| **School pilot** | 5 schools, one teacher dashboard each (Phase 11) | a teacher sees the same aggregated week a parent sees |

What we will **not** do, and say so publicly: push notifications that shame a
child ("Racer 2 lost the lead!"), fake countdowns on purchases, "only 2 seats
left", rating prompts aimed at a child, ads for other apps, or a leaderboard that
exposes a real name.

---

## 4. Metrics that decide the next phase

Instrumented already (`AnalyticsEvent`, Phase 7) — read these weekly:

| Metric | Definition | Beta target | Gate for Phase 11 |
|---|---|---|---|
| Activation | new account → first lap completed within 24 h | ≥ 60% | ≥ 70% |
| D1 / D7 / D30 retention | child opened the app and earned XP that day | 45 / 25 / 12% | D7 ≥ 30% |
| WLAS (weekly laps active) | children with ≥ 3 laps in a week | — | ≥ 40% of installs |
| Quiz completion | started ladders that settle | ≥ 65% | ≥ 75% |
| Parent report opens | report screen opened ≥ once per week | ≥ 25% | ≥ 40% |
| Crash-free sessions | Play Console | ≥ 99% | ≥ 99.5% |
| Refund rate | Play Console | < 3% | < 2% |

If D7 is under 20% after the closed test, **do not launch wider** — fix the daily
loop first. Growth on top of a leaky loop is paid-for churn.

---

## 5. The first 30 days after launch (realistic)

* Week 1: 10% rollout, one bug a day fixed, no new features.
* Week 2: 50%, start the school pilot conversations, publish the first "what we
  learned" note (public, honest numbers).
* Week 3: 100%, release the first content pack through hosting (no AAB needed) —
  proof that Phase 8 works in production.
* Week 4: pricing test (₹79 vs ₹99 monthly) on new installs only; existing
  subscribers keep their price, forever, in writing.

---

## 6. What is deliberately still missing

| Gap | Why it is not in this phase | When |
|---|---|---|
| Weekly email digest | needs a server (Functions) + an unsubscribe flow | Phase 11 |
| Referral codes | needs server-side validation to not be farmable | Phase 11 |
| Leaderboard across schools | needs server authority and a moderation plan | Phase 11 |
| Teacher dashboard | the hardest product surface, and the one with real privacy weight | Phase 11 |
| Ads | only if the math beats subscription — see `docs/05` §5 | probably never |

---

## 7. Definition of done for this phase

1. A parent who installs the app can answer "did my child build the habit this
   week?" from the app alone.
2. Every number on the report screen can be traced to a Firestore document — no
   derived-from-nothing statistics.
3. The launch checklist above is green, signed, and dated in the release notes.
4. Nothing in the store listing claims a number (`500 questions`, `30 habits`)
   that `tool/build_content.py` does not print today.
