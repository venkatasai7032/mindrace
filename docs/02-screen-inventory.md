# 02 — Screen Inventory

**43 screens** (6 onboarding + 5 tabs + 32 task flows/overlays).
Priority: **P0** = must exist for beta · **P1** = launch · **P2** = post-launch.
Every screen lists its **states** because empty/loading/error states are where hobby apps
die and production apps ship.

## Navigation model

```
Bottom nav (5 tabs, always visible except during quiz/race/games):
  [Track]  [Learn]  [Race]  [Play]  [Me]

Track  → lap, tasks, streak, coach line
Learn  → techniques, subject tips, flashcards, revision
Race   → quiz ladder today + Grand Race banner   (the "play" moment lives here)
Play   → games hub
Me     → profile, badges, leaderboard, parent zone, settings
```

Why Race is a tab and not a floating button: a floating action button would get tapped
accidentally by 12-year-olds and it hides the single most important action of the app.
A tab with a live badge ("2 lifelines left") is clearer and more accessible.

Full-screen routes (no bottom nav): quiz ladder, games, Grand Race, onboarding, paywall.

---

## A. Onboarding (parent-led)

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S01 | Welcome | First impression + language choice | Logo/mascot, tagline EN+TE, language switch (తెలుగు / English) *before* any copy, "Get started" | default, returning-user skip | P0 | 1 |
| S02 | Who is using this phone? | Neutral audience gate (Play Families) | Two large options: "I'm a parent/guardian (18+)" / "I'm a student". Child path → "ask your parent" + WhatsApp share link | default | P0 | 1 |
| S03 | Parent sign up / sign in | Create adult account | Email + password (min 8, strength meter), or "Use phone number" (Phase 9), Terms + Privacy links (open in-app browser), "Already have an account?" | default, loading, field errors, rate-limited, network error | P0 | 1 |
| S03b | Verify OTP | Prove email/phone ownership | 6 boxes, auto-advance, resend timer 60 s, change email | sending, wrong code, expired, too many attempts, success | P0 | 1 |
| S04 | **Consent notice** | DPDP notice + granular consent | Scrollable plain-language notice (see `01-user-flows.md` §1.1), 1 required + 3 optional checkboxes (never pre-ticked), "Read in English/తెలుగు", grievance officer email, "I agree & continue" | default, scrolled-to-end gate, submitting, error | P0 | 1 |
| S05 | Parent verification | 18+ check (Rule 10 pathway b) | Full name, DOB (date picker, must be 18+), optional DigiLocker button (Phase 9, disabled with "coming soon" tooltip) | default, under-18 block, error | P0 | 1 |
| S06 | Add child | Minimal child profile | Nickname (2–16 chars, live filter), class chips 6–10, medium (Telugu/English/Bilingual), 8 avatar choices, "Add another child" (premium: up to 3) | default, nickname taken/inappropriate, offline | P0 | 1 |
| S07 | How MindRace works | Teach the loop in 3 cards | 1) Lap = tasks+quiz+game 2) Streak & levels 3) Race yourself first. Skip allowed | default | P0 | 1 |
| S08 | Child mode intro | Hand over to the child | "Hi {nickname}, your first lap is ready" → big CTA to Track | default | P0 | 1 |
| S41 | Notification rationale | Pre-permission explainer | Why we notify, examples of 2 messages, "Allow reminders" → OS prompt, "Not now" | default, denied-after | P0 | 1 |
| S09 | Parent gate | Protect adult areas | 4-digit PIN (set at S05), fallback maths challenge, 3 attempts → 60 s lock | default, wrong, locked | P0 | 1 |

## B. Track (Home) — the most important screen

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S10 | **Track** | Answer "what do I do now?" in 2 s | Greeting + avatar; streak flame; level ring + XP bar; **lap ring 0–3**; 3 task chips; quiz card (15 Q, lifelines left); game card; coach line; child switcher (if 2+) | loading skeleton, fresh user (no data), partial lap, lap complete, streak broken, offline (cached + sync icon), error | P0 | 2 |
| S11 | Task list | Complete the 3 daily tasks | Task cards (icon, title, 1-line why, points), tap to tick, parent-confirm badge, "why this task?" expander | loading, done, already-completed-today, offline-queued | P0 | 2 |
| S12 | Task complete sheet | Instant reward | Mascot cheer, +10 XP / +5 coins, streak-safe note, "Next task →" | success, sync-pending | P0 | 2 |
| S42 | Streak / pit-stop sheet | Explain a lost or saved streak | "Pit Stop Pass used" or "Streak reset — your engine's still warm", comeback bonus, 1 CTA | pass-used, reset, no-pass | P0 | 2 |

## C. Quiz ladder (`Race` tab)

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S13 | Quiz intro | Set expectations, reduce fear | 15 Q ladder graphic, pit stops, 3 lifelines, timer, "Start race" / "Resume Q7", today's status, practice-mode card | daily-done, resumable, premium-locked? (never), loading questions, no-questions (content error) | P0 | 3 |
| S14 | Question | The core interaction | Progress ladder (Q4/15), segment colour, timer ring, question (TE/EN), 4 options (A–D), lifeline row, "Pit stop at Q5" marker, quit → confirm sheet | answering, locking, feedback-correct, feedback-wrong, timeout, network error, session expired | P0 | 3 |
| S15 | Quiz result | Reward + learning | Score, XP, coins, accuracy, banked amount, "what you got wrong", [Review answers], [Practise topic], tomorrow CTA | won, banked, champion-exit, perfect, practice-only (no coins) | P0 | 3 |
| S16 | Answer review | Turn failure into learning | Per question: your answer, correct answer, 2-line explanation, topic tag, [Practise similar] | list, empty (all correct) | P0 | 3 |

## D. Games (`Play` tab)

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S17 | Games hub | Pick today's brain game | 3 game cards with personal best, "rewarded today 1/2", difficulty selector | default, daily cap reached, locked(?) none | P0 | 4 |
| S18 | Memory Match | Working memory | 4×4 grid (6 pairs), flip animation, moves/time, pause | playing, paused, won, lost, loading | P0 | 4 |
| S19 | Sequence Memory | Attention/span | 3×3 pads flashing, tap-back, level counter, mistake → gentle retry | watching, input, correct, wrong, round-complete | P0 | 4 |
| S20 | Quick Maths | Processing speed | 60 s sprint, big keypad, + − × ÷, streak multiplier, skip | playing, last-10s, finished | P0 | 4 |
| S21 | Game result | Reward without pressure | Score vs personal best, brain-score delta, +15 XP/+10 coins, [Play again] | new-best, normal, cap-reached | P0 | 4 |

## E. Learn

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S22 | Learn hub | Teach *how* to study | Techniques carousel (6), "today's 1 tip", subject grid, flashcards CTA with due count | loading, due=0, offline (cached) | P1 | 5 |
| S23 | Technique detail | One technique, one action | 2-min read, illustrated steps, "Try it today" checklist, related subject tips | default | P1 | 5 |
| S24 | Flashcard decks | Choose a deck | Decks by subject × class, card count, due count, progress ring | loading, empty, locked (premium daily cap) | P1 | 5 |
| S25 | Flashcard review | Active recall | Card front → flip → Again/Hard/Good/Easy, progress, session summary | front, back, session-done, offline-unsynced | P1 | 5 |
| S26 | Revision schedule | Show the SRS plan | Week calendar with due counts, next revision date per deck, reminder time (read-only link to Settings) | default, nothing due | P1 | 5 |

## F. Me / profile / leaderboard

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S27 | Profile | Identity + progress | Avatar + frame, nickname, level + XP bar to next, coins, streak, rank preview, badges strip, links (badges, leaderboard, parent zone, settings) | loading, new user, premium badge | P0 | 6 |
| S28 | Badges | Collection & motivation | Grid of 24 badges: earned (colour + date) / locked (silhouette + hint), filter by family, tap → detail sheet | default, 0 earned, all earned | P1 | 6 |
| S29 | Leaderboard | Belonging + competition | Tabs [My best] [My class] [All India]; top-100 rows (rank, avatar, nickname, XP); sticky "you" row; countdown to reset; privacy note | loading, empty (< 10 entries → "be a founding racer"), offline snapshot, private-mode note | P1 | 6 |
| S30 | Grand Race lobby | Build anticipation | Countdown, rules, prize tiers, reminder toggle, "one attempt" notice, past results link | before, live, live-but-entered, ended, < 100 entrants (percentile mode) | P1 | 6 |
| S31 | Grand Race play | The event itself | 20 Qs, no lifelines, 25 s, live progress, no mid-race quit without warning | playing, network drop, submitted, disqualified (timing anomaly) | P1 | 6 |

## G. Parent & money

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S32 | Parent zone (behind S09) | Prove the app works | Weekly summary (laps, streak, minutes), accuracy by subject bars, 3 weak topics, 1 action tip, reminder time, subscription status, privacy/help links, child switcher | loading, no activity yet, free vs premium view, multiple children | P1 | 6 |
| S33 | Paywall | Convert honestly | What's included vs free (table), ₹79/mo & ₹649/yr, 7-day trial, "billed by Google Play", restore purchase, terms | default, purchasing, success, failed, already-subscribed, trial-used | P1 | 11 |
| S34 | Manage subscription | Control & trust | Current plan, renewal date, [Manage in Play], [Cancel] (deep link), refund help | active, expiring, cancelled, expired, grace period | P1 | 11 |
| S35 | Settings | User control | Language, reminders + time, sound, haptics, reduce motion, text size, theme, leaderboard visibility, parent gate, sign out | default, saving, save-failed | P0 | 6 |
| S36 | Privacy center (gate) | DPDP rights in one place | Plain list of data held, consent history + withdraw, download my data, delete account, grievance officer contact, policy version | default, export-requested, consent-withdrawn | P0 | 9 |
| S37 | Delete account (gate) | Frictionless erasure | Exactly what is deleted/kept, type "DELETE", confirm, reference ID + SLA | confirm, processing, done, error | P0 | 9 |
| S38 | Help / contact | Support without a chat | FAQ accordion (12 entries), "email us" mailto, WhatsApp support (parent-only), app version + build number | default | P1 | 9 |

## H. System states

| ID | Screen | Purpose | Key elements | States | P | Phase |
|---|---|---|---|---|---|---|
| S39 | Offline banner/overlay | Set expectations | Slim top banner "Offline — your progress will sync", retry, cached-data timestamp | banner, blocking overlay (quiz) | P0 | 1 |
| S40 | Force update | Protect against broken APIs | "Update MindRace to continue", Play Store button, current vs required version | required, optional | P0 | 1 |
| S43 | Celebration overlay | Dopamine, done right | Level-up / badge unlock / perfect score: mascot animation, sound, haptic, share card (image), dismiss | level-up, badge, perfect, streak milestone | P0 | 6 |

---

## Screen-level standards (apply to all 43)

| Standard | Rule |
|---|---|
| **Loading** | Skeleton screens for lists; never a bare spinner on Track |
| **Empty** | Every list has a designed empty state with one CTA and mascot line |
| **Error** | Human sentence + retry button + support code (e.g. `MR-1042`), never a raw exception |
| **Tap targets** | ≥ 48×48 dp, ≥ 8 dp spacing |
| **Text** | Body ≥ 14 sp, scales to 200% without clipping; Telugu line-height +15% vs Latin |
| **Contrast** | ≥ 4.5:1 for body, ≥ 3:1 for large text (WCAG AA) |
| **Motion** | ≤ 300 ms, respects "reduce motion" (disables confetti + mascot loops) |
| **Back** | Android back never exits mid-ladder without a confirm sheet |
| **Screen time** | Track shows total time today (soft nudge after 45 min: "Eyes break, racer 👀") |
| **Deep link** | Every notification lands on the exact screen (e.g. `/quiz/intro`, `/track`) |
| **Localisation** | 100% of strings in ARB files from Phase 1 (no hardcoded text), TE + EN |
| **Analytics** | Every P0 screen fires one `screen_view` with `child_id_hash`, no PII |

## Where the 5 tabs will get crowded (watch this)

The `Me` tab holds Profile + Badges + Leaderboard + Parent zone + Settings + Privacy, which
is 6 destinations. Solution for Phase 6: Profile screen with a settings icon (top-right) and
3 grouped sections (Progress / Race / Family). Do **not** add a 6th tab — 5 is the maximum
for thumb reach and for a 12-year-old's mental model.
