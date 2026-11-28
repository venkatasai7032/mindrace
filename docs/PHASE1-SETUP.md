# Phase 1 — Setup, Run & Verify

**Goal:** a real Android app shell that a parent can walk through end-to-end:
welcome → adult check → DPDP consent → parent PIN → add child → Track, with the
5-tab navigation, brand theme, Telugu/English UI, Firestore writes and security
rules all working against a live Firebase project.

**Time:** ~3–4 hours of setup + 30 min of testing (mostly waiting for Gradle).

**What is already in the repo:** all Dart code, ARB translations, theme tokens,
security rules, tests, and a static checker. What is **not** in the repo (because
it contains secrets or is machine-specific): `android/` platform folder,
`google-services.json`, your Firebase project itself.

---

## 0. Prerequisites (install once)

| Tool | Version | Why |
|---|---|---|
| Flutter SDK | **3.27 or newer** (Dart ≥ 3.6) | `flutter --version` — `Color.withValues()` needs 3.27+ |
| Android Studio | latest | SDK 35 + a phone emulator |
| JDK | 17 | Android Gradle Plugin 8.x requires it |
| Node.js + Firebase CLI | Node 20+ | `npm i -g firebase-tools` |
| A real Android phone | Android 8+ | the emulator lies about performance |

Check:

```bash
flutter doctor -v      # Android toolchain must be ✅
java -version          # must say 17
firebase --version
```

---

## 1. Create the platform folder (without destroying `lib/`)

`flutter create` in this repo would overwrite `lib/main.dart`, so create the
scaffold next to it and copy only the platform folders:

```bash
cd /path/to            # the folder that CONTAINS mindrace/
flutter create --org in.mindrace --project-name mindrace \
               --platforms=android mindrace_scaffold
cp -r mindrace_scaffold/android mindrace/
rm -rf mindrace_scaffold
cd mindrace
```

You should now have `android/` and still have our `lib/`, `test/`, `pubspec.yaml`.

---

## 2. Patch the Android config

### 2.1 `android/settings.gradle.kts` — add the Google services plugin

```kotlin
plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.7.0" apply false
    id("org.jetbrains.kotlin.android") version "2.1.0" apply false
    // ADD THIS LINE
    id("com.google.gms.google-services") version "4.4.2" apply false
}
```

### 2.2 `android/app/build.gradle.kts`

Replace the `android { ... }` block's important lines and add the plugin:

```kotlin
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")   // ADD
}

android {
    namespace = "in.mindrace.app"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "in.mindrace.app"   // MUST match google-services.json
        minSdk = 26                          // Android 8.0 — our device floor (D13)
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"
    }

    buildTypes {
        release {
            // Phase 9 replaces this with a real keystore. Never commit keys.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}
```

> Why `minSdk 26`: Firebase Auth/Firestore and `flutter_secure_storage`'s
> encrypted prefs need modern APIs, and 95%+ of our target devices are 8.0+.
> Going lower costs you testing time you don't have.

### 2.3 `android/app/src/main/AndroidManifest.xml`

Inside `<manifest>`, **replace/insert** these permissions (and deliberately do
not add `AD_ID`):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<!-- No ACCESS_FINE_LOCATION, no READ_CONTACTS, no com.google.android.gms.permission.AD_ID -->
```

And set a proper app label:

```xml
<application
    android:label="MindRace"
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher">
```

> **Check after building:** `flutter build apk --debug` then
> `./gradlew :app:dependencies | grep play-services-ads` should show nothing yet,
> and the merged manifest must not contain `AD_ID` (Play Families requirement).

---

## 3. Create and wire the Firebase project

1. **console.firebase.google.com → Add project** → name `mindrace-dev`.
   (Create `mindrace-prod` only when you're ready for the closed beta.)
2. **Add app → Android**, package name **`in.mindrace.app`** (exactly).
   Download `google-services.json` → put it in `android/app/`.
   *This file is gitignored on purpose.*
3. **Authentication → Sign-in method → Email/Password → Enable.**
   Leave "Email link (passwordless)" off for now.
4. **Firestore Database → Create database → location `asia-south1` (Mumbai)**,
   start in **production mode**.
   ⚠️ The location can never be changed. `asia-south1` is ~30 ms from India vs
   ~200 ms for the US default — this is a quiz app, latency is UX.
5. **Project settings → Your apps → SHA-1**: add your debug SHA-1 (needed later
   for Play Integrity / App Check; harmless now):

   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore \
     -alias androiddebugkey -storepass android -keypass android | grep SHA1
   ```

### Deploy the security rules

```bash
firebase login
cp .firebaserc.example .firebaserc     # then edit the project id if needed
firebase use mindrace-dev
firebase deploy --only firestore:rules
```

You should see `✔ firestore: released rules firestore.rules to cloud.firestore`.
If you skip this step, every write from the app fails with `permission-denied`
(Firestore's default rules deny everything).

---

## 4. Run it

```bash
flutter pub get                  # also generates lib/l10n/generated/*
flutter analyze
flutter test
python3 tool/check_project.py    # our SDK-free sanity checker
flutter run -d <your-device-id>
```

`flutter devices` lists the ids. On the first run, Gradle downloads a lot; a
5–10 minute first build is normal.

### The walkthrough to test (do it in this order)

| # | Action | Expected |
|---|---|---|
| 1 | Launch | Splash → Welcome. Tap **తెలుగు** → whole UI switches to Telugu instantly. |
| 2 | Get started → "I'm a student" | Bottom sheet: "ask your parent" — not a dead end. |
| 3 | Parent → Create account (use a real inbox you can open) | Verification email arrives. |
| 4 | Adult check: name + birth year | Try `2015` first → "must be 18 or older" blocks it. Then `1988`. |
| 5 | Consent screen | Notice in Telugu; core box unticked; button shows "tick the first box". Tick core + optional leaderboard → continue. |
| 6 | Set PIN | Mismatched PINs are rejected; `1234` twice saves. |
| 7 | How it works → Add child | Nickname `SpeedyPuli42`, Class 7, Telugu, pick an avatar. |
| 8 | Track | Greeting with nickname, Rookie level, 0 XP, streak 0, lap 0/3, start button disabled with a "Phase 2" chip. |
| 9 | Me → Settings | Language, change PIN, About (version + consent version). |
| 10 | Me → Privacy & data | PIN gate → privacy + terms summary in Telugu/English, grievance email. |
| 11 | Kill and reopen the app | Straight back to Track (session + consent persisted). |
| 12 | Sign out (parent gate) | Back to Welcome. Sign in again → Track, same racer. |

### Verify in the Firebase console

| Collection | What to look for |
|---|---|
| `parents/{uid}` | `displayName`, `birthYear`, `consentVersion` = `2026-11-28`, `consentAt`, `consentId`, `pinSet: true`, `childIds: [1 id]` |
| `consents/{id}` | `accepted.core: true`, `noticeLanguage: "te"`, `withdrawnAt: null`, `acceptedAt` |
| `parents/{uid}/children/{id}` | `xp: 0`, `coins: 0`, `level: 1`, nickname, class 7, medium `te` |

If `consents/*` is written but `parents/*` is not (or vice versa), the batch
failed — that's the atomicity working. Read the error code.

---

## 5. Where the code lives

```
lib/
├── main.dart                     # entry point (3 lines)
├── app/
│   ├── bootstrap.dart            # Firebase init + App Check + error screen
│   ├── app.dart                  # MaterialApp.router, locale, theme
│   ├── router.dart               # ALL routes + the pure onboarding gate
│   └── theme/                    # colours, type, spacing, ThemeData
├── core/
│   ├── config/app_config.dart    # app name, consent version, economy numbers
│   ├── constants/                # avatars, legal summaries
│   ├── errors/app_failure.dart    # Firebase errors → 8 kinds the UI can localise
│   ├── providers/                # auth / firestore / prefs / repositories
│   ├── services/                 # prefs + secure PIN store
│   ├── utils/                    # validators, PIN hashing, error→text
│   └── widgets/                  # button, card, field, avatar, banners
├── features/
│   ├── auth/{domain,data,presentation}   # models, repositories, session, PIN gate
│   ├── onboarding/presentation/          # 8 onboarding screens
│   ├── shell/presentation/               # 5-tab navigation
│   ├── track/ learn/ quiz/ games/        # tabs (Track real, rest labelled)
│   ├── profile/presentation/             # Me, Settings, Privacy
│   └── settings/locale_provider.dart
└── l10n/ app_en.arb, app_te.arb          # 165 strings, both languages
```

**Architecture choices (and why):**

| Choice | Why this, not the alternative |
|---|---|
| **Riverpod** | Compile-time-safe DI, `StreamProvider` fits Firestore, trivially overridable in tests. Bloc's event classes would be pure ceremony for screens this simple. |
| **go_router** | Declarative, one redirect function owns the whole onboarding gate, and deep links (notifications in Phase 5) map 1:1 to routes. |
| **Parent account owns children** | 1 auth user per family, no child PII in Auth, rules authorise by path = zero extra reads. |
| **No `Ref` in actions/repositories** | They take plain constructor deps, so they're unit-testable and survive Riverpod upgrades. |
| **Rules validate defaults** | A client literally cannot create a child with `xp: 500`. Anti-cheat starts at the schema. |
| **`computeRedirect` is a pure function** | The riskiest logic in the app is unit-tested without Firebase (`test/router_redirect_test.dart`). |

---

## 6. Fonts (15 minutes, do before the beta build)

The theme currently uses the platform font so the app runs with zero assets.
To match the brand guide:

1. Download from Google Fonts: **Baloo Tammudu 2** (700, 800), **Inter** (400,
   600), **Noto Sans Telugu** (400, 600).
2. Put the `.ttf` files in `assets/fonts/`.
3. Uncomment the `fonts:` block at the bottom of `pubspec.yaml`.
4. Add to `AppTypography.textTheme()` in `lib/app/theme/app_typography.dart`:

   ```dart
   fontFamily: 'Inter',
   fontFamilyFallback: const <String>['NotoSansTelugu'],
   ```

   and for display styles `fontFamily: 'BalooTammudu2'`.
5. Check the size: `flutter build apk --analyze-size` — fonts should add < 700 KB.

---

## 7. Phase 1 acceptance checklist (definition of done)

- [ ] `flutter analyze` → **0 errors** (warnings about deprecated APIs are OK)
- [ ] `flutter test` → all green (5 files: validators, pin, levels, redirects, button)
- [ ] `python3 tool/check_project.py` → ✅
- [ ] The 12-step walkthrough above works on a **real phone**
- [ ] Language toggle switches all screens including the consent notice
- [ ] Killing the app mid-onboarding resumes at the right step (not the start)
- [ ] `google-services.json` and `.firebaserc` are **not** in `git status`
- [ ] Second sign-up with the same email shows a friendly error, not a crash
- [ ] Airplane mode: splash shows the network error + retry (not an endless spinner)

---

## 8. Common errors and the actual fix

| Error | Cause | Fix |
|---|---|---|
| `No matching client found for package name 'in.mindrace.app'` | `applicationId` ≠ the package you registered in Firebase | Download `google-services.json` again after checking the package name exactly |
| `File google-services.json is missing` | Not copied into `android/app/` | Copy it there (not `android/`) |
| `permission-denied` on the parent document | Rules not deployed, or birth year fails the 18+ check, or `createdAt` wasn't a server timestamp | `firebase deploy --only firestore:rules`; check the year you typed; check `FieldValue.serverTimestamp()` |
| `permission-denied` on the child document | Missing `xp: 0` / `coins: 0` / `level: 1`, or `classLevel` outside 6–10 | Use `ChildRepository.createChild` — don't hand-write the map |
| Endless spinner on splash | Firebase init failed silently, or no internet on first run | Check `flutter logs`; the app should show the bootstrap error screen |
| `MissingPluginException` after adding a plugin | Hot reload can't register new native plugins | Full stop + `flutter run` again |
| `Execution failed for task ':app:checkDebugAarMetadata'` / minSdk conflict | A dependency wants 23+ and the app says lower | Keep `minSdk = 26` in `android/app/build.gradle.kts` |
| `Program type already present: com.google.android.gms...` | Two Firebase/GMS versions | `flutter clean && flutter pub get`; don't add `firebase_core` manually to Gradle |
| `Duplicate app` on startup | `Firebase.initializeApp()` called twice (e.g. hot restart on old code) | We call it once in `bootstrap()`; if it persists, `flutter clean` |
| `BadPaddingException` / secure storage crash | Keystore invalidated (device restore / app data change) | Uninstall and reinstall; the PIN is meant to be re-set |
| `RenderFlex overflowed by N pixels` at large text | 200% text scale + a tight Row | Known: report the screen, we fix with `Flexible`. Not a blocker for Phase 1 |
| `l10n/generated/app_localizations.dart` not found | `flutter pub get` (which runs gen-l10n) hasn't run | `flutter pub get` then `flutter gen-l10n` |
| `No @@locale found` in an ARB | You edited an ARB and removed the first key | Restore `"@@locale": "en"` / `"te"` |
| App Check warning in logcat | Debug provider is active | Expected in debug. Release uses Play Integrity (Phase 7) |
| `firebase: command not found` | CLI not installed | `npm i -g firebase-tools`, then reopen the terminal |

---

## 9. Deliberately NOT built in Phase 1 (so nobody calls it a bug)

| Not there | Arrives in |
|---|---|
| Daily tasks, lap completion, points/streaks | Phase 2 (with Cloud Functions) |
| Quiz ladder | Phase 3 |
| Games | Phase 4 |
| Learn / flashcards | Phase 5 |
| Badges, leaderboard, Grand Race, parent report | Phase 6 |
| Export / delete account buttons, withdraw-consent button | Phase 9 (need the deletion pipeline + legal text) |
| Ads, Play Billing | Phase 11 |
| Dark theme | P2, after launch |

The Learn / Race / Play tabs show a labelled "Phase N" card **on purpose** — a
fake button that does nothing is worse than an honest label.

---

## 10. What Phase 2 needs from you

1. **Blaze plan** on the Firebase project (Cloud Functions — the points engine
   must run on the server; Spark cannot deploy functions).
2. `firebase init functions` with **Node 20**, region **asia-south1** (not the
   default us-central1, or every points call pays 200 ms).
3. Confirm the day-boundary rule (04:00 IST) and the earn table in
   `docs/00-product-spec.md` §7.1 — those numbers become code.
4. 6–10 real daily tasks in Telugu + English (I'll give the JSON schema and 30
   starter tasks; you approve the wording with a teacher).
