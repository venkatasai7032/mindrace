# MindRace 🏁

> **Learn daily. Race your mind. Win big.**
> A gamified daily-learning app for Indian school students (Class 6–10), in Telugu + English.

MindRace turns studying into a daily **Lap**: 3 healthy-habit tasks + a 15-question
quiz ladder + a brain game. Streaks, levels, badges and class-wise leaderboards keep
students coming back — while a "race with yourself" framing keeps the struggling
student safe from shame.

**Business:** free tier + parent premium (₹79/mo, ₹649/yr) + school plan.
**Platform:** Flutter (Android first), Firebase, India-first, built for the Google Play
Families policy and India's DPDP Act, 2023.

---

## Status

| Phase | Deliverable | Status |
|---|---|---|
| **0** | Product spec, flows, screens, data model, brand, compliance | ✅ Done |
| **1** | Flutter shell, theme, 5-tab nav, Firebase, parent auth + DPDP consent | ✅ **Done — code in repo** |
| 2 | Track + Daily Tasks + streak + points engine (Cloud Functions) | ⏳ Next |
| 3 | Koteswarudu-style quiz engine | ⏳ |
| 4 | Games (memory, sequence, quick maths) | ⏳ |
| 5 | Learn + flashcards + spaced revision | ⏳ |
| 6 | Levels, badges, leaderboard, Weekly Grand Race | ⏳ |
| 7 | Analytics, Crashlytics, performance, rules hardening | ⏳ |
| 8 | Content pipeline (500 questions, 30 tasks, 100 tips) | ⏳ |
| 9 | Beta, Play listing, privacy policy, Data Safety form | ⏳ |
| 10 | Launch + growth | ⏳ |
| 11 | Premium (Play Billing), ads (maybe), teacher dashboard | ⏳ |

---

## Run it in 15 minutes

```bash
# 1. platform folder (flutter create would overwrite lib/main.dart)
flutter create --org in.mindrace --project-name mindrace --platforms=android ../_scaffold
cp -r ../_scaffold/android . && rm -rf ../_scaffold

# 2. Firebase: create project, add Android app "in.mindrace.app",
#    drop google-services.json in android/app/, enable Email/Password auth,
#    create Firestore in asia-south1, then:
firebase deploy --only firestore:rules

# 3. build
flutter pub get && flutter analyze && flutter test
flutter run
```

Full step-by-step, the 12-step test walkthrough and 15 common errors with fixes:
**[`docs/PHASE1-SETUP.md`](docs/PHASE1-SETUP.md)**.

SDK-free sanity check (imports, ARB parity, bracket balance, leftover TODOs):

```bash
python3 tool/check_project.py
```

---

## What Phase 1 actually contains

| Area | Built |
|---|---|
| **Onboarding** | Welcome (language first) → neutral audience gate → parent sign-up → 18+ adult check → **DPDP consent notice** (Telugu/English, 1 required + 3 separate optional consents, grievance officer) → parent PIN → how-it-works → add child → Track |
| **Auth** | Email + password (no Google Sign-In — Play Families constraint), password reset, session stream |
| **Data** | `parents/{uid}`, `parents/{uid}/children/{cid}`, append-only `consents/{id}` — written in atomic batches |
| **Security** | Rules that scope every read/write to the owning parent and **refuse a child created with non-zero XP/coins** |
| **Shell** | 5 tabs (Track · Learn · Race · Play · Me), per-tab navigation stacks |
| **Theme** | Full token set: indigo/orange/gold palette, Telugu-aware type scale (+15% line height), buttons/cards/fields/avatars |
| **i18n** | 165 strings in English + Telugu, no hardcoded UI text |
| **Testing** | Validators, PIN hashing, level maths, **router gate (11 cases)**, button widget — and a static checker that runs without Flutter |
| **Not built (on purpose)** | Lap engine, quiz, games, badges, leaderboard, delete-account UI, ads, billing — each labelled in-app with its phase |

---

## Documents

| # | File | What's inside |
|---|---|---|
| 00 | [`docs/00-product-spec.md`](docs/00-product-spec.md) | Vision, personas, the Lap, economy, features, metrics, risks, roadmap |
| 01 | [`docs/01-user-flows.md`](docs/01-user-flows.md) | Onboarding/consent, daily loop, quiz, games, SRS, paywall, deletion |
| 02 | [`docs/02-screen-inventory.md`](docs/02-screen-inventory.md) | 43 screens: purpose, states, priority, phase |
| 03 | [`docs/03-data-model.md`](docs/03-data-model.md) | Firestore collections, IDs, indexes, access matrix, anti-cheat, cost model |
| 04 | [`docs/04-brand-guide.md`](docs/04-brand-guide.md) | Logo, colour, Telugu typography, **Puli** mascot brief, motion, tone of voice |
| 05 | [`docs/05-compliance-and-safety.md`](docs/05-compliance-and-safety.md) | Play Families + DPDP mapped to code, data inventory, breach runbook, **lawyer checklist** |
| 06 | [`docs/06-metrics-and-instrumentation.md`](docs/06-metrics-and-instrumentation.md) | North star (WLAS), funnel, event taxonomy, BigQuery SQL |
| 07 | [`docs/07-open-decisions.md`](docs/07-open-decisions.md) | 14 decisions + assumptions + honest risks |
| — | [`docs/PHASE1-SETUP.md`](docs/PHASE1-SETUP.md) | **Run, verify, troubleshoot** |
| — | [`docs/design-tokens.json`](docs/design-tokens.json) | Machine-readable tokens (feeds the theme) |
| — | [`docs/assets/puli-concept.png`](docs/assets/puli-concept.png) | Mascot concept reference (not final art) |

---

## Architecture (as built)

```
lib/
├── main.dart                  # entry point
├── app/
│   ├── bootstrap.dart         # Firebase + App Check, friendly failure screen
│   ├── app.dart               # MaterialApp.router, locale, theme
│   ├── router.dart            # routes + pure, unit-tested onboarding gate
│   └── theme/                 # colours, typography, spacing, ThemeData
├── core/
│   ├── config/app_config.dart # app name, consent version, economy constants
│   ├── constants/             # avatars, legal summaries (te/en)
│   ├── errors/                # Firebase exceptions → 8 localisable kinds
│   ├── providers/             # auth, firestore, prefs, repositories
│   ├── services/              # SharedPreferences + Keystore PIN store
│   ├── utils/                 # validators, PIN hashing, error → text
│   └── widgets/               # button, card, text field, avatar, banners
├── features/
│   ├── auth/                  # domain, data (repositories), presentation
│   ├── onboarding/            # 8 onboarding screens
│   ├── shell/                 # 5-tab shell
│   ├── track|learn|quiz|games|profile/
│   └── settings/              # locale provider
└── l10n/                      # app_en.arb, app_te.arb
test/                          # 5 test files, 30+ assertions
tool/check_project.py          # static checks without the Flutter SDK
firestore.rules                # Phase 1 access control (hardened in Phase 7)
```

**Principles that the code enforces (not just documents):**

1. **Server is the source of truth.** Rules reject any client-created progress.
2. **Consent before collection.** No child document, no token, no event exists
   before `consents/*` is written.
3. **One redirect function** decides the entire onboarding state machine.
4. **No `Ref` in actions or repositories** — dependencies are plain objects, so
   they're testable and version-proof.
5. **Every string is translated.** `tool/check_project.py` fails the build if an
   ARB key is missing in Telugu.

---

## Ground rules

- Work in phases; one phase at a time.
- Child safety > growth: no chat, no UGC, no real money, no behavioural ads.
- Content is data, not code.
- Before every Play submission: re-run the compliance release gate
  (`docs/05-compliance-and-safety.md` §13).
