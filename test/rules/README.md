# Firestore rules tests

Executable specification for `firestore.rules` — the layer that actually stops a
modified app from minting points.

## Run (on your laptop, needs Java 11+)

```bash
# from the repo root
firebase emulators:start --only firestore --project mindrace-test   # terminal 1
cd test/rules && npm install && npm test                            # terminal 2

# or one command:
firebase emulators:exec --only firestore --project mindrace-test "cd test/rules && npm install && npm test"
```

## Status

* Phase 7 wrote the earn-table suite; **V2 added the `learners` suite** (18 cases) when
  `AppConfig.selfServeLearnerEnabled` was still false — the rules ship before the switch so a
  collection cannot exist with no rules to govern it.
* Written in Phase 7.
* **Not executed in the build sandbox** that produced them (no Java there), so
  the first run is a review, not a rubber stamp. If a case fails, read the rule
  before editing the test — every case here maps to a line in
  `docs/PHASE7-HARDENING.md`.
* `flutter test` does not run these; they need Node + the emulator.

## What is covered

| Area | Cases |
|---|---|
| **V2 `learners/**`** — 18+ self-serve learner: create/read/update/delete, the
  un-rewritable 18+ declaration, and `topicStats` being forward-only (a client may
  never shrink a counter or make `correct > attempts`) | **18** (`learners.rules.test.js`) |
| Earn table amounts (task, quiz, game, practice) | 4 |
| Inflated / wrong amounts rejected | 2 |
| The one negative line (Pit Stop Pass) | 1 |
| Append-only ledger | 1 |
| Cross-parent writes and reads | 2 |
| Child counter ceilings and the −150 coin burn | 4 |
| Quiz score / settle caps | 3 |
| Game paid-kind cap + whitelist | 1 |
| Practice XP cap | 1 |
| SRS document shape | 3 |
