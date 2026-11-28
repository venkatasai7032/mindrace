# 00 — MindRace Product Specification (v1.0)

**Owner:** Founder / CTO
**Status:** Phase 0 baseline — approved decisions in `07-open-decisions.md`
**Last updated:** 28 Nov 2026
**Audience:** engineer (you), designer, content lead, lawyer, future investor

> **In one line:** MindRace is a 10-minute daily learning race for Class 6–10 students —
> three healthy habits, a 15-question quiz ladder, and a brain game — wrapped in
> streaks, levels and class-wise leaderboards, in Telugu and English.

---

## 1. The problem (and the one insight we are betting on)

A Class 8 student in Nandyal or Tirupati has two study problems:

1. **She doesn't know *how* to study.** Nobody taught her active recall, spaced revision
   or Pomodoro. She re-reads the textbook, feels productive, and forgets by Friday.
2. **Nobody makes her show up daily.** Tuition is twice a week. School tests are monthly.
   Between them, there is zero daily feedback loop.

YouTube solves "explain this chapter". It does **not** solve "make me practise for
10 minutes every day, and show me I'm improving". That's a habit product, not a content
product — and habit products are won with loops, streaks and identity, not video libraries.

**The insight:** Indian students already understand *competition* (cricket, KBC,
"Meelo Evaru Koteswarudu"). Competition is the cheapest motivation available. But pure
competition punishes the weak student and she quits. So we run **two scoreboards at once**:

- **Race yourself** (personal best, streak, level) → everyone can win, every day.
- **Race your class** (weekly leaderboard) → the top 20% get bragging rights and pull
  their friends in.

> Design rule that follows from this: *no screen may make a low-scoring child feel small.*
> No public "you are 4,182nd". No red X counters. No loss framing.

---

## 2. Positioning

| | |
|---|---|
| **Category** | Daily study-habit app (not a video course, not a doubt app, not a test series) |
| **Tagline** | Learn daily. Race your mind. Win big. |
| **Telugu line** | రోజూ నేర్చుకో. మనసుతో పోటీపడు. పెద్దగా గెలుచుకో. |
| **Wedge** | The 10-minute daily Lap that fits between school and tuition |
| **Who pays** | Parent (₹79/mo). Student is the user, parent is the customer — we must design for both. |
| **Moat (build toward)** | (a) Telugu-first content depth, (b) habit/streak graph per child, (c) school/teacher distribution |

### Why now
- Cheap Android + ₹200/month data is universal in AP/TS tier-2/3 towns.
- Parents already pay ₹500–2,000/month for tuition; ₹79 is an easy "pocket money" decision.
- DPDP Rules are now notified (13 Nov 2025). Big players will retrofit consent; a new app
  designed consent-first has a clean runway and a real trust story for schools.

### What we are deliberately NOT
- ❌ Not a video course (Byju's/Aakash territory, capital-heavy, we lose).
- ❌ Not a doubt-solving/chat app (moderation + safety + cost nightmare for children).
- ❌ Not a school ERP (that's the Phase 11 B2B product, sold to principals, different buyer).
- ❌ Not exam-crash-course (Class 10 board blitz) in v1 — it's a daily habit product.

---

## 3. Personas

### P1 — "Sruthi", 13, Class 8, Telugu medium, government school, Nandyal
- One shared family phone (Redmi 9A, 3 GB RAM, sometimes 2G).
- Studies because Amma says so. Loves KBC, cricket, YouTube shorts.
- **Fear:** being called stupid in front of class. **Win:** a streak she can show her friend.
- **Design implications:** 30 fps on a ₹7k phone, < 40 MB download, offline-tolerant,
  Telugu UI by default, no English-heavy copy, gentle failure states.

### P2 — "Ravi", 41, father, kirana shop owner, pays for the app
- Wants marks. Distrusts "games". Has 4 minutes/day to check.
- **Win:** a Sunday WhatsApp message: "Sruthi did 6 laps this week, 82% accuracy in Science,
  weakest topic: Mensuration."
- **Design implications:** parent zone in Telugu, weekly report, no dark patterns, cancel
  in 2 taps, price anchored against tuition.

### P3 — "Lakshmi", 29, tuition teacher, 40 students, wants a differentiator
- Will recommend the app if it makes her students' parents happy and costs her nothing.
- **Win:** a class code + a leaderboard of *her* students + a printable weekly report.
- **Design implications:** "Class Group" codes exist from Phase 6; teacher dashboard Phase 11.

---

## 4. Jobs to be done

| When | I want to | So that |
|---|---|---|
| 7:30 pm, homework done | finish today's lap in 10 min | I keep my streak and feel productive |
| Before a unit test | revise the chapter quickly | I don't blank out in the exam |
| After a bad quiz | try again / see what I got wrong | I improve instead of giving up |
| Sunday evening | see where I stand in my class | I feel like I'm winning something |
| Parent, Sunday | know if this app is working | I decide whether to keep paying |

---

## 5. Product principles

1. **Ten minutes, not ten hours.** Every daily loop must be finishable in one sitting,
   on 2G, with one thumb.
2. **Two scoreboards.** Personal best always; rank only as a bonus, never as the headline.
3. **Kind failure.** Wrong answer → explanation + "try a similar one", never a red X storm.
4. **Progress you can feel.** XP bar, level, streak flame, "personal best" badges.
5. **Server is truth.** The client never awards points. (Anti-cheat + trust.)
6. **Consent before collection.** No account, no analytics event, no notification token
   before the parent's consent is recorded.
7. **Telugu is not a translation.** Telugu content is authored/reviewed in Telugu, not
   machine-translated from English. Same for questions.

---

## 6. The core loop: the Lap

**A Lap = one study day.** Day boundary is **04:00 IST** (so a 12:30 am study session
counts for the previous day — students study late, don't punish them for it).
`dateKey` is computed server-side; the client never sends a date.

```
             ┌────────────────────────────────────────────────┐
             │                   A LAP                        │
             │                                                │
  open app → │  3 daily tasks   +   1 quiz ladder   +  1 game  │ → lap complete
             │  (habits)            (15 Qs)           (brain)  │
             └────────────────────────────────────────────────┘
                     ↓ each step gives XP + coins immediately (dopamine)
                     ↓ lap complete → streak +1, lap bonus, confetti
                     ↓ 7-day streak → badge + Pit Stop Pass
```

### 6.1 Lap completion rule

A lap is **complete** when all three are true:

| Component | Requirement | Why |
|---|---|---|
| Tasks | **3 of 3** daily tasks marked done | habits, not optional |
| Quiz | ladder **finished** (banked, won, or lost) — not necessarily won | reward effort, not only skill |
| Game | 1 game session with ≥ 60 s or ≥ 1 round completed | prevents 2-second spam |

Partial progress is visible on the Track screen as `2/3` rings. **No penalty for partial** —
you just don't get the bonus, and the streak doesn't move.

### 6.2 Streak rules

- Streak +1 on lap complete.
- Missed day → if the child holds a **Pit Stop Pass** (freeze), it auto-applies and the
  streak survives (max **2 passes/week**, hold max 2).
- No pass → streak resets, but the child gets a **Comeback Bonus** (50% of yesterday's XP
  on their next lap) and a friendly card: "Pit stop! Your engine's still warm." No shame.
- Streak milestone badges: 3, 7, 14, 30, 60, 100 days.
- **Never** sell streak protection for money (Play Families + fairness). Coins only.

### 6.3 Daily schedule (IST)

| Time | What | Channel |
|---|---|---|
| 07:30 | "Good morning, racer" (optional, parent-set) | local notification |
| 17:30 | "2 tasks left in today's lap" | FCM (only if lap incomplete and child opted in) |
| 20:30 | Last call (only if 1 component left) | local notification |
| Sun 18:00 | Parent weekly report | FCM to parent device / WhatsApp later |
| Sat 18:00 | Weekly Grand Race opens | FCM to all |
| 21:30–07:00 | **Quiet hours — no pushes** | hard rule |

Max **2 pushes/day** to a child. Every push is a "come back and win", never FOMO/threat.

---

## 7. Economy

Two currencies, deliberately separated:

| | **XP (points)** | **Coins** |
|---|---|---|
| Purpose | level progression, identity | cosmetic shop, passes, lifelines |
| Earned by | everything | everything |
| Spent on | nothing (never spendable) | avatars, themes, streak pass, extra lifeline |
| Buys advantage? | no | small convenience (extra lifeline), never rank |

### 7.1 Earn table (daily caps enforced server-side)

| Action | XP | Coins | Daily cap |
|---|---|---|---|
| Daily task completed | 10 | 5 | 3 tasks |
| Quiz: correct answer (seg 1 / 2 / 3) | 10 / 20 / 40 | 2 | 15 Qs |
| Quiz: finish ladder | 10 | 15 | 1 rewarded ladder |
| Quiz: perfect 15/15 | +50 | +20 | 1 |
| Game session | 15 | 10 | 2 sessions |
| **Lap complete bonus** | **25** | **25** | 1 |
| Streak bonus | +5 × min(streak, 7) | 0 | 1 |
| Practice quiz (beyond 1st ladder) | 25% of above | 0 | unlimited, XP-capped at 40/day |
| Parent-confirmed task | +5 | +5 | 3 tasks |

**Max realistic day:** ≈ **455 XP / ≈ 90 coins**.
**Level curve (cumulative XP):** Rookie 0 · Driver 1,000 · Racer 3,000 · Champion 8,000 ·
Legend 20,000 → Driver in ~4 active days, Racer in ~2 weeks, Legend in ~3 months of
near-daily play. Levels are **never lost**, even after a long break.

### 7.2 Coin sinks

| Item | Price | Notes |
|---|---|---|
| Pit Stop Pass (streak freeze) | 150 | hold max 2, also earned free every 7-day streak |
| Extra lifeline (one quiz) | 60 | cosmetic-difficulty, not rank |
| Avatar items (cap, helmet, goggles, jersey, mascot skins) | 200–800 | the main sink |
| Track themes (dark, stadium, monsoon) | 400–600 | long-term sink |
| **No** loot boxes, no random drops, no coin→real money, no coin purchase with ₹ | — | Play Kids policy + ethics |

**Coin/XP inflation control:** every sink is cosmetic; the only functional purchase is a
streak pass, capped at 2. If we later add a coin pack for ₹ it must be cosmetic-only and
parent-gated — see `07-open-decisions.md` (#9).

### 7.3 Quiz ladder (Koteswarudu-style) — scoring detail

15 questions, 3 difficulty segments, two **Pit Stops**.

```
Q1─Q5 (easy)   10 pts each   ──► PIT STOP @ Q5   (bank 50, can quit)
Q6─Q10 (medium) 20 pts each  ──► PIT STOP @ Q10  (bank 150, can quit)
Q11─Q15 (hard)  40 pts each  ──► WINNER         (350 + 50 perfect bonus)
```

- **Wrong answer before a pit stop** → you drop to the last banked pit stop value
  (Q1–Q5 wrong → 0; Q6–Q10 wrong → 50). This is the tension that makes it fun.
- **Wrong answer after Q10** → you keep 150 and go home with a "Champion's Exit" screen.
- **Lifelines** (per ladder): 50-50 ×1, Skip ×1, Hint ×1 (free tier gets 2 lifelines/day;
  premium gets 3; extra lifeline purchasable with coins).
- **Timer:** 45 s (Class 6–7) / 35 s (Class 8–9) / 30 s (Class 10). Timeout = wrong, no
  shame copy ("Time's up, racer — here's the answer").
- **Question mix:** 60% current class, 20% previous classes (spaced revision), 20%
  reasoning + current affairs (age-appropriate).
- **Answers are validated server-side.** The client never receives `correctIndex`
  before answering (see `03-data-model.md` §9).

**IP note:** the *format* of a ladder quiz is not protectable, but we must not copy
Koteswarudu branding, question text, music, host lines or set design. Our theme is a
**race track**, not a TV studio. Flagged for legal review.

### 7.4 Games (Phase 4)

| Game | Skill | Session | Difficulty |
|---|---|---|---|
| Memory Match | working memory | 6 pairs, 90 s | easy/med/hard (grid 3×4 → 4×5) |
| Sequence Memory | attention span | 3 → 12 steps | adaptive (+1 each success) |
| Quick Maths | processing speed | 60 s sprint | + − × ÷ by class |

All three are **single-player, no leaderboard pressure**, and feed a "Brain Score" that
does not affect rank.

---

## 8. Weekly Grand Race (Phase 6)

- **Window:** Saturday 18:00 → Sunday 21:00 IST (students are free, and it creates a
  Sunday-evening spike).
- **Format:** 20 questions, 25 s each, no lifelines, one attempt.
- **Buckets:** per class (6, 7, 8, 9, 10) × per medium (Telugu / English) — so a Telugu-medium
  student is never competing against an English-medium student on language-heavy questions.
- **Rewards:** top 10 per bucket get a "Grand Race Finalist" badge (permanent, shown on
  profile) + 300 coins; top 100 get 100 coins; **everyone who enters** gets 20 coins and a
  participation badge. Premium gives **no advantage** — this is a brand promise.
- **Anti-cheat:** one attempt per child, server-issued session, timing anomalies flagged,
  score must correlate with per-question response times.
- **Failure mode to plan:** < 200 participants in a bucket → rank is meaningless. v1 shows
  percentile bands ("Top 15%") and hides exact rank until a bucket has ≥ 100 entrants.

---

## 9. Free vs Premium (parents)

| Capability | Free | Premium (₹79/mo · ₹649/yr) |
|---|---|---|
| Daily tasks | ✅ 3/day | ✅ 3/day |
| Quiz ladders | 1/day | Unlimited (extra = practice, no coin farming) |
| Games | 2 sessions/day | Unlimited |
| Flashcards | 5 cards/day | Unlimited + full decks |
| Learn techniques/tips | ✅ all | ✅ all |
| Streak + levels + badges | ✅ | ✅ |
| Leaderboard & Grand Race | ✅ (full, never gated) | ✅ |
| Parent weekly report | Basic (streak + laps) | Full (accuracy by subject, weak topics, time) |
| Ads | None at launch (see §12) | None |
| Data export / delete | ✅ | ✅ |

**Never pay-walled:** safety features, privacy controls, data deletion, leaderboard
visibility setting, Grand Race entry, and any *learning technique* content. A parent must
never feel we held their child's safety hostage.

**Trial:** 7 days free, one per account, card via Play. Cancel in ≤ 2 taps from Profile.

---

## 10. Levels, badges, identity

- **Level names:** Rookie → Driver → Racer → Champion → Legend. Each has an avatar frame
  colour and a mascot pose; level-up is a full-screen celebration with sound + haptics.
- **Badge families (24 at launch):** Streak (3/7/14/30/60/100), Accuracy (first 10/10,
  80% weekly), Subject (Science/Maths/Social/English mastery), Habit (10 walks, 5 saplings,
  kindness ×10), Race (Grand Race finalist, personal best ×5), Comeback (return after 7+ days).
- **Identity:** the child picks a **racer nickname** (e.g. `SpeedyPuli42`) + avatar. Real
  name is never shown on any leaderboard. Nickname filter = profanity + personal-info check.

---

## 11. Functional requirements (with acceptance criteria)

### F1 — Onboarding & parent consent (Phase 1)
- Parent signs up (email + password, or phone OTP), verifies age ≥ 18, reads a plain-language
  consent notice **in Telugu or English**, and consents before *any* child data is written.
- **AC:** after "I agree", exactly one `consents/*` doc is written with version, timestamp,
  language, method; no child doc, no FCM token, no analytics event exists before it.
- **AC:** consent is revocable; revoking disables the child session immediately (server-side flag).

### F2 — Track (Home) (Phase 2)
- Shows: streak flame, level ring, today's 3 tasks, quiz card, game card, lap progress ring,
  coach line ("You're 1 task away from a 12-day streak 🔥").
- **AC:** first frame renders in ≤ 1.5 s on a Redmi 9A from cached data; works offline
  (shows last known state, queues task ticks).
- **AC:** no more than 3 network reads to render (child doc + lap doc + config).

### F3 — Daily Tasks (Phase 2)
- Catalog of 30 tasks (health, kindness, environment, life skills), 3 selected per day by
  `classLevel` + weekday rotation, deterministic (same child, same day = same tasks).
- Self-report tick + optional parent confirmation (+5).
- **AC:** ticking offline and reconnecting never double-awards points (idempotency key).

### F4 — Quiz ladder (Phase 3)
- 15-question ladder as specified in §7.3; resumable if the app is killed mid-ladder
  (server session, ≤ 45 min).
- **AC:** killing the app and reopening restores the same question and the timer.
- **AC:** a modified client (HTTP tampering) cannot increase score.

### F5 — Games (Phase 4) — see §7.4
### F6 — Learn + flashcards (Phase 5)
- 20 techniques/tips, 5 subjects × class-wise tips, flashcard decks with SM-2-lite SRS
  (intervals 1, 3, 7, 16, 35 days), local notification at parent-approved time.
- **AC:** due-card count is correct across timezones and DST-free IST; no notification
  between 21:30 and 07:00.

### F7 — Profile / levels / badges / leaderboard (Phase 6)
- **AC:** leaderboard shows nickname only, never real name or photo; opt-out is one tap and
  takes effect within 60 s (server-side mirror removed).

### F8 — Weekly Grand Race (Phase 6) — see §8
### F9 — Parent zone (Phase 6/9)
- Weekly report card: laps, streak, minutes, accuracy by subject, 3 weak topics, 1 action tip.
  Read-only. **No** screen-time spy features, no message reading.

### F10 — Premium (Phase 11)
- Play Billing, parent-gated purchase (PIN), family sharing up to 3 children, honest
  cancel flow, no "are you sure you want to abandon your child's progress?" dark pattern.

---

## 12. Monetisation reality check (be honest with yourself)

- **₹79/month in tier-2/3 India for a 10-minute app is a hard sell.** Expect 2–4% conversion
  of registered parents, not 10%.
- **Ads are worse than they look.** Child-directed, non-personalised ads on a kids app
  fetch maybe ₹15–40 eCPM; with 2 impressions/DAU that's ₹5–12/user/month — *before* the
  compliance load (Families-certified SDK only, no AAID, no interstitials at launch, review
  risk) and the brand damage of showing ads to a 12-year-old. Also, DPDP bars tracking
  and behavioural targeting of children — the highest-paying ad inventory is exactly the
  inventory we can't use.
- **Recommendation: launch with NO ads.** Monetise premium + school licences. Keep the ad
  slot behind a Remote Config flag (default off) for Phase 11 after we see real ARPU.
  This is decision #8 in `07-open-decisions.md`.
- **Schools are the better business** (₹150–250/student/year, one signature = 300 users,
  and the teacher drives retention). But schools buy after proof; Phase 10.

---

## 13. Success metrics

**North Star Metric: Weekly Laps Completed per Weekly Active Student (WLAS).**
Target ≥ **3.5** by month 3. Everything else is a lever on this.

| Metric | Definition | Month-1 target | Month-6 target |
|---|---|---|---|
| D1 retention | opened on day+1 | 40% | 50% |
| D7 retention | opened day 7–9 | 18% | 28% |
| D30 retention | opened day 30–33 | 7% | 14% |
| Lap completion rate | laps complete / DAU | 30% | 45% |
| Median streak | current streak of DAU | 3 | 6 |
| Quiz completion | ladders finished / started | 60% | 75% |
| Free → premium | paying / registered parents | 1.5% | 4% |
| Parent weekly-report open rate | FCM open / sent | 25% | 40% |
| Crash-free sessions | Crashlytics | 99.0% | 99.5% |

Full instrumentation plan: `06-metrics-and-instrumentation.md`.

---

## 14. Risks (ranked, with mitigations)

| # | Risk | Severity | Mitigation |
|---|---|---|---|
| 1 | **Content quality/exam relevance.** Parents pay for marks; a fun app that doesn't help marks churns in 6 weeks. | 🔴 | Telugu subject-teacher reviewers from day 1; align with AP/TS SSC + CBSE common core; show "topics covered in your syllabus" in parent report |
| 2 | **Play Families review rejection / suspension** (ads SDK, data safety mismatch, IAP in child app). | 🔴 | No ads at launch, no Google Sign-In for child, consent-first flow, Data Safety form assembled from an SDK inventory, keep `03/05` docs current |
| 3 | **DPDP parental verification** is genuinely hard (DigiLocker token is the gold standard; self-declaration is weaker). | 🔴 | MVP: email/phone + age self-declaration + consent record; Phase 9 add DigiLocker; lawyer review before May 2027 |
| 4 | **Cold-start leaderboard** (empty class = no motivation). | 🟠 | Seed with bot-paced "pace setters" clearly labelled as **pace targets**, not fake humans (never fake users — trust + Play policy); show personal-best board first |
| 5 | **Trademark "MindRace"** may be taken in India/EdTech, and there's an existing psychology game named MindRace. | 🟠 | Run TM search (Class 9/41/42) before spending on brand; keep 2 backup names |
| 6 | **Telugu translation quality** across 5 subjects × 5 classes explodes content cost. | 🟠 | Start with 2 subjects deep (Maths + Science) rather than 5 shallow; English+Telugu authored, not MT |
| 7 | **Low-end device performance** (₹7k phones, 2 GB RAM). | 🟠 | 60 fps budget, `cached_network_image`, no heavy Lottie above 100 KB, measure on a real Redmi 9A in Phase 1 |
| 8 | **Coin economy inflation / cheating** (kids love exploits; they *will* find them). | 🟠 | Server-authoritative ledger, daily caps, App Check, weekly audit query for outliers |
| 9 | **Scope creep** (AI tutor, chat, school dashboard, iOS). | 🟠 | The Non-goals list in §2 is contractual for v1 |
| 10 | **Founder bandwidth** — you are building alone with AI tools. | 🔴 | Phases are sized to be shippable; Phase 1–3 must not exceed 6 weeks total or we cut scope, not quality |

---

## 15. Roadmap (realistic, solo + AI tools)

| Phase | Scope | Est. effort | Exit criteria |
|---|---|---|---|
| 0 | Spec (this doc set) | 1 wk | Decisions closed |
| 1 | Shell + theme + auth + consent | 1.5 wk | Parent can onboard a child end-to-end on a real device |
| 2 | Track + tasks + streak + points | 2 wk | A lap can be completed; points server-authoritative |
| 3 | Quiz ladder | 2 wk | 15Q ladder with lifelines, resumable, cheat-proof |
| 4 | 3 games | 1.5 wk | 60 fps on Redmi 9A |
| 5 | Learn + flashcards + SRS | 1.5 wk | Day 1/3/7 revision fires correctly |
| 6 | Levels, badges, leaderboard, Grand Race | 2 wk | Weekend race runs unattended |
| 7 | Analytics, Crashlytics, rules, perf | 1 wk | Pen-test checklist passes |
| 8 | Content pipeline (100 Qs, 30 tasks, 20 tips) | 2 wk (parallel) | 2 reviewers sign off each question |
| 9 | Beta + Play listing + privacy/Data Safety | 2 wk | 20 students, 10 parents, crash-free 99% |
| 10 | Launch + growth | ongoing | First 1,000 users, D7 ≥ 20% |
| 11 | Premium, ads (maybe), teacher dashboard | 3–4 wk | First 50 paying parents |

**Go/no-go gate after Phase 9:** D7 ≥ 20% and lap completion ≥ 35% with 20 beta students.
If not, we fix the loop before we add a single new feature. Write that down now so future-you
can't negotiate with it.

---

## 16. Glossary (for the non-engineer reader)

- **Lap** — one day's complete activity set (tasks + quiz + game).
- **Streak** — consecutive completed laps.
- **Pit Stop Pass** — a "freeze" that protects the streak for one missed day.
- **XP / Points** — lifetime progress score, drives level. Never spent.
- **Coins** — spendable currency for cosmetics (no real-money value, ever).
- **Ladder** — the 15-question quiz with increasing difficulty and pit stops.
- **Grand Race** — the Saturday–Sunday class-wise tournament.
- **Cohort / bucket** — the group a child competes against (class + medium).
- **SRS** — spaced repetition system; revision at 1, 3, 7, 16, 35 days.
- **RLS / rule** — Firestore security rule; decides who can read/write a document.
- **Callable function** — a Cloud Function the app invokes like an API (with the user's auth).
