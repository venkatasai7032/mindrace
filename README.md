# MindRace 🏁

> **Learn daily. Race your mind. Win big.**
> A gamified daily-learning app for Indian school students (Class 6–10), in Telugu + English.

MindRace turns studying into a daily **Lap**: 3 healthy-habit tasks + a 15-question
quiz ladder + a brain game. Streaks, levels, badges and class-wise leaderboards
keep students coming back — while a "race with yourself" framing keeps the
struggling student safe from shame.

**Business:** free tier + parent premium subscription (₹79/mo, ₹649/yr) + school plan.
**Platform:** Flutter (Android first), Firebase, India-first, built for the Google Play
Families policy and India's DPDP Act, 2023.

---

## Status

| Phase | Deliverable | Status |
|---|---|---|
| **0** | Product spec, user flows, screen inventory, Firestore data model, brand guide, compliance map | ✅ **Done** (this commit) |
| 1 | Flutter project setup, theme, navigation, Firebase, auth + parent consent | ⏳ Next |
| 2 | Home (Track) + Daily Tasks + streak + points engine | ⏳ |
| 3 | Koteswarudu-style quiz engine | ⏳ |
| 4 | Games (memory match, sequence memory, quick maths) | ⏳ |
| 5 | Learn + flashcards + spaced-revision notifications | ⏳ |
| 6 | Levels, badges, leaderboard, Weekly Grand Race | ⏳ |
| 7 | Analytics, Crashlytics, performance, Firestore security rules | ⏳ |
| 8 | Content pipeline (100+ questions, 30 tasks, 20 tips) + moderation | ⏳ |
| 9 | Beta, Play Store listing, privacy policy, Data Safety form | ⏳ |
| 10 | Launch + growth (schools, Reels, WhatsApp) | ⏳ |
| 11 | Premium (Play Billing), ads, teacher dashboard | ⏳ |

---

## Phase 0 documents (read in this order)

| # | File | What's inside |
|---|---|---|
| 00 | [`docs/00-product-spec.md`](docs/00-product-spec.md) | Vision, personas, the Lap, economy, feature spec, free vs premium, metrics, risks |
| 01 | [`docs/01-user-flows.md`](docs/01-user-flows.md) | Onboarding + parental consent, daily loop, quiz, game, SRS, paywall, deletion — as diagrams |
| 02 | [`docs/02-screen-inventory.md`](docs/02-screen-inventory.md) | 43 screens with IDs, purpose, states, priority |
| 03 | [`docs/03-data-model.md`](docs/03-data-model.md) | Firestore collections, fields, IDs, indexes, access matrix, cost model, anti-cheat |
| 04 | [`docs/04-brand-guide.md`](docs/04-brand-guide.md) | Logo, colours, type, mascot brief, motion, tone of voice, accessibility |
| 05 | [`docs/05-compliance-and-safety.md`](docs/05-compliance-and-safety.md) | Play Families + DPDP mapped to product decisions, lawyer checklist |
| 06 | [`docs/06-metrics-and-instrumentation.md`](docs/06-metrics-and-instrumentation.md) | North star, funnel, event taxonomy (Phase 7-ready) |
| 07 | [`docs/07-open-decisions.md`](docs/07-open-decisions.md) | 12 decisions I need from you + my recommendation for each |
| — | [`docs/design-tokens.json`](docs/design-tokens.json) | Machine-readable tokens → feeds `AppTheme` in Phase 1 |

## Repo layout (target, built from Phase 1)

```
lib/
  app/            # app shell, router, theme, bootstrap
  core/           # errors, utils, constants, extensions, widgets, services
  features/
    onboarding/   # welcome, consent, add child
    auth/         # parent auth + parent gate
    track/        # home, lap, daily tasks
    quiz/         # ladder engine, lifelines, results
    games/        # memory match, sequence, quick maths
    learn/        # techniques, tips, flashcards, SRS
    profile/      # levels, badges, leaderboard, settings
    race/         # weekly grand race
    premium/      # paywall, billing
  data/           # Firestore/Remote Config/notifications repositories
functions/        # Cloud Functions (scoring authority, leaderboards, consent)
content/          # authored question banks, tasks, tips (JSON → CDN)
docs/             # this folder
test/             # unit + widget tests
```

## Ground rules for this build

1. **Server is the source of truth** for points, coins, streaks and quiz answers. The
   client never grants rewards.
2. **Child safety > growth.** No chat, no user-generated content, no real money, no
   behavioural ads, no location.
3. **Content is data, not code.** Questions/tasks/tips update without an app release.
4. **Every release compiles, tests pass, and Play Families policy is re-checked.**
