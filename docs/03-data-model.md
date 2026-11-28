# 03 — Firestore Data Model

**Status:** Phase 0 design baseline. Security rules are *specified* here and *implemented* in
Phase 7. Any change to this file requires a matching rules change — treat it as a contract.

---

## 0. Design decisions (read this before the tables)

| # | Decision | Why |
|---|---|---|
| D1 | **Parent account owns everything.** Children are sub-collections of the parent (`parents/{uid}/children/{cid}`). Children have no separate auth user in v1. | One login = one family = 1 auth MAU. No child email/phone collected (DPDP minimisation). Rules scope by path, so **no extra document reads** to authorise. |
| D2 | **Deterministic document IDs** for anything that can be retried: `laps/{childId}_{dateKey}`, `pointEvents/{childId}_{dateKey}_{kind}_{refId}`, `weeklyScores/{childId}_{weekId}`. | A retried write hits the same doc = **idempotent**. No double XP, no duplicate laps, no "did it save?" bugs. |
| D3 | **Append-only points ledger.** XP/coins/streak on the child doc are a *cache*; `pointEvents` is the truth. | Auditability, anti-cheat, dispute resolution ("Amma, I did complete it"). |
| D4 | **Server time only** for `dateKey`, streak and leaderboards. Day boundary 04:00 IST, computed in one shared function. | Device clocks are wrong/tampered (kids *will* change the date to keep a streak). |
| D5 | **Two content planes:** public content (tasks, tips, flashcards) as versioned JSON on Firebase Hosting CDN; quiz questions in Firestore with client reads **denied**. | CDN JSON = near-zero reads, instant publishing; questions must stay secret to prevent answer-peeking. |
| D6 | **Denormalised read models** for expensive screens: `laps` (home), `leaderboards` (rank), `weeklyScores` (query source). Written by functions only. | Home renders in 3 reads. Leaderboard = 2 reads, not 100. |
| D7 | **Region: `asia-south1` (Mumbai)** for Firestore + Functions. | ~30 ms quiz-answer latency vs ~200 ms from `nam5`. Firestore location is **permanent** — decide before the first write. |
| D8 | **No PII in public docs.** Leaderboards carry `alias` + `avatarId` only; the parent uid is never exposed to other users. | Child safety + DPDP minimisation. |

### ID conventions

```
parentUid    = Firebase Auth uid (28 chars)
childId      = auto-ID or "c_" + 16 random chars (never guessable, stable forever)
dateKey      = "yyyyMMdd" in IST after 04:00 shift, e.g. "20261128"
lapId        = "{childId}_{dateKey}"
weekId       = ISO week "2026-W48"
bucketId     = "w{weekId}_c{classLevel}_{medium}"   e.g. "w2026-W48_c7_te"
eventId      = "{childId}_{dateKey}_{kind}_{refId}"  (see D2)
```

---

## 1. Collection tree

```
consents/{consentId}                     🔒 append-only, owner-readable
deletionRequests/{requestId}             🔒 function-written
parents/{uid}
  ├── children/{childId}
  │     ├── srs/{deckId}                 spaced-repetition state per deck
  │     └── badges/{badgeId}             earned badge + date
  └── devices/{tokenHash}                FCM token + prefs
laps/{lapId}                             today's lap snapshot (home screen)
pointEvents/{eventId}                    append-only rewards ledger
quizSessions/{sessionId}                 server-owned quiz state
weeklyScores/{childId_weekId}            query source for leaderboards
leaderboards/{bucketId}                  { top[100] }  → 1 read per board
  └── ranks/{childId}                    { rank, percentile }
leaderboardWeeks/{weekId}
weeklyRaces/{weekId}
weeklyRaceEntries/{weekId_childId}
questions/{questionId}                   🔒 client reads DENIED
questionStats/{questionId}               🔒 function-written (accuracy, avg ms)
contentPacks/{packId}                    manifest of CDN JSON versions
subjects/{subjectId}                     public catalogue
notifications/{notificationId}           in-app inbox (optional, Phase 6)
auditEvents/{eventId}                    🔒 admin/content actions
```

Public-content catalogues that live as **CDN JSON**, not Firestore (Firestore keeps only the
manifest): `dailyTasks`, `studyTechniques`, `subjectTips`, `flashcardDecks`, `flashcards`.

---

## 2. `parents/{uid}` — the adult account

| Field | Type | Notes |
|---|---|---|
| `uid` | string | = doc id |
| `email` | string | Auth-managed; kept here for support only |
| `phone` | string? | only if OTP signup used, E.164 |
| `displayName` | string | parent's name (for emails) |
| `birthYear` | int | not full DOB — minimisation |
| `adultVerifiedAt` | timestamp | set at S05 |
| `adultVerificationMethod` | string | `self_declared_otp` \| `digilocker` |
| `consentVersion` | string | e.g. `2026-11-28` |
| `consentAt` | timestamp | when accepted |
| `consentId` | string | → `consents/{id}` |
| `childIds` | array<string> | max 3 |
| `activeChildId` | string | last-used child (device-local too) |
| `premium` | map | `{status:"none\|trial\|active\|grace\|expired", productId, expiresAt, autoRenew, platform, purchaseTokenHash, lastVerifiedAt}` |
| `settings` | map | `{language:"te\|en", reminderTime:"19:00", noAds:true, emailReports:true}` |
| `linkedSchoolCode` | string? | Phase 11 |
| `status` | string | `active` \| `consent_withdrawn` \| `deletion_pending` |
| `createdAt` / `lastActiveAt` | timestamp | server timestamps |

> **Never store:** parent's full DOB, Aadhaar, address, photo, contacts. Nothing here is
> needed to run a study app, and every extra field is DPDP liability.

---

## 3. `parents/{uid}/children/{childId}` — the child profile

| Field | Type | Notes |
|---|---|---|
| `childId` | string | doc id |
| `parentUid` | string | duplicated for collection-group queries + functions |
| `nickname` | string | 2–16 chars, display name |
| `nicknameLower` | string | uniqueness + filter checks |
| `classLevel` | int | 6–10 |
| `medium` | string | `te` \| `en` \| `bi` |
| `avatarId` | string | `av_puli_01` … |
| `xp` | int | lifetime, **server-written only** |
| `level` | int | 1–5 (Rookie…Legend), derived from xp |
| `coins` | int | server-written only |
| `streak` | map | `{current:int, longest:int, lastLapDateKey:string, passes:int, passesUsedWeek:string, passesUsedCount:int}` |
| `stats` | map | `{laps:int, quizzesCompleted:int, questionsAnswered:int, correct:int, gamesPlayed:int, minutesLearned:int, subjectAccuracy:{maths:0.72,...}}` |
| `badgeIds` | array<string> | bounded (≤ 40) — full detail in `badges/` subcollection |
| `leaderboardOptIn` | bool | parent's choice at S04; nickname-only |
| `notificationsOptIn` | bool | parent's choice |
| `reminderTime` | string? | `"19:00"`, child override |
| `lastActiveDateKey` | string | for comeback nudges |
| `onboardedAt` | timestamp | |
| `status` | string | `active` \| `paused` \| `pending_delete` |

**Document size check:** the maps above are bounded (< 1 KB). Never store per-question history
here — that's the ledger's job.

---

## 4. `laps/{lapId}` — today's lap (the home-screen read model)

`lapId = "{childId}_{dateKey}"`. Created lazily by `ensureLap` (callable on app open, or by
the task/quiz/game functions). One doc per child per day.

```json
{
  "lapId": "c_9fA2kL_20261128",
  "parentUid": "u_8Xk...",
  "childId": "c_9fA2kL",
  "dateKey": "20261128",
  "classLevel": 7,
  "medium": "te",
  "tasks": { "completed": 2, "total": 3, "completedIds": ["task_fruit", "task_walk"],
             "confirmedIds": ["task_fruit"], "points": 20 },
  "quiz":  { "sessionId": "qs_771", "status": "completed", "score": 150, "correct": 9, "points": 170 },
  "game":  { "gameId": "quick_maths", "sessions": 1, "bestScore": 18, "points": 15 },
  "status": "open",              // open | complete | missed
  "bonusAwarded": false,
  "xpEarned": 205,
  "coinsEarned": 48,
  "completedAt": null,
  "createdAt": "<serverTimestamp>",
  "updatedAt": "<serverTimestamp>"
}
```

Rules: client can **read** own lap. Client can **write only** `tasks.completedIds` /
`confirmedIds` (and only add, never remove, and never more than the allotted task ids).
Everything else = function-only.

> **Phase 2 amendment (no Blaze plan yet).** Until Cloud Functions exist, the
> client writes this document inside a Firestore transaction, so the lap fields
> the client may write are wider than above. `firestore.rules` compensates with
> forward-only checks (ids frozen, one tick per write, `xpEarned ≤ 90`,
> `coinsEarned ≤ 40`, `status: complete` only at 3/3, `bonusAwarded` only with
> completion) and `pointEvents` stays append-only with fixed amounts. Phase 7
> moves the write back to a callable and flips these to `allow write: if false`.
> See `docs/PHASE2-LAP-ENGINE.md` §4 and §6. `status`, `bonusAwarded`, `xpEarned` are server-controlled to
prevent "client says lap complete" exploits.

> **Phase 3 amendment (quiz ladder).** The `quiz` block is written by the client
> in the same transaction pattern, so its shape is now
> `{ "status": "not_started" | "finished", "score": int, "correctCount": int,
> "settled": bool }` — no `sessionId`, no `points` (score **is** points, so the
> two numbers cannot drift). Rules enforce: `score` grows by ≤ 40 per write and
> ≤ 600 total, `correctCount` by ≤ 1 and ≤ 15, both frozen once `settled` is
> `true`, and `settled` may flip only when `status == "finished"`. Day ceilings
> became `xpEarned ≤ 500` and `coinsEarned ≤ 105` (tasks 90/40 + quiz 410/65).
> Ledger kinds `quiz_answer` (10/20/40 XP, 2 coins), `quiz_finish` (10/15) and
> `quiz_perfect` (50/20) are whitelisted in `awardIsFromEarnTable`.
> See `docs/PHASE3-QUIZ-ENGINE.md` §4.

> **Phase 4 amendment (games).** `game` is now
> `{ "status": "not_started" | "done", "sessions": int, "paidKinds": [string],
> "bestScore": int }`. Rules enforce one more session per write (≤ 12), at most
> two paid kinds per lap day, `paidKinds` additions only from
> `['memory','sequence','quick_maths']`, and `bestScore <= 600`. Ledger kind
> `game_played` is fixed at 15 XP / 10 coins. Day ceilings rose to
> `xpEarned <= 600` / `coinsEarned <= 130` to fit tasks + quiz + games +
> practice. See `docs/PHASE4-GAMES.md` §4.

> **Phase 5 amendment (spaced repetition).** `laps` gained `practiceXp` (int,
> +2 per card, ≤ 40 a day). New subcollection
> `parents/{uid}/children/{childId}/srs/{cardId}` holds
> `{cardId, dueDateKey, intervalDays, reps, lapses, ease}` — one document per
> studied card rather than per deck, so two devices reviewing different cards
> never contend. Ledger kind `practice` is fixed at 2 XP / 0 coins.
> See `docs/PHASE5-LEARN-SRS.md` §4.

---

## 5. `pointEvents/{eventId}` — the append-only ledger

```json
{
  "eventId": "c_9fA2kL_20261128_quiz_answer_q7",
  "parentUid": "u_8Xk...",
  "childId": "c_9fA2kL",
  "kind": "quiz_answer",              // task | quiz_answer | quiz_finish | quiz_perfect
                                       // | game | lap_bonus | streak_bonus | badge | comeback
  "refType": "question", "refId": "q_0451",
  "xp": 20, "coins": 2,
  "dateKey": "20261128",
  "streakDay": 12,
  "source": "server",
  "clientTs": "<client timestamp, informational only>",
  "createdAt": "<serverTimestamp>",
  "meta": { "segment": 2, "msSpent": 8400, "appVersion": "1.0.3+12" }
}
```

**Invariants**
1. Written only inside a transaction/function; never by the client (`allow write: if false`).
2. Doc ID is deterministic → a duplicate request is a no-op (`create` semantics), not a second award.
3. Sum of `xp` for a child **must equal** `children.xp` — verified nightly by a reconciliation
   function that alerts on drift > 0.
4. Retention: keep 24 months (needed for "your year in review" + disputes), then aggregate
   into `stats`.

Why a ledger instead of just incrementing a counter: it makes the reward system auditable,
testable (replay a day and assert the same total), and disputes resolvable. It also gives us
the data for "which task actually retains kids" without touching user-level analytics.

---

## 6. `quizSessions/{sessionId}` — server-owned quiz state

> **Status in Phase 3:** this collection is **not written yet**. The ladder runs
> on the device and reports through `laps.quiz.*` + `pointEvents`; a session
> document only makes sense once grading moves server-side (Phase 7), because
> its whole value is that the client cannot forge `answers`. The shape below is
> the target shape, kept here so Phase 7 is a fill-in and not a redesign.

```json
{
  "sessionId": "qs_9f2b71",
  "parentUid": "u_8Xk...",
  "childId": "c_9fA2kL",
  "mode": "daily",                    // daily | practice | weekly_race
  "weekId": null,
  "questionIds": ["q_0451", "q_0072", "..."],
  "cursor": 6,
  "answers": [
    { "qId": "q_0451", "chosen": 2, "correct": true, "ms": 8400, "lifeline": null,
      "xp": 10, "at": "<ts>" }
  ],
  "lifelines": { "fifty": 1, "skip": 1, "hint": 0 },
  "banked": 50,
  "status": "active",                // active | banked | finished | expired | voided
  "startedAt": "<ts>",
  "expiresAt": "<ts + 45min>",
  "score": 0, "correctCount": 0,
  "serverSeed": 1234567,             // reproducible question selection
  "rewarded": false,                 // true once XP/coins granted for this daily ladder
  "flags": []                        // ["timing_anomaly","resumed_twice"]
}
```
Rules: read own session allowed (needed for resume UI) but **the `answers` map must never
include `correctIndex` of future questions**. Writes: none from client — every interaction
goes through `submitAnswer`.

Session lifecycle: `active` → (`banked` | `finished`) → rewards applied exactly once
(`rewarded: true`). `expired` after 45 min of inactivity. A second `active` daily session for
the same `dateKey` is rejected (409 `ALREADY_HAVE_SESSION`) unless it is a resume.

---

## 7. `questions/{questionId}` — quiz bank (client-denied)

| Field | Type | Notes |
|---|---|---|
| `questionId` | string | `q_0451` |
| `groupId` | string | links language variants (`g_0781`) |
| `lang` | string | `en` \| `te` |
| `subjectId` | string | `maths` |
| `classLevel` | int | 6–10 (the class this question belongs to) |
| `difficulty` | int | 1 (easy) / 2 (medium) / 3 (hard — drives ladder segment) |
| `question` | string | ≤ 140 chars (fits 2 lines on a 5" screen) |
| `options` | array<string> | exactly 4 |
| `correctIndex` | int | 0–3 — **never sent to client** |
| `explanation` | string | 2 lines, why the answer is right |
| `hint` | string | 1 line, must not contain the answer |
| `topic` | string | `mensuration`, `photosynthesis` (for weak-topic reports) |
| `tags` | array<string> | |
| `source` | string | `authored` \| `ncert` \| `ap_ssc` — attribution matters |
| `status` | string | `draft` \| `review` \| `published` \| `retired` |
| `authorId` / `reviewedBy` | string | audit trail of content QA |
| `reviewedAt` / `publishedAt` | timestamp | |
| `version` | int | bump on edit; sessions pin a version |
| `stats` | map | `{attempts, correctRate, avgMs, pValue}` — function-written |

**Question quality gate (Phase 8):** no question reaches `published` without `reviewedBy`
set to a real subject reviewer, `explanation` non-empty, and 4 options with no duplicates.
A cron function auto-retires questions with `correctRate < 0.15` or `> 0.95` after 200 attempts.

---

## 8. `consents/{consentId}` — the DPDP audit record

Append-only. Never updated, never deleted except via the deletion pipeline (which keeps a
minimal receipt).

```json
{
  "consentId": "cs_20261128_8Xk",
  "parentUid": "u_8Xk...",
  "consentVersion": "2026-11-28",
  "noticeLanguage": "te",
  "accepted": { "core": true, "leaderboard": true, "notifications": false, "crashReports": true },
  "method": "self_declared_otp",
  "adultBirthYear": 1985,
  "ipHash": "sha256:...",            // hashed, truncated — for audit, not tracking
  "appVersion": "1.0.0+1",
  "acceptedAt": "<serverTimestamp>",
  "withdrawnAt": null,
  "withdrawalReason": null
}
```
Withdrawal writes `withdrawnAt` on the **new** doc and flips `parents.status`; the original
record is never mutated (append a new consent doc on re-consent).

---

## 9. Anti-cheat model (how the score is actually protected)

| Threat | Defence |
|---|---|
| Client sends `{"score": 9999}` | No endpoint accepts a score. Only `submitAnswer(qId, option)`. |
| Reads `correctIndex` from Firestore | Rules deny all client reads on `questions`. Answers arrive only after submission. |
| Replays the same answer call | `pointEvents` deterministic ID + `quizSessions.cursor` check → 409. |
| Grinds the daily quiz for coins | `quizSessions.mode` + `rewarded` + `dateKey` caps enforced server-side. |
| Changes device clock | All `dateKey`/streak/week logic uses server time. `clientTs` is informational. |
| Rooted device / modified APK / script kid | Firebase **App Check (Play Integrity)** required on callables; failures logged and blocked. |
| Bot farming the leaderboard | `weeklyScores` only increments from validated laps; timing anomaly flags; weekly manual review of top 20. |
| Shares answer keys on WhatsApp | Question pool ≥ 500/class, `serverSeed` randomisation, spaced repetition of previously-seen items — sharing a screenshot helps less than it seems. |

---

## 10. Access-control matrix (rules contract, implemented in Phase 7)

Legend: `own` = the authenticated parent owns the doc · `auth` = any signed-in user ·
`fn` = Cloud Function (Admin SDK, bypasses rules) · `—` = denied.

| Path | Client read | Client write | Notes |
|---|---|---|---|
| `parents/{uid}` | own | own **but only** `settings`, `activeChildId`, `displayName`, `lastActiveAt` | premium/consent fields are function-only |
| `parents/{uid}/children/{cid}` | own | own, **only** `nickname`, `avatarId`, `medium`, `reminderTime`, `notificationsOptIn*` | xp/coins/streak/stats/level/badgeIds locked; `leaderboardOptIn` change goes through a function so the leaderboard mirror is updated |
| `…/children/{cid}/srs/{deckId}` | own | own (full) | pure client state, low risk |
| `…/children/{cid}/badges/{id}` | own | — | fn only |
| `laps/{lapId}` | own | limited (`tasks.completedIds`, `confirmedIds` only) | validated by rules |
| `pointEvents/*` | own | — | read for "my history" screen |
| `quizSessions/*` | own | — | sanitised; no future answers |
| `questions/*` | **—** | — | admin only via console/functions |
| `contentPacks/*` | auth | — | manifest |
| `subjects/*` | auth | — | catalogue |
| `leaderboards/{bucket}`, `…/ranks/{cid}` | auth | — | alias only |
| `leaderboardWeeks/*`, `weeklyRaces/*` | auth | — | |
| `weeklyScores/{cid_week}` | own | — | |
| `weeklyRaceEntries/*` | own | — | |
| `consents/*` | own | create only (never update/delete) | |
| `deletionRequests/*` | own | create | status fn-updated |
| `auditEvents/*`, `questionStats/*` | — | — | admin |

Rules sketch (the shape; full file lands in Phase 7):

```js
function isParentOf(childId) {
  return request.auth != null
      && exists(/databases/$(database)/documents/parents/$(request.auth.uid)/children/$(childId));
}
match /laps/{lapId} {
  allow read: if request.auth.uid == resource.data.parentUid;
  allow update: if request.auth.uid == resource.data.parentUid
    && request.resource.data.diff(resource.data).affectedKeys()
         .hasOnly(['tasks', 'updatedAt']);
}
match /questions/{qId} { allow read, write: if false; }   // functions only
```

> Cost note: `exists()` in a rule costs **1 read**. It's used only on paths where the child id
> is not already implied by the parent path — most rules match `/parents/{uid}/...` so no
> extra read is needed. Budget for this in Phase 7 with a rules unit-test suite
> (`@firebase/rules-unit-testing`).

---

## 11. Composite indexes (create in Phase 1/3)

| Collection | Fields | Query |
|---|---|---|
| `laps` | `parentUid ASC, dateKey DESC` | "my last 30 laps" (history, parent report) |
| `laps` | `childId ASC, status ASC, dateKey DESC` | "missed laps" reconciliation |
| `pointEvents` | `childId ASC, createdAt DESC` | reward history |
| `pointEvents` | `childId ASC, dateKey ASC, kind ASC` | daily cap checks |
| `weeklyScores` | `bucketId ASC, xp DESC` | top-100 build (use a stored `bucketId` field) |
| `weeklyRaceEntries` | `weekId ASC, score DESC` | race results |
| `questions` | `status ASC, classLevel ASC, subjectId ASC, difficulty ASC` | session builder |
| `deletionRequests` | `status ASC, requestedAt ASC` | nightly worker |

Single-field indexes are automatic; only the above need manual creation.

---

## 12. Cost model (know this before you scale)

Assumptions: 2.5 sessions/child/day, home screen = 3 reads (parent + child + lap, all cached
in memory per session, so effectively ~1.5), quiz = 15 function calls, leaderboard cached 5 min.

| DAU | Firestore reads/day | Writes/day | Function calls/day | Est. infra/month* |
|---|---|---|---|---|
| 100 (beta) | ~4k | ~1k | ~4k | **$0** (free tier) |
| 1,000 | ~40k | ~12k | ~40k | ~$3 |
| 10,000 | ~400k | ~120k | ~400k | ~$25–40 |
| 50,000 | ~2.0M | ~600k | ~2.0M | ~$120–180 |

\* Excludes Auth MAU beyond the free tier (Identity Platform bills ~$0.0055/MAU above 50k
MAU — with 50k DAU you may have 200k+ registered users, so **budget ~$800/mo and verify**),
Cloud Storage for avatars, and AdMob-free assumptions. Check current GCP pricing before
committing to a price point.

**Cost levers already designed in:** CDN JSON instead of Firestore content docs,
leaderboard caching (2 reads, refreshed every 10 min), per-session in-memory caching,
`laps` as a single read model, Remote Config instead of config documents.

---

## 13. Data lifecycle & retention

| Data | Retention | On deletion |
|---|---|---|
| Child profile, laps, sessions, SRS, badges | while account active | deleted within 30 days |
| `pointEvents` | 24 months, then aggregated | deleted with account (aggregate kept, no identifiers) |
| `consents` | 7 years after withdrawal (legal defence) | receipt kept, rest deleted |
| Billing records | 8 years (Indian tax law) | kept, tied to parent email only |
| Crash logs (Crashlytics) | 90 days | n/a (no user ID attached) |
| Aggregated metrics (no identifiers) | forever | n/a |
| Backups | 30-day rolling | purged on next cycle |

Nightly worker `pruneExpiredData` enforces the above and writes to `auditEvents`.

---

## 14. What we are *not* modelling (deliberately)

- **No `users` collection mirroring Auth** (cost + drift).
- **No chat/messages/social graph** — no open chat with strangers, ever.
- **No per-question history at the child level** (only aggregates) — smaller data = smaller
  breach surface. Question-level data lives in `quizSessions` with a 90-day TTL.
- **No device fingerprint** beyond a hashed FCM token and `appVersion`.
- **No school/teacher entities in v1** — they arrive in Phase 11 with their own consent
  model (school as data fiduciary changes the legal picture; do not retrofit).

---

## 15. Seed data needed on day 1 (Phase 1 checklist)

| Collection / file | Count | Owner |
|---|---|---|
| `subjects` | 6 (maths, science, social, english, telugu, reasoning) | founder |
| `contentPacks/manifest` | 1 | Phase 8 |
| `dailyTasks` (CDN) | 30 | Phase 8 |
| `studyTechniques` (CDN) | 6 | Phase 5 |
| `subjectTips` (CDN) | 5 subjects × 5 classes × 4 tips = 100 | Phase 8 |
| `flashcardDecks` + cards (CDN) | 10 decks × 20 cards | Phase 8 |
| `badges` | 24 | Phase 6 |
| `levels` (hardcoded in Dart constants) | 5 | Phase 2 |
| `questions` | 100 per class minimum (500 total) for a credible beta | Phase 8 |
| `weeklyRaces` | 1 template per week (function-generated) | Phase 6 |
