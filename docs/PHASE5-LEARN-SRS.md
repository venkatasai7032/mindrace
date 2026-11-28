# Phase 5 — Learn: flashcards + spaced repetition

**Goal:** the Learn tab answers one question every day — *"what should I revise
right now?"* — with a 3-minute queue: the cards that are due today, then up to
5 new cards. Each review pays **2 XP** (25% of a task), never coins, capped at
**40 XP a day**.

**No Cloud Functions.** Scheduling is pure Dart, the review write is one
document, and the practice XP goes through the same lap transaction + rules
pattern as Phases 2–4.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Card model (te + en) | `lib/features/learn/domain/flash_card.dart` | defensive `fromJson` |
| SRS state + scheduler | `lib/features/learn/domain/srs_review.dart` | SM-2-lite, 13 unit tests |
| Today's queue | `lib/features/learn/domain/study_queue.dart` | due-first, 5 new/day, cap 20, 8 tests |
| Deck content (24 cards) | `assets/content/flashcards.json` | maths 6, science 6, social 6, english 6 |
| Deck loader | `lib/features/learn/data/flashcard_deck.dart` | dup-id + minimum-size guards, 8 tests |
| SRS storage | `lib/features/learn/data/srs_repository.dart` | `…/srs/{cardId}` per card |
| Practice XP | `lap_repository.dart` → `awardPractice` | 2 XP per card, 40/day, ledger kind `practice` |
| Providers | `lib/features/learn/presentation/learn_providers.dart` | deck, reviews, queue, rate action |
| Learn screen | `lib/features/learn/presentation/learn_screen.dart` | queue summary, subject counts, 3 techniques |
| Revision screen | `lib/features/learn/presentation/revision_screen.dart` | flip → Again / Good / Easy |
| Rules | `firestore.rules` → `srs/{cardId}`, `practice`, `laps.practiceXp` | see §4 |
| Tests | `test/learn/*.dart` (3 files, 29 cases) | `flutter test test/learn` |

**Deliberately not in Phase 5**: user-made cards (Phase 11+), audio, images,
deck-by-deck browsing, study reminders (Phase 6 FCM notifications), Brain Score
(Phase 7).

---

## 2. The scheduler (SM-2-lite, three buttons)

| Rating | Interval | Ease | Lapses |
|---|---|---|---|
| **Again** | 1 day (tomorrow, not "in 10 minutes") | −0.2 | +1 |
| **Good** | new → 1 day, else `interval × ease` | unchanged | — |
| **Easy** | new → 3 days, else `interval × ease × 1.3` | +0.15 | — |

Ease is clamped to **1.3 – 2.8**, intervals to **1 – 120 days**. Why three
buttons instead of SM-2's five: a 10-year-old cannot honestly rate "how was
that, 3 or 4?", and a card that returns *today* after a miss teaches the wrong
lesson (it should come back tomorrow, after sleep).

Everything is date-key based (`yyyyMMdd`, the same lap-day key as the rest of
the app), so a session at 1 am is still "yesterday" and the due list never
drifts by timezone.

---

## 3. The queue

```
due reviews (oldest due date first, ties by card id)
   + new cards for this class (≤ class + 1, id order) up to 5
   → capped at 20 cards per session
```

* **due first** — that is the whole point of spacing
* **5 new cards/day** is the free tier (spec §9); Phase 11 raises it for premium
* **20 cards max** keeps the practice budget honest: 20 × 2 XP = 40 XP

---

## 4. Writes and rules

```
SET   parents/{uid}/children/{cid}/srs/{cardId}   { cardId, dueDateKey, intervalDays, reps, lapses, ease, updatedAt }
PUT   laps/{childId}_{dateKey}.practiceXp         (≤ 40)
PUT   pointEvents/{childId}_{dateKey}_practice_{cardId}   (2 XP, 0 coins)
PUT   parents/{uid}/children/{cid}.xp             (+2, bounded per write)
```

Rules:

```
srs create: reps == 1, ease 1.3–2.8, interval 1–120, dueDateKey 8 chars
srs update: reps == previous + 1, lapses non-decreasing, same ranges
laps:      practiceXp <= previous + 2 and <= 40 (and == 0 on creation)
ledger:    kind 'practice' → xp == 2 && coins == 0
```

Because the ledger id contains the card id, reviewing the same card twice in a
day pays once. The 40 XP cap is enforced by the lap document, so even a
modified client cannot farm practice XP.

### What this does not stop (be honest)

A child could mark every card **Easy** to make them disappear for a week. That
is self-harm, not cheating — the cards simply come back later, and no points are
gained by it.

---

## 5. Data model delta

`laps/{childId}_{dateKey}` gained `practiceXp` (int). New subcollection
`parents/{uid}/children/{childId}/srs/{cardId}` — one document per studied card
(the data model §1 said "per deck"; per card avoids two phones fighting over one
document while reviewing different cards). Ledger kind `practice` added to the
earn table. Day ceiling stays 600 XP / 130 coins (tasks 90 + quiz 410 + games 30
+ practice 40 = 570).

---

## 6. How to test on your laptop

### 6.1 Automated

```bash
flutter test test/learn      # 29 cases
flutter test                 # all 182
python tool/check_project.py
```

Highlights: `again` returns tomorrow; four "good" ratings stretch the interval
1 → 3 → 8 → 20; ease never leaves 1.3–2.8; the interval caps at 120 days; due
cards come before new ones and the longest-overdue comes first; a 40-card due
pile still yields a 20-card session.

### 6.2 On the phone (6 minutes)

1. Learn tab → "5 due · 5 new" (first run: 0 due, 5 new).
2. Start revision → tap **Show answer** → rate the card **Good** → next card.
3. Finish all 5 → "Revision done" → back on Learn, XP bar moved by 10.
4. Restart the app, open Learn → the 5 cards are **not** due again today.
5. Set the phone clock forward 2 days (or wait) → they come back.
6. Review 20 cards in one day → the 21st says practice is capped
   (`practiceXp` stops at 40).
7. Airplane mode mid-session → the card is not lost: the rating retries, and the
   XP is simply missing (never negative).

### 6.3 Rules Playground

| Attempt | Expected |
|---|---|
| `srs/c1` with `reps: 5` on create | deny (create is first review only) |
| `srs/c1` update with `reps: resource.reps + 2` | deny |
| `srs/c1` with `ease: 3.5` | deny |
| `srs/c1` with `intervalDays: 400` | deny |
| `pointEvents/..._practice_m1` with `coins: 5` | deny |
| `laps` update with `practiceXp: 42` | deny |

---

## 7. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| Learn says "nothing due" but the deck is new | deck asset failed to load (`flashcards.json` bad) | the loader throws with the card id — check the JSON |
| Every card looks new every day | `dateKey` mismatch between save and read | both come from `todayKeyProvider`; never use `DateTime.now()` directly |
| Practice XP stuck at 40 | the daily cap working | expected |
| SRS documents pile up | normal: one per studied card, never deleted while the child exists | Phase 9 deletion cascades remove them |
| Rating a card twice quickly | second call uses the state from the stream (may be stale) | reps still grow by one per write; rules reject a double increment |

---

## 8. Cost

A 20-card session = 20 stream updates + 20 small writes + 20 practice
transactions ≈ 60 reads / 60 writes a day for one child — about 0.1% of the
Spark free tier. The deck itself is a bundled asset (0 reads); Phase 8 moves it
to Hosting.
