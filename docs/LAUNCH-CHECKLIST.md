# LAUNCH-CHECKLIST — every human-only task, in dependency order

Written 29 Nov 2026. **Nothing in this file can be done by an agent**: each step needs an account,
a payment, a device, a native speaker, or a lawyer. Steps are ordered by dependency — step 4
cannot start before step 3, and step 9 cannot ship before step 7.

Mark a box only when the step is *observed working*, not when it is "mostly done".

**Time estimate:** 3–4 focused days of human work, plus 2–4 weeks of waiting (content review and
the Play Console review are not compressible). The realistic earliest beta: **mid-January 2027**.

Legend: **[you]** founder · **[dev]** someone with a Flutter SDK on their machine · **[lawyer]**
counsel · **[teacher]** a Telugu-medium teacher.

---

## Phase A — the repo can build at all (½ day, [dev])

### A1. Scaffold the native shells

`android/` is not in git (it is machine-generated), which is why nothing native could ever be
compiled in the sandbox that wrote the code.

```bash
cd mindrace
flutter create --platforms=android --org in.mindrace --project-name mindrace .
```

Check afterwards: `android/app/build.gradle(.kts)` exists, and `git status` shows `android/` as new.
Decide now whether to commit it — **recommended: yes**, with `key.properties` and `*.jks` ignored.
A per-machine `android/` means every bug report needs a rebuild from an unknown state.

### A2. Apply the build settings

Follow `docs/RELEASE-BUILD.md` §1: `minSdk 23`, `targetSdk 34`, `compileSdk 34`,
`multiDexEnabled true`. Then §3 for the permission list — **exactly two** permissions
(`INTERNET`, `POST_NOTIFICATIONS`). Adding a third turns into a Data Safety answer and a Families
review question.

### A3. Flavors

Copy the `productFlavors` block from `docs/V2-FLAVORS.md` §3 verbatim: `school` and `goals`.
Two application ids: `in.mindrace.app` and `in.mindrace.goals`.

### A4. First compile, and accept that it will fail

```bash
flutter pub get
flutter gen-l10n
flutter analyze          # expect errors; this is the first time the code is seen by a compiler
flutter test             # 455 cases, 0 executed so far
```

The 173 cases written in V2 and Round 5 have never run. Budget **1–2 days** here, not an hour.
`flutter analyze` failures are real; fix them, do not relax `analysis_options.yaml`.

---

## Phase B — Firebase (½ day, [you] + [dev])

### B1. Create the project — **in `asia-south1`**

1. <https://console.firebase.google.com> → Add project → name `mindrace-prod`.
2. Google Analytics: **off** for now (it adds a Data Safety disclosure you do not need yet).
3. Build → Firestore Database → Create database → **Location: `asia-south1` (Mumbai)** →
   production mode.

> **This location is permanent.** It cannot be changed on an existing project, and it is the one
> decision in this whole list you cannot undo by deleting a config file. Getting it wrong means
> ~200 ms per question instead of ~30 ms, for the life of the app.

4. Create a **second, separate** project `mindrace-dev` for development, so a test write can never
   touch a real parent's record.

### B2. Plan choice

* **Spark (free)** is enough for the beta: Firestore reads/writes, Auth, and local notifications
  need no Cloud Functions. There is no billing code in this repo (`docs/GAP-LIST.md` row 17).
* **Blaze** is needed the day you enable: Cloud Functions (Phase 7b), or a scheduled job, or the
  `goalInterests` rollup. Do not upgrade until one of those is actually being built — a Spark
  project cannot accidentally spend money.

### B3. Wire the app

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=mindrace-dev --platforms=android
```

This writes `lib/firebase_options.dart` and `android/app/google-services.json`.
**`lib/firebase_options.dart` must be git-ignored** — it contains an API key. Confirm:

```bash
grep -q firebase_options .gitignore || echo "firebase_options.dart" >> .gitignore
```

Add this to `AppConfig` (or read from `--dart-define`) so the flavor picks the right project:

```bash
flutter run --dart-define=APP_FLAVOR=school
flutter build appbundle --release --dart-define=APP_FLAVOR=school
```

### B4. Auth providers

Firebase → Authentication → Sign-in method:

* **Email/Password** — enable.
* **Phone** — optional; if enabled, add the Play Integrity / reCAPTCHA config and expect an SMS
  bill.
* Do **not** enable Google/Facebook/Apple sign-in: none is implemented in the app, and an enabled
  provider is an unused attack surface.

### B5. Deploy the rules

```bash
firebase login
firebase use mindrace-dev
firebase deploy --only firestore:rules
```

Before deploying to **prod**, run the rules tests (Phase D3). A rule deployed untested to prod is
the one mistake that is not recoverable by code.

Rules background worth knowing: `firestore.rules` has a catch-all
`match /{document=**} { allow read, write: if false; }`, so a collection with no explicit block is
**denied**, not open. The `learners/**` and `goalInterests/**` blocks added in Round 5 ship while
their features are still switched off, deliberately.

---

## Phase C — assets the founder must supply (½ day + waiting)

### C1. Telugu font (this is not optional)

The app renders Telugu, and the default Android font coverage for Telugu is inconsistent across
OEMs — a Xiaomi and a Samsung will render the same string at different weights, and some drop the
glyphs entirely.

1. Download **Noto Sans Telugu** (SIL Open Font License 1.1, free for commercial use):
   <https://fonts.google.com/noto/specimen/Noto+Sans+Telugu>
2. Put the files in `assets/fonts/`:
   * `NotoSansTelugu-Regular.ttf`
   * `NotoSansTelugu-Medium.ttf`
   * `NotoSansTelugu-Bold.ttf`
3. Uncomment the `fonts:` block in `pubspec.yaml`, which is already written and commented out:

```yaml
flutter:
  fonts:
    - family: NotoSansTelugu
      fonts:
        - asset: assets/fonts/NotoSansTelugu-Regular.ttf
        - asset: assets/fonts/NotoSansTelugu-Medium.ttf
          weight: 500
        - asset: assets/fonts/NotoSansTelugu-Bold.ttf
          weight: 700
```

4. Then set `fontFamily: 'NotoSansTelugu'` in the theme **only for the Telugu locale** — a Latin
   display face for English is a separate decision (see `docs/LAUNCH-CHECKLIST.md` §C2).
5. Verify on a real device in both languages before you believe it. Emulators lie about fallback.

> Licence: OFL 1.1 requires the licence text to ship with the font. Copy
> `OFL.txt` into `assets/fonts/` and mention it in the About screen if the lawyer asks.

### C2. Launcher icon and splash

Files needed in `assets/icon/`:

| File | Size | Notes |
|---|---|---|
| `app_icon.png` | 1024×1024 | No alpha, no rounded corners (Play rejects transparency) |
| `app_icon_foreground.png` | 432×432 | Artwork inside the middle 66%; the outer ring is cropped by OEM masks |
| `splash_logo.png` | 768×768 | Transparent PNG |

Then run the two generators documented in `docs/RELEASE-BUILD.md` §5:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

**Do not run them before the files exist** — the default Flutter icon is honest; a half-rendered
one is not.

### C3. Two listings, two identities

The flavors need different icons and names or they will look like the same app:

| Flavor | Name | Package | Icon |
|---|---|---|---|
| school | MindRace | `in.mindrace.app` | the school mark |
| goals | MindRace Goals | `in.mindrace.goals` | the same mark + "Goals" |

`flutter_launcher_icons` supports per-flavor config through
`flutter_launcher_icons-<flavor>.yaml`. Create two files rather than one shared config.

---

## Phase D — content and copy (2–4 weeks of calendar time, the long pole)

### D1. Fill the five `[PLACEHOLDER]`s in `hosting/`

These are the literal blockers for a public privacy policy. Search for `[`:

```bash
grep -n "\[" hosting/privacy.html hosting/delete.html
```

| File | Line | Replace with |
|---|---|---|
| `hosting/privacy.html` | 18 | `[LEGAL ENTITY NAME], [REGISTERED ADDRESS]` → the registered name and address |
| `hosting/privacy.html` | 20 | `[GRIEVANCE PHONE]` → a working number (DPDP requires a contactable officer) |
| `hosting/delete.html` | 90 | `[GRIEVANCE PHONE]` |
| `hosting/delete.html` | 91 | `[LEGAL ENTITY NAME], [REGISTERED ADDRESS]` |
| `hosting/privacy.html` | 14 | `<!--[[DATE]]-->28 November 2026` → the real publication date |

The email addresses are already right (`support@mindrace.in`, `grievance@mindrace.in`) and match
`AppConfig`. **A policy with a placeholder in it is a false statement to a regulator**, so this is
a hard gate, not a nice-to-have.

Also confirm the two addresses actually receive mail before publishing them.

### D2. Host them

```bash
firebase deploy --only hosting
```

`hosting/` already contains `index.html`, `privacy.html`, `delete.html`, `style.css`.
Play Console requires **both** a privacy policy URL and a data-deletion URL; use
`https://<project>.web.app/privacy.html` and `.../delete.html`.

Then put the same URLs into `AppConfig` so the in-app Privacy screen links to the published page
instead of paraphrasing it — two copies of a policy drift apart within a month.

### D3. Verify the rules before prod

```bash
cd test/rules && npm install
firebase emulators:exec --only firestore --project mindrace-test "npm test"
```

53 cases. If one fails, **read the rule before the test**: the rules are what protect the data.

### D4. Content review — the honest estimate

The bank is 524 items, all `reviewStatus: draft`, and **draft content is hidden in the app**
(`tool/check_goal_pack.py` enforces this; `build_content.py` currently reports
`2 pack(s) · 0 reviewed · 524 draft`). Nothing ships to a child until a human marks it.

| Task | Volume | Rate | Time |
|---|---|---|---|
| Arithmetic answers + distractors | 484 questions | 45 s each | **~6 hours** |
| GK facts, each needing a dated source | ~40 questions | 3 min each | **~2 hours** |
| Telugu review of question text | 524 items | 30 s each | **~4.5 hours** |
| Telugu review of 435 ARB keys | 435 strings | 20 s each | **~2.5 hours** |
| Lessons + rubrics read for correctness | 2 packs | — | **~3 hours** |
| **Total, one reviewer** | | | **~18 hours ≈ 3 working days** |

Rules for the reviewer:

1. **Verify the answer by doing the arithmetic**, not by reading it. The bank was machine-generated
   and machine-checked for *shape* (4 distinct options, index in range) — never for *correctness*.
2. A GK fact with no citable source does not get marked reviewed; it gets deleted.
3. Mark `reviewStatus: "reviewed"` **only** after the above. A false "reviewed" flag ships an unread
   question to a nine-year-old.

```bash
python3 tool/build_content.py            # regenerate
python3 tool/check_goal_pack.py          # must stay clean
python3 test/goal_pack_validator_test.py # 34 problems caught, 2 packs clean
```

### D5. Telugu review is a separate, non-delegable pass

Machine-written Telugu in this repo is a **literal translation**, not idiomatic Telugu. It reads as
translated on purpose — a Telugu-medium teacher will wince at some of it. Budget the 7 hours above
and expect real rewrites, especially:

* the coach lines on the track screen (they are written to be gentle, which is hard to translate
  without sounding patronising),
* the two honest-limit sentences in `/me/help` (no AI grading, no guaranteed result),
* error messages — a bad error string is the most-read text in any app.

**Never mark draft content as reviewed on the agent's behalf.** That is the one instruction in this
repo that has no exception.

---

## Phase E — Play Console (1 day of work + 3–7 days review, [you])

### E1. Account and the 12-tester rule

1. Play Console → create a developer account ($25 one-off). Individual accounts created after
   13 Nov 2023 must run a **closed test with at least 12 testers for 14 continuous days** before
   applying for production. Budget that calendar time; it is the most common launch surprise.
2. Choose **"Designed for Families"** if you intend to list to children — it triggers stricter
   content and ad rules, and this app has no ads, which makes it easier. Read the policy before
   you tick it, because unticking later requires a new package.

### E2. Listing content

| Field | What to use |
|---|---|
| App name (school) | MindRace — 30 chars max, no "best"/"free" |
| Short description | 80 chars; say what it *is*, not what it promises |
| Full description | 4000 chars; **no** score-improvement claims, no "guaranteed" |
| Screenshots | 2–8 per type; phone portrait is mandatory. Take them on a real device in **both** languages |
| Feature graphic | 1024×500, no text smaller than ~40 px |
| Category | Education |
| Content rating | Complete the IARC questionnaire honestly; this app has no ads and no user-generated content |

**Forbidden by policy and by this repo's own rules:** claims of guaranteed marks, AI grading, or
"your child will top the class". `docs/05-compliance-and-safety.md` lists the exact wording that
was removed; do not reintroduce it in store copy.

### E3. Data Safety form — answer from `docs/05-compliance-and-safety.md`

The answers must match `privacy.html` **exactly**, or the listing is rejected:

* Collected: name (nickname), email, app activity (progress), device identifiers (if Crashlytics
  is later added).
* **Not** collected: location, contacts, photos, files, SMS.
* Encrypted in transit: yes.
* Deletion: yes, requestable in-app (Settings → Delete account) *and* via URL.
* Data shared with third parties: Firebase/Google as a processor — declare it.

### E4. Two apps or one?

Ship **`school` first**. The `goals` flavor depends on:
* reviewed exam-pack content (Phase D4),
* the `ssc_gd` shared-bank loader merge (`docs/GAP-LIST.md` row 15),
* a lawyer's read on exam-prep claims.

Two listings double the review surface and the Data Safety work. Get one through first.

---

## Phase F — lawyer, before you take money or children's data (parallel, 1–2 weeks)

Give counsel these five specific questions rather than the whole repo:

1. **Data Fiduciary obligations under DPDP 2023 + the 2025 Rules** — is a parent's consent on
   behalf of a minor sufficient, and does the `consentVersion` + timestamp record in
   `parents/{uid}` satisfy the verifiable-consent requirement?
2. **Age gate.** `selfServeLearnerEnabled` is `false` and the app is parent-managed. Is the
   current 18+ declaration wording (`adult-declaration-v1`) adequate when you turn it on, and does
   the "declared, then immutable" record satisfy the requirement?
3. **Children's data.** Under-18 data is processed on parental consent, no behavioural ads, no
   profiling. Is the published `privacy.html` (once the placeholders are filled) sufficient, and
   does it need a separate children's notice?
4. **Cross-border transfer.** Firestore in `asia-south1` with Google sub-processors in the US — does
   this need an explicit disclosure beyond the current policy line?
5. **Exam-prep claim.** `docs/V2-JOURNEYS.md` says "practice-readiness", never "readiness to pass".
   Is that distinction stated strongly enough in the app and store copy to avoid an
   unfair-trade-practice allegation?

Also ask whether a **grievance officer's phone number** must be published (the placeholder in
`privacy.html`) or whether an email alone satisfies the rule.

---

## Phase G — beta (2 weeks)

### G1. Who

12 testers is a Play requirement, but 12 is not enough to learn anything. Recruit **25–30**, in
three groups:

* 8–10 parents with a child in classes 6–8 (the core case),
* 5 teachers who will read the Telugu,
* 5 parents who will *not* open it twice — the dropout case is the most informative.

### G2. What to measure

Do not ask "do you like it". Watch:

* **Day-2 and day-7 return rate** — the streak is the product; a one-day app is a failed app.
* How many finish all three habits on any given day.
* How many taps it takes to reach the first completed lap (a parent gives up before the third).
* Every place a child asks an adult what a word means.

### G3. Crash and error visibility

Before the beta, decide on Crashlytics. It is **not** in `pubspec.yaml` today (adding it is a
Data Safety change §E3, so decide before you fill that form). Without it, a beta crash report is
"it closed" — nearly useless.

### G4. Gates for leaving beta

- [ ] `flutter analyze` clean
- [ ] 455 Dart cases green, in two timezones
- [ ] 53 rules cases green
- [ ] All 524 items either `reviewed` or hidden
- [ ] Telugu reviewed by a native speaker (signed off, dated)
- [ ] Placeholders filled, both policies hosted and reachable
- [ ] Zero P0 crash in 7 days across 25 testers
- [ ] Day-7 return rate measured and understood (any number is fine; not knowing is not)

---

## The short version

| # | Task | Who | Time | Blocks |
|---|---|---|---|---|
| 1 | `flutter create` + build settings + colors | dev | ½ day | everything |
| 2 | Firebase project in `asia-south1` (permanent!) | you | 2 h | everything |
| 3 | `flutterfire configure` + rules deploy | dev | 2 h | running the app |
| 4 | First `flutter analyze` + 455 tests | dev | 1–2 days | release build |
| 5 | Telugu font + icon + splash | you | ½ day | store listing |
| 6 | 5 placeholders + host policies | you | 2 h | Play submission |
| 7 | Content review (524 items) | teacher | **18 h** | shipping content |
| 8 | Telugu review (435 keys + 524 items) | teacher | **7 h** | shipping at all |
| 9 | Lawyer: 5 questions | lawyer | 1–2 wks | taking money |
| 10 | Play Console + 12 testers × 14 days | you | **2+ wks** | public launch |
| 11 | Beta with 25 testers | you | 2 wks | knowing anything |

Steps 7, 8, 9, 10 run in parallel with different people. That is why the total is ~3–4 days of
*your* focused time but 6–10 weeks on the calendar.
