# Phase 7 — Hardening: analytics contract, error reporting, rules tests, reconciliation

**Goal:** make the app **observable and provably honest** without a server:
a closed analytics schema a child's data cannot leak through, one error funnel,
executable security-rule tests, and a ledger reconciliation check that can answer
"where did my points go?".

This phase also records, in plain language, the four features that are
**blocked on Cloud Functions** and exactly what has to be built for each.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Analytics event contract | `lib/core/analytics/analytics_event.dart` | closed enum, allow-listed params, no free text — 9 unit tests |
| Analytics sink | `lib/core/analytics/analytics_service.dart` | debug/in-memory implementations, one provider to swap |
| Error funnel | `lib/core/analytics/error_reporter.dart` | `FlutterError.onError` installed in `bootstrap()` |
| Event call sites | quiz settle, three games, revision, pass purchase | 6 real emissions |
| Ledger check | `lib/features/lap/domain/ledger_check.dart` | pure, 5 unit tests |
| Rules tests | `test/rules/` (Node + emulator) | 21 cases (Phase 7) + 4 deletion cases (Phase 9), written not yet run |
| Ledger-kind guard | `tool/check_project.py` §7 | catches the Phase 6 class of bug forever |
| Tests | `test/analytics/*`, `test/lap/ledger_check_test.dart` | 14 cases |

---

## 2. The analytics contract (why an enum, not a string)

```dart
AnalyticsEvent.quizLadderSettled({'score', 'correct', 'perfect', 'paid'})
```

* **Closed list.** Nine events, each with a fixed parameter allow-list. A typo
  or a new idea cannot silently become a new event.
* **No free text.** Every parameter is `num`, `bool`, or a short code matching
  `^[a-z0-9_]{1,32}$`. A nickname, a school, a Telugu sentence — all rejected at
  construction time with `ArgumentError`.
* **Nothing child-identifying.** No child id, no parent uid, no date of birth.
  The child id never leaves the device inside an event.
* **Off by default.** `AppConfig.analyticsEnabled = false` until
  `firebase_analytics` is added and verified on a device. The debug sink prints
  in debug builds and is silent in release.

This is the shape Play Families and the DPDP "minimal data" principle want: you
can read the whole event catalogue in one screen and defend every field.

### Turning on the real sink later

1. `flutter pub add firebase_analytics`
2. `class FirebaseAnalyticsService implements AnalyticsService` — 20 lines
3. swap one provider override in `bootstrap()`
4. flip `AppConfig.analyticsEnabled`

---

## 3. Error reporting

```dart
installErrorHandlers(const DebugErrorReporter());   // bootstrap.dart
```

`FlutterError.onError` and every repository's `AppFailure` go through one
interface. Crashlytics is the same one-line swap as analytics, and the
`context` parameter exists so a report can say `quiz_settle` without ever
including a child's name.

---

## 4. Ledger reconciliation

The invariant, checkable per lap day:

```
sum(pointEvents.xp)    == laps.{dateKey}.xpEarned
sum(pointEvents.coins) == laps.{dateKey}.coinsEarned
```

`LedgerCheck.of(awards: …, lapXp: …, lapCoins: …)` returns a diff string that a
support ticket can paste. Run it in tests today; run it from a debug screen (or
a script) once the app is in beta.

---

## 5. Rules tests (`test/rules/`)

22 executable cases against the **real** `firestore.rules` file, run with the
Firestore emulator:

```bash
firebase emulators:exec --only firestore --project mindrace-test \
  "cd test/rules && npm install && npm test"
```

They cover: earn-table amounts, inflated amounts, the only negative ledger line,
append-only behaviour, cross-parent access, child counter ceilings, the −150 coin
burn, quiz/game/practice caps and SRS document shape.

**Honest status:** written in this phase, **not executed** — the build sandbox
has no Java, so the emulator cannot start. Treat the first run as a review.

---

## 6. Still blocked on Cloud Functions (Phase 7b) — and what each needs

| Feature | Blocker | What Phase 7b builds |
|---|---|---|
| **Server-side quiz grading** | answers must not reach the device | callable `gradeQuizAnswer(questionId, chosen)` → `{correct, xp}`, writes the ledger server-side, then `allow write: if false` on `pointEvents`/`laps.quiz.*` |
| **Leaderboard** | client-written scores are spoofable | callable `publishWeeklyScore` + `weeklyScores/{weekId}_{class}_{medium}_{childId}` written by the function; **nickname only**, parent opt-in, no free-text fields |
| **Weekly Grand Race** | needs a server-issued session and a clock the client cannot fake | callable `startRace()` returns 20 question ids + `expiresAt`; answers are graded server-side; one attempt enforced by document id |
| **FCM push** | `sendToTopic` needs a server | Cloud Function on a schedule + topic per class, quiet hours 20:00–07:00 IST, and a settings toggle that actually works |

Each of them is a **fresh document shape** with no migration of existing child
data — that was the whole point of keeping `pointEvents` append-only and
`stats` on the child document.

---

## 7. Performance checklist (measured without a device)

| Risk | Status |
|---|---|
| Rebuild storms on a ticking timer | quiz/games use a single `Timer.periodic` per screen and `setState` on the smallest subtree that needs it |
| `.select` on object tuples | avoided since Phase 2 (structural records only) |
| Huge `ListView` children | every list is `ListView` + `AppCard` children, no nested scrollables except the deliberate `GridView.count(shrinkWrap)` boards (12–4 cells) |
| Asset size | content JSON ≈ 60 KB total; images are the only fonts-free assets |
| Cold start | Firebase init + prefs only; no blocking network call before the first frame |
| Shader jank | no `BackdropFilter`, no large blurs, no shadows on list items (brand rule) |

A real profile run (`flutter run --profile` + DevTools) is still needed on a
low-end device before beta — that is a Phase 9 gate, not something this sandbox
can do.

---

## 8. How to test on your laptop

```bash
flutter test test/analytics test/lap/ledger_check_test.dart   # 14 cases
flutter test                                                  # all 219
python tool/check_project.py                                  # now includes the ledger-kind guard
```

Then, if you have Java:

```bash
firebase emulators:exec --only firestore --project mindrace-test \
  "cd test/rules && npm install && npm test"
```

### Manual checks (5 minutes)

1. Run the app in debug, finish a quiz ladder → console shows
   `[analytics] quiz_ladder_settled {...}` with no child id in it.
2. Buy a Pit Stop Pass → `[analytics] pass_purchased {held: 1}`.
3. Throw an error on purpose (temporarily `throw Exception('x')` inside a
   button) → one `[error] (flutter)` line, no duplicate reports.
4. Delete a `pointEvents` row in the console, then run
   `LedgerCheck.of(...)` in a test with the remaining awards → it reports a
   mismatch instead of pretending everything is fine.

---

## 9. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| `ArgumentError: does not accept "nickname"` | an event tried to send free text | good — extend the enum instead, and make it numeric |
| No analytics in release | `analyticsEnabled` is false | by design until the vendor SDK is added |
| `npm test` cannot find the emulator | no Java / no `firebase` CLI | install Java 11+ and `npm i -g firebase-tools` |
| Rules test says the rules file is stale | emulator started before your edit | restart the emulator (`emulators:exec` starts a fresh one each time) |
