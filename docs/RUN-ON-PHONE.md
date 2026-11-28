# Run MindRace on your own phone (Windows, first time)

Written for someone who has **never** built an Android app. Every command is copy-paste.
Total time: **45–60 minutes**, most of it downloads. Everything here fits in the
**free Firebase Spark plan** — no card, no billing.

> You will not lose any code. The only thing `flutter create` may touch is
> `lib/main.dart` (3 lines); we copy it first and check `git status` at the end.

---

## 0. What you need

| Thing | Check | If missing |
|---|---|---|
| Windows 10/11, 8 GB RAM, 10 GB free disk | — | Android Studio needs the space |
| An Android phone, Android 8+ | Settings → About phone | An emulator also works but is slow |
| A Google account | — | Used for Firebase, free |
| Git | `git --version` | https://git-scm.com/download/win |
| Flutter 3.38.x | `flutter --version` | see step 1 |

---

## 1. Flutter + Android SDK (once)

1. Download **Flutter 3.38.9** (stable) zip: https://docs.flutter.dev/get-started/install/windows
2. Extract to `C:\src\flutter` — **not** `C:\Program Files` (space in path breaks Gradle).
3. Add to PATH: Win key → "environment variables" → *User variables* → `Path` → New →
   `C:\src\flutter\bin`. Close and reopen PowerShell.
4. Install **Android Studio** (free) → open it once → it downloads the SDK.
5. Accept licences:

```powershell
flutter doctor --android-licenses      # press y for every prompt
flutter doctor -v
```

`flutter doctor` must show ✅ Flutter, ✅ Android toolchain, ✅ Android Studio.
⚠️ is fine for Chrome/Visual Studio/iOS — we do not build for them.

`Java` comes bundled with Android Studio; you do **not** install it separately.

---

## 2. Get the code

```powershell
cd C:\dev
git clone https://github.com/venkatasai7032/mindrace.git
cd mindrace
```

Quick check that nothing is broken before you touch Firebase:

```powershell
flutter pub get
flutter test          # 243 tests, all green
python tool\check_project.py   # needs Python 3; "All static checks passed"
```

---

## 3. Create the Android folder (without touching `lib/`)

The repo intentionally does not contain `android/` (it holds no logic we want in git).

```powershell
copy lib\main.dart C:\dev\main.dart.bak
flutter create . --org in.mindrace --project-name mindrace --platforms=android
git status
```

What you should see: a new `android/` folder and **nothing else changed**.
If `lib/main.dart` appears in `git status`, put it back:

```powershell
git checkout -- lib/main.dart
```

The `--org in.mindrace` matters: it sets the app id to `in.mindrace.mindrace`.
If you skip it you get `com.example.mindrace`, which Google Play rejects later.

---

## 4. Firebase project (free)

1. https://console.firebase.google.com → **Add project** → name `mindrace-prod` (or `mindrace-dev`).
2. **Turn Google Analytics OFF.** You cannot change this later, and this app's
   analytics are its own event contract (`lib/core/analytics/`), not GA.
3. Wait for the project, then open it and do **three** things:

| Service | Where | Setting |
|---|---|---|
| **Authentication** | Build → Authentication → Get started | Sign-in method → **Email/Password** → Enable |
| **Firestore** | Build → Firestore Database → Create database | Location **asia-south1 (Mumbai)** ← *not changeable later* · Mode: **Production** |
| **App Check** (optional now) | Build → App Check | Leave off; the app logs "App Check not activated (continuing)" and works |

Why Mumbai: your users are in AP/TS, and keeping the data in India is part of the
privacy promise (`docs/PRIVACY-POLICY.md` §8).

### Connect the app to this project

```powershell
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android
```

Pick the project you just made (arrow keys). This writes:

* `android/app/google-services.json` — **required**, gitignored
* `lib/firebase_options.dart` — written but unused (we use `google-services.json`), gitignored

Confirm they are ignored (this must print nothing):

```powershell
git status --short | Select-String "google-services|firebase_options"
```

⚠️ If either file shows up in `git status`, stop and fix `.gitignore` before continuing —
those files identify your project and are not for public repos.

### Upload the security rules (this is the important one)

```powershell
npm install -g firebase-tools      # needs Node.js; or: winget install OpenJS.NodeJS.LTS
firebase login                     # browser opens, sign in
firebase use --add                 # pick your project, alias it "default"
firebase deploy --only firestore:rules,firestore:indexes
```

Expected output: `✔ Deploy complete!` and a ruleset name in the console
(Firestore → Rules → the timestamp should be "now").

Without this step the app connects but **every write is denied** — the rules are
what make the game fair.

---

## 5. USB debugging on the phone

1. Settings → About phone → tap **Build number** 7 times → "You are now a developer".
2. Settings → System → Developer options → enable **USB debugging**.
3. Plug the phone in. In the notification shade choose **File transfer / MTP**
   (not "Charging only").
4. On the phone: "Allow USB debugging?" → **Allow** (tick "Always allow").
5. Check:

```powershell
flutter devices
```

You should see something like `SM-A125F (mobile) • R58N... • android-arm64 • Android 12`.

If nothing appears: try another cable (many charge-only cables exist), then
`adb kill-server` + `adb devices` (adb lives in
`%LOCALAPPDATA%\Android\Sdk\platform-tools`).

---

## 6. Run it

```powershell
flutter run
```

First build takes 5–10 minutes (Gradle downloads). Later builds ~30 s.

What you should see: welcome screen → language → "Are you a parent?" → sign up with
a real email you can open → consent → add a child → PIN → the Lap screen.

**Use a real email** for the parent account: Firebase sends a verification link,
and a child profile cannot be created before consent is stored.

### Prove the rules are live (2 minutes)

In the Firebase console → Firestore → `parents/{your uid}/children/{childId}`:
tick a task in the app, then reload the document. `laps/{childId}_{today}` should
appear with `xpEarned` equal to the sum of `pointEvents` rows. If no documents
appear at all, step 4's `firebase deploy` did not run against this project.

---

## 7. Common errors → the actual fix

| Message | Cause | Fix |
|---|---|---|
| `No Firebase App '[DEFAULT]' has been created` | `google-services.json` missing | re-run `flutterfire configure --platforms=android` |
| `[cloud_firestore/permission-denied]` | rules not deployed, or the user is signed out | `firebase deploy --only firestore:rules`; sign out and in |
| `Could not determine the dependencies of task ':app:processDebugGoogleServices'` | no `google-services.json`, or wrong app id | check `android/app/build.gradle` `applicationId` is `in.mindrace.mindrace` |
| `cmdline-tools component is missing` | SDK half-installed | Android Studio → SDK Manager → SDK Tools → *Android SDK Command-line Tools* → Apply |
| `Unsupported class file major version` / Java errors | wrong JDK picked up | Android Studio → Settings → Build Tools → Gradle → **Gradle JDK = Embedded JDK 17/21**; then `flutter config --jdk-dir "<Android Studio>\jbr"` |
| Gradle `OutOfMemoryError` | default heap too small | add `org.gradle.jvmargs=-Xmx2048m` to `android/gradle.properties` |
| Build hangs at "Running Gradle task 'assembleDebug'" (first run) | normal download | wait; check `flutter doctor -v` in another window |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | old copy with a different signature | uninstall the app from the phone, run again |
| Phone shows "Waiting for debugger" | stale app | `flutter clean` then `flutter run` |
| `Waiting for another flutter command to release the startup lock` | two terminals | close the other one, or delete `C:\src\flutter\bin\cache\lockfile` |
| App opens, then "MindRace could not start" | bootstrap error screen (by design) | it lists the three causes: internet, `google-services.json`, project id |
| Telugu shows as boxes (▯▯▯) | font not bundled yet | `docs/PHASE1-SETUP.md` §fonts — add Noto Sans Telugu to `pubspec.yaml` |

---

## 8. Free Spark plan: what it does and does not allow

| Works on Spark (free) | Needs Blaze (paid, card required) |
|---|---|
| Firestore reads/writes — **50k reads, 20k writes, 1 GB/day** | Cloud Functions (Phases 7b — server grading, leaderboard, FCM push) |
| Firebase Auth (email/password) — unlimited for email | Cloud Storage (we store nothing there) |
| Hosting — 10 GB/month (the `/privacy` and `/delete` pages) | App Check enforcement at scale, BigQuery export |
| Firestore rules + indexes | Scheduled backups |

Daily maths for a beta: a family does ~50 writes and ~400 reads a day (one lap +
quiz + games + revision). **20k writes/day ≈ 400 families, 50k reads/day ≈ 120
families.** That is plenty for a closed test; launch-day traffic needs Blaze
(pay-as-you-go, still a few dollars a month at 1k families).

Free-plan reality check: Firestore's free quota is **per project per day**, and it
resets at midnight Pacific time. If you hit it during testing, the app shows
"network error" for the rest of the day — that is the quota, not a bug.

---

## 9. Before you show it to a parent

- [ ] `flutter test` green on your machine
- [ ] Rules deployed (step 4) — the app works, and the console shows new documents
- [ ] Delete-account flow works: Settings → Delete account → PIN → the console shows `parents/{uid}` gone
- [ ] At least one real lap end-to-end: 3 tasks + quiz + a game
- [ ] Telugu strings render (toggle language in Settings)

Next: `docs/PHASE1-SETUP.md` for fonts and signing, `docs/PHASE9-RELEASE.md` for the
Play upload.
