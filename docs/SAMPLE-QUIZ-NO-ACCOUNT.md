# Design: try 3 questions before signing up — collecting nothing

**Status:** design only, no code. **Owner:** product. **Risk level:** medium — the
feature is easy; the *claim* on the button is what carries legal weight.

The idea: a visitor opens MindRace, taps **"Try 3 questions"**, answers three real
questions from the class-6–10 bank, sees a result, and is invited to create a parent
account. No email, no child profile, no analytics, no writes.

---

## 1. Why bother

| Reason | Detail |
|---|---|
| The install-to-signup drop | today the first thing a visitor sees is an adult check and an email form; a curious parent has nothing to judge the app by |
| It answers the real question | "are the questions good, and is the Telugu natural?" — three questions answer it better than any screenshot |
| Store listing | a Play "try before you install" story needs something to point at |
| Honesty dividend | "we ask for nothing until you decide" is a differentiator in this category, and it matches the privacy policy we already publish |

**Non-goals:** no progress saved, no XP/coins, no streak, no leaderboard, no share
card, no "unlock the rest by signing up" paywall theatre.

---

## 2. What "collecting nothing" has to mean, concretely

A promise like this fails on details, so the checklist is literal:

| Requirement | Why |
|---|---|
| **No network call of any kind** while the sample is open | any request carries an IP to a server log, which is personal data |
| **No Firebase initialisation** before the visitor chooses to sign up | `Firebase.initializeApp()` + App Check mint an installation ID — a device identifier, before any consent |
| **No writes** (Firestore, Remote Config, remote content fetch) | nothing to store, nothing to leak |
| **No analytics event** | an event needs a sink and an identifier; there is no anonymous-identifier-free sink in our stack today |
| **No crash upload** during the sample | our error funnel is a no-op in debug and would be a sink in release |
| **Answers live in RAM only** | closing the app forgets them; that is the feature |
| Local `SharedPreferences` flag ("sample already taken") **is** allowed | it never leaves the device; it exists only to stop an infinite trial loop |

That last row is the one deliberate exception, and the copy says so: *"we don't save
anything you type here; we only remember on this phone that you tried it."*

---

## 3. Flow

```
Welcome ("Try 3 questions" / "I'm a parent — continue")
        │
        ▼
 Sample quiz  ── 3 questions, mixed difficulty, one per subject
        │        • bundled content only, offline
        │        • hint available, one use, like the real quiz
        │        • no timer (a timer is a paid-feature promise)
        ▼
 Result card ── "2 of 3 · here is what each answer teaches"
        │        • explanation shown for every question, right or wrong
        │        • no XP, no badges, no share button
        ▼
 CTA: "Create the parent account"  |  "Not now" (back to welcome)
```

Reuse: `Question`/`QuizBank` (existing), `AppCard`, `AppButton`, the answer-tile
widgets from `quiz_screen.dart` (extract the tile into `core/widgets/` so both
screens share it — that is the only refactor).

Entry points: welcome screen button, and a `?sample=1` deep link for the store
listing. Exit: whatever the child/parent chose before — the sample must not move the
router's onboarding state machine (it stays a modal route over `/welcome`).

---

## 4. Technical sketch (no code yet)

```
features/sample/
  domain/sample_quiz.dart     # picks 3 questions deterministically per install salt
  presentation/sample_screen.dart
  presentation/sample_result_screen.dart
```

* Questions come from `ContentLoader(fileName: 'questions.json').loadValidated(...)`
  **with `remote: null`** — bundled asset only, no `AppConfig.contentBaseUrl`.
* Selection: 1 easy (difficulty 1), 1 medium, 1 hard, different subjects; seeded by
  a random value generated at first open, **not persisted** (a new pick each time is
  honest: "3 questions from the bank").
* `bootstrap()` gains one branch: if the visitor has not signed in **and** the route
  is sample/welcome, start with `Firebase.initializeApp()` deferred until the first
  sign-in intent. `installErrorHandlers` still runs (it is local in release only via
  the debug sink today) — see the risk in §6.1.
* Drafts stay hidden: the sample bank uses the same `includeDrafts: false` path.

**Guardrail (make the promise structural, not a habit):**

1. `tool/check_project.py` gains a check: nothing under `lib/features/sample/` may
   import `cloud_firestore`, `firebase_auth`, `firebase_analytics` or any repository
   outside `core/content`. A sample screen that cannot reach the network cannot
   collect anything.
2. A widget test that boots the sample screen with a fake bundle and asserts zero
   calls on a spy `ContentSource` and a spy repository provider.

---

## 5. Measurement without identifiers

Tempting: "add one analytics event to measure sample→signup". That event is data
collection, and it happens before consent. So:

| Question | How we answer it without collecting |
|---|---|
| Does the sample help conversion? | Play Console **store listing experiments** (two listing variants), plus a build with / without the button in closed testing, compared on install→first-lap |
| Do people finish the 3 questions? | nothing to measure per user; we watch the aggregate crash-free and support messages, and we ask 5 parents directly |
| Is the content good? | in-person: watch 5 parents do the sample |

If the team later decides the funnel number is worth the privacy cost, the honest
form is a **deliberately disclosed, non-identifying** counter (count only, no device
ID, aggregated server-side) — and it needs a policy line and a Data Safety change
before it ships. Not in this design.

---

## 6. Legal and policy risk note

### 6.1 The sharpest risk: something initialises before consent

Today `bootstrap()` calls `Firebase.initializeApp()` and then
`FirebaseAppCheck.instance.activate(...)` **before** any consent screen. App Check
mints an installation ID. Under DPDP that is arguably a device identifier processed
before consent; under Play Families it is a "device identifier" question on the Data
Safety form.

Two honest options:

| Option | What it costs | When to choose |
|---|---|---|
| **A. Defer Firebase until sign-in intent** (recommended) | one `bootstrap()` branch + a test; the sample path never touches Firebase | with this feature — it is what makes the "collecting nothing" claim true |
| B. Keep App Check at startup, and document it as a **security** legitimate use | a policy paragraph + a Data Safety line ("device or other IDs: collected for fraud prevention") | if deferring breaks offline onboarding more than expected |

Do **not** ship the button while Option B is in force *and* the copy says "we collect
nothing". One of the two has to move.

### 6.2 Children using the sample

The sample is reachable without the adult check. So it must be safe for a child:

* no ads (already true), no external links except the parent-signup path,
* no text input at all, no name, no photo, no voice,
* no timer and no score pressure — the result screen congratulates the *effort*,
  not the ranking (docs/05 §6 anti-dark-pattern rules),
* a visible "For parents" label on the CTA; a child is never asked to buy anything.

Under Play Families' "mixed audience" rules, if the sample is genuinely
child-directed, the app's target-audience declaration must say so, and the neutral
age screen must still come before any collection — which it does, because the sample
collects nothing.

### 6.3 Data Protection Board exposure

DPDP fines attach to processing without consent or without a lawful basis. A feature
that processes **nothing** has no exposure — *provided* the checklist in §2 holds.
The exposure comes entirely from drift: someone adds a "share your score" button, a
crash SDK, or a remote content fetch into the sample path. That is why §4 makes the
guardrail a static check, not a code review promise.

### 6.4 What would make this feature a bad idea

| Condition | Consequence |
|---|---|
| The sample is served from the CDN instead of the bundle | hosting logs IPs → we are collecting → the claim is false |
| Marketing treats the score as a personal result ("your child scored 2/3") | it becomes a child's data, with retention duties |
| We later add "sign in to see your sample result" | the sample becomes a collection funnel; the copy must change first |

### 6.5 Store-listing claims

Only write "no data collected to try it" if Option A in §6.1 is implemented **and**
the content is bundled. Otherwise write "no account needed" — which is true and
survives review.

---

## 7. Effort and sequencing

| Step | Estimate |
|---|---|
| Extract the answer tile into `core/widgets/` | 1 h |
| Sample domain picker + 3 tests | 2 h |
| Sample screens (2) + result card | 4 h |
| `bootstrap()` deferral + test (Option A) | 3 h |
| `check_project.py` import guard | 1 h |
| Copy in Telugu + English, placeholders reviewed | 2 h |
| **Total** | **~1.5 days** |

Ship **after** Phase 9's deletion flow and the `/privacy` + `/delete` pages are live,
because the sample's CTA is the account creation flow those pages describe.

---

## 8. Open questions for the founder

1. Adult check before the sample, or after? (After = more trial; before = clearly a
   parent-directed toy. Recommendation: no adult check for the sample, because
   nothing is collected — but then the sample must be classroom-safe by design.)
2. Three questions or five? Three keeps the "no commitment" promise; five feels like
   a test.
3. Do we want the sample to prove the *Telugu* is good by starting in Telugu for
   users in AP/TS? Recommendation: yes — default to the device locale.
