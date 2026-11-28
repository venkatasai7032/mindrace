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

* Written in Phase 7.
* **Not executed in the build sandbox** that produced them (no Java there), so
  the first run is a review, not a rubber stamp. If a case fails, read the rule
  before editing the test — every case here maps to a line in
  `docs/PHASE7-HARDENING.md`.
* `flutter test` does not run these; they need Node + the emulator.

## What is covered

| Area | Cases |
|---|---|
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
