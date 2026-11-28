# 01 — User Flows

All flows below are **build-ready**: each decision (screen, write, failure state) maps to
a screen ID in `02-screen-inventory.md` and a collection in `03-data-model.md`.

Rule that overrides everything else: **no child data is written before consent.**
That is why onboarding is the most detailed flow here.

---

## 1. First-run onboarding (parent creates the account)

```
App launch
   │
   ├─ no session ─► S01 Welcome (3 value slides, language picker first)
   │                     │
   │                     ▼
   │              S02 "Who is using this phone?"  ← neutral gate, NOT an age hint
   │                 ├─ "I'm a student" ──► "Ask your parent to set it up" +
   │                 │                        "Send link to parent on WhatsApp"  [end]
   │                 └─ "I'm a parent/guardian (18+)" ──► S03
   │
   ├─ session exists, consent valid ─► S10 Track
   ├─ session exists, consent revoked ─► S04 (re-consent) — child session locked
   └─ app version < minimum ─► S40 Force update
```

**Design note (Play + DPDP):** S02 is a *neutral* gate. It must not hint at which answer
unlocks the product, and the child path must not be a dead end that shames the child —
it offers "ask your parent" and a WhatsApp hand-off (parent gets a link to install).

### 1.1 Parent sign-up + consent (the legal spine)

```
S03 Sign up  [email + password]  ── or ──  [phone OTP]
        │
        ▼
S03b Verify email/phone (OTP, 6 digits, 60 s resend)
        │
        ▼
S04 CONSENT NOTICE  (Telugu default, English toggle; plain language, ~1 screen)
        │  shows ALL of this before any checkbox:
        │   • who we are: MindRace, <registered entity>, grievance officer email
        │   • what we collect from your child: nickname, class, medium, answers,
        │     streak/lap activity, device model, crash logs, FCM token
        │   • what we DO NOT collect: contacts, photos, location, mic, camera, ads ID
        │   • why: to run the daily lap, show progress, improve questions
        │   • who sees it: only you + aggregated leaderboard nickname
        │   • retention: while account is active; deleted within 30 days of request
        │   • rights: access, correct, withdraw consent, delete — all in-app
        │   • no targeted ads, no behavioural tracking, no sale of data
        │
        ├─ (required) "I am the parent/guardian, 18+, and I agree"  ☐
        ├─ (optional) "Show my child's racer nickname on leaderboards"  ☐   ← separate
        ├─ (optional) "Send daily reminders + weekly report"  ☐              ← separate
        └─ (optional) "Allow anonymous crash reports to fix bugs"  ☐        ← separate
        │
        ▼
S05 Parent verification: date of birth (must be 18+) + name
        │   MVP = self-declaration + OTP-verified email/phone
        │   Phase 9 = DigiLocker token option (Rule 10 pathway (c))
        ▼
   WRITE consents/{consentId}   ← append-only audit record (see data model §8)
   WRITE parents/{uid}
        │
        ▼
S06 Add child: nickname (2–16 chars, profanity/PII filtered), class (6–10),
     medium (Telugu / English / Bilingual), avatar (8 mascot avatars)
        │
        ▼
S07 "How MindRace works" (3 cards: lap, streak, race-with-yourself) + notification
     permission rationale (S41) → OS permission only AFTER this explainer
        │
        ▼
S08 Child mode intro → S10 Track
```

**Edge cases that must be handled (not optional):**

| Case | Behaviour |
|---|---|
| Parent abandons at S04 | Nothing written. On return, flow restarts at S03 (we keep only the auth user). |
| Parent taps "not 18" | Account is not created; show "MindRace is for students; a parent must set it up." |
| Email already registered | Show "This email already has an account — sign in?" (never reveal child data) |
| OTP fails 5× | 15-minute cool-down, then resend allowed. No account created. |
| Notification permission denied | App works fully; reminders are silently disabled; parent zone shows "reminders off — tap to enable". |
| Two children | S06 repeats from parent zone; child switcher in S10 app bar (max 3, premium) |
| Reinstall | Sign in as parent → profiles, streaks, coins restored from server |
| Consent withdrawn | Child session ends instantly; child doc + subcollections queued for deletion (30-day SLA); parent sees a confirmation screen with a reference ID |

### 1.2 Verification choice (why MVP is self-declaration)

Rule 10 of the DPDP Rules 2025 allows three pathways: (a) details already reliably held,
(b) identity/age details voluntarily provided, (c) a government-authorised token
(e.g. DigiLocker). Option (b) + OTP-verified email/phone is the pragmatic MVP; (c) is the
strongest and should be added for the school plan where the stakes (and the audit) are higher.
This is decision #3 — get a lawyer's written view before May 2027.

---

## 2. The daily loop (the flow that decides whether we have a business)

```
07:30 local push  ──► tap ──► S10 Track
                                 │
        ┌────────────────────────┼─────────────────────────┐
        │                        │                         │
        ▼                        ▼                         ▼
  S11 Task list            S13 Quiz intro            S17 Games hub
  3 tasks, tap to tick      rules + lifelines         pick a game
        │                        │                         │
        ▼                        ▼                         ▼
  S12 Task done sheet      S14 Question 1            S18–20 Play
  +10 XP, +5 coins          (45s timer)                    │
  optimistic UI                  │                         ▼
        │                   correct? ──yes──► next Q    S21 Result
        │                        │  no                    +15 XP +10 coins
        │                        ▼                         │
        │                   pit-stop/exit screen           │
        │                        │                         │
        └───────────► lap ring 1/3 → 2/3 → 3/3 ◄───────────┘
                                 │
                                 ▼
                        LAP COMPLETE (server event)
                        • +25 XP, +25 coins
                        • streak +1 (or pit-stop pass applied)
                        • confetti + mascot + sound + haptic
                        • if streak is 7/14/30 → badge unlock overlay
                        • if level crossed → level-up overlay
                                 │
                                 ▼
                        S10 Track (streak flame updated)
                        "Come back tomorrow to keep it alive"
```

**Key UX rules**
1. Reward is shown **optimistically in < 150 ms**, then reconciled with the server value.
   If the server disagrees (rare), we animate to the truth — never silently jump.
2. The lap ring is the single progress indicator. Not four different progress bars.
3. Offline: taps queue locally; the ring fills; a small "will sync" cloud icon appears.
4. If the child completes the lap at 23:58 and syncs at 00:02, the **server** assigns the
   lap to the correct `dateKey` using the event's client timestamp ± server check (grace 5 min).

---

## 3. Quiz ladder (detailed)

```
S13 Quiz intro
  │  "15 questions. 2 pit stops. 3 lifelines. 45s each."
  │  [Start]  (parent gate NOT required — this is the product)
  ▼
callable startQuiz({mode:"daily"})  ──► server picks 15 questions
  │                                     (60/20/20 mix, avoids last 30 seen)
  │                                     returns questions WITHOUT correctIndex
  ▼
S14 Question screen
  ├─ 4 options, tap one → 400 ms lock animation → callable submitAnswer
  │     server: correct? points, coins, next question, explanation (only if wrong/after)
  ├─ [50-50] → server removes 2 wrong options (client re-renders)
  ├─ [Skip]  → next question, 0 points, not counted wrong, 1 per ladder
  ├─ [Hint]  → server returns a hint string (never the answer)
  ├─ timer hits 0 → treated as wrong (no shame copy)
  └─ app killed → reopen S13 "Resume your ladder (Q7)" — session valid 45 min
  ▼
Q5 / Q10 pit stop
  ├─ correct → "Pit stop! 50 pts banked. [Bank & exit] [Race on]"
  └─ wrong   → "Dropped to 0. [Bank nothing & exit] [Try a practice quiz]"
  ▼
S15 Result
  • score, XP, coins, accuracy, time
  • "What you got wrong" → S16 review with explanation + 1 similar question
  • "Challenge tomorrow's lap" CTA
  • free tier: "That's today's ladder. Practice more (no coins) or go Premium"
  ▼
S16 Review (each wrong Q: your answer, right answer, why, topic tag, [Practise this topic])
```

**Anti-cheat (client-side tampering is expected, plan for it):**
- `correctIndex` never sent to the client before answering.
- Every answer is a function call; the function recomputes the score from the ledger,
  never trusts a client-sent score.
- One daily rewarded ladder per child per `dateKey`, enforced server-side.
- App Check (Play Integrity) required on all callables; failures → 403 + telemetry.

---

## 4. Games

```
S17 Games hub ─► S18 Memory match ─┐
             ├─► S19 Sequence      ├─► S21 Result (score, brain-score delta, best)
             └─► S20 Quick maths   ┘        │
                                            └─► "Play again" (cap 2 rewarded/day)
```
- No timer anxiety on Memory Match beyond the round timer; no life system; no "you lost".
- Result screen always shows **personal best** first, rank never.

---

## 5. Learn → flashcards → spaced revision (Phase 5)

```
S22 Learn hub
  ├─ Techniques (Pomodoro, active recall, spaced repetition, mind maps, Feynman,
  │              interleaving) → S23 detail (2-min read + 1 action to try today)
  ├─ Subject tips (class-wise) → list of 6 tips per subject
  └─ Flashcards → S24 decks (by subject × class)
                     ▼
                 S25 Review session (cards due today)
                     • flip → "Again / Hard / Good / Easy"  (SM-2 lite)
                     • writes srs state per card, schedules next due
                     ▼
                 S26 Revision schedule (calendar: "Day 1, 3, 7, 16, 35")
                     • local notification at parent-approved time (default 19:00)
```

Rule: **never notify past 21:30 or before 07:00**, even if the parent sets a weird time.

---

## 6. Leaderboard & Weekly Grand Race (Phase 6)

```
S29 Leaderboard
  Tabs: [My best] [My class] [All India]
   • My best      : personal records (best ladder, best week, longest streak) — default tab
   • My class     : weekly XP within the child's class bucket (class + medium)
   • All India    : opt-in only; shows top 100 + "you are in the top 22%" band
   • pull-to-refresh, cached 5 min, offline shows last snapshot with timestamp

S30 Grand Race lobby (Sat 18:00 → Sun 21:00)
   • countdown, rules, "one attempt", prize summary
   • outside window → "Next race starts Saturday 6 PM" + reminder toggle
S31 Race play (20 Qs, 25 s, no lifelines)
   • result: percentile band, badge if top 10, coins
```

**Privacy in leaderboards:** nickname + avatar only. If the parent turned the nickname
toggle off, the child still sees the board but appears as "Private Racer" and is not ranked
publicly — and the app says so kindly, never as a penalty.

---

## 7. Parent zone & premium

```
S32 Parent zone   (entry: Profile → "Parent zone" → PARENT GATE)
   ├─ This week: laps, streak, minutes, accuracy by subject
   ├─ Weak topics + 1 action tip ("Revise Mensuration: 3 wrong answers this week")
   ├─ Reminder time setting
   ├─ Subscription status → S33 paywall / S34 manage
   ├─ Privacy center → S36 (what we hold, consent history, export, delete) → S37
   └─ Help / contact → S38

S33 Paywall (reached from a premium-gated tap, never at app open)
   • what's included, ₹79/mo or ₹649/yr (save 31%), 7-day trial
   • "Billing is handled by Google Play. Cancel anytime."
   • purchase → Play Billing → server verifies receipt → entitlement written
   • NEVER show a paywall during a lap, a quiz, or a streak celebration
```

**Parent gate** = 4-digit PIN set at onboarding (fallback: 2-digit × 2-digit maths challenge).
It guards: parent zone, subscription, privacy/delete, external links, leaderboard visibility,
and any "buy coins" surface (if we ever add one). Play will *also* re-authenticate IAP for
child-targeted apps — our gate is a UX layer, not a security boundary.

---

## 8. Data deletion (must be a first-class flow, not a support email)

```
S36 Privacy center → "Delete account and all data"
   ▼
S37 Delete
   • explain exactly what is deleted (child profiles, laps, answers, badges, leaderboard entry)
   • explain what is kept and why (billing tax records for 8 years, anonymised aggregates)
   • require parent gate + typing "DELETE"
   ▼
WRITE deletionRequests/{id}  { status:"queued", requestedAt, scope:"account" }
   ▼
Cloud Function (nightly): delete child docs, subcollections, leaderboard mirrors,
consent docs (keep a minimal deletion receipt), revoke sessions, send confirmation email
   ▼
SLA: completed within 30 days; confirmation with reference ID shown immediately
```
Also: **in-app "Download my data"** → JSON export emailed as a signed link (valid 24 h).

---

## 9. Notifications

| Notification | Type | Trigger | Copy style |
|---|---|---|---|
| Morning nudge | local | 07:30 (parent-enabled) | "Good morning, racer ☀️ Today's lap is ready." |
| Lap reminder | FCM | 17:30 if lap incomplete | "2 tasks left. 10 minutes." |
| Last call | local | 20:30 if 1 component left | "One task away from a 12-day streak 🔥" |
| Streak at risk | local | 19:00 if nothing done and streak ≥ 3 | "Your 12-day streak needs one lap." (never threatening) |
| Revision due | local | parent-set, 07:00–21:30 only | "5 flashcards are due — 3 minutes." |
| Grand Race | FCM | Sat 18:00 | "The Grand Race is live. One attempt." |
| Parent report | FCM → parent | Sun 18:00 | "Sruthi's week: 6 laps, 82% in Science." |

Hard rules: max 2 child pushes/day, quiet hours enforced **client and server**, every
notification deep-links to the exact screen, and one tap in Settings turns all of it off.
Permission is requested only after the rationale screen (S41) — never on first frame.

---

## 10. Offline, resume and error states

| Situation | Behaviour |
|---|---|
| No internet at launch | Cached Track from Firestore persistence; quiz/games need network → friendly banner "You're offline. Practice mode available." |
| Internet dies mid-quiz | Answers queue; timer continues locally; on reconnect the session syncs (server validates the elapsed time; if > 2 min gap, question is re-served) |
| App killed mid-ladder | Resume card on Track, valid 45 min, then ladder is voided with no penalty |
| Firestore write fails | Retry ×3 exponential (0.5/1/2 s), then toast + local queue + Crashlytics non-fatal |
| Function timeout | Idempotency key prevents double award; UI shows "saving…" then retries |
| Server says lap already complete | UI reconciles to server, shows "Already counted today ✅" (no double XP) |
| Child switches device mid-ladder | Session is per child, so it resumes — but a second concurrent session is rejected |
| Clock tampering (device date changed) | All day/streak/leaderboard logic uses server time; client display may look odd, awards don't |
