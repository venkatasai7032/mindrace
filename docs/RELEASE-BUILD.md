# RELEASE-BUILD — signing, minSdk, permissions, icons, reminders

`android/` is **not in git** (it is generated per machine by `flutter create .`). This page
is the checklist to run once on the release machine, plus the one piece of wiring that is
deliberately unfinished and why.

## 1. Flutter create + project basics

```bash
flutter create --platforms=android --org in.mindrace --project-name mindrace .
```

Then in `android/app/build.gradle` (`build.gradle.kts` on newer templates):

| Setting | Kids build | Goals build | Why |
|---|---|---|---|
| `applicationId` | `in.mindrace.app` | `in.mindrace.goals` | two listings, two packages (docs/V2-FLAVORS.md) |
| `minSdkVersion` | **23** | 23 | `flutter_secure_storage` needs 23; API 23 covers >98% of Indian devices in this band |
| `targetSdkVersion` | 34 | 34 | Play requirement; Android 14 behaviour changes reviewed |
| `compileSdkVersion` | 34 | 34 | matches Firebase BoM used by `firebase_core ^3.4.0` |
| `multiDexEnabled` | true | true | Firebase + Play Billing exceed the 64k method limit |

`productFlavors` block: see `docs/V2-FLAVORS.md` §3 — copy it verbatim, it is already written
for this codebase.

## 2. Signing

Never commit a keystore or a password. Use `key.properties`, which must be git-ignored
(check `android/.gitignore` after `flutter create`; add `key.properties` and `*.jks` if absent).

```properties
# android/key.properties  (NOT in git)
storePassword=...
keyPassword=...
keyAlias=mindrace-release
storeFile=/absolute/path/to/mindrace-release.jks
```

```bash
keytool -genkey -v -keystore mindrace-release.jks -keyalg RSA \
        -keysize 2048 -validity 10000 -alias mindrace-release
```

Losing this keystore means losing the ability to update the listing. Back it up outside the
repo **and** outside the CI account, and enable Play App Signing so Google holds the real key.

```bash
flutter build appbundle --release \
  --dart-define=APP_FLAVOR=school \
  --dart-define=CONTENT_BASE_URL=https://content.mindrace.in
```

## 3. Permissions (keep the list this short — Families policy)

`android/app/src/main/AndroidManifest.xml` should contain exactly:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<!-- Android 13+: local reminders need this, and only if reminders are shipped on -->
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

Do **not** add: `READ_EXTERNAL_STORAGE`, `ACCESS_FINE_LOCATION`, `READ_PHONE_STATE`,
`QUERY_ALL_PACKAGES`, `RECEIVE_BOOT_COMPLETED` unless a shipped feature needs it. Each one is a
Data Safety answer and a Families review question. Play Billing needs no manifest permission.

## 4. Local reminders — the wiring that is NOT done

`AppConfig.remindersEnabled` is **false** and `NoopReminderScheduler` is the default. What ships
today is the part that can be tested without an OS: `lib/features/reminders/domain/reminder_plan.dart`
computes the next 07:30 / 20:30 **IST** instant as a UTC `DateTime`, with 15 unit tests, and
`ReminderController` refuses to show "on" when the platform refuses.

To finish it on a machine with a Flutter SDK:

1. `flutter pub add flutter_local_notifications timezone`
2. `android/app/src/main/AndroidManifest.xml`: add `POST_NOTIFICATIONS` (§3).
3. Implement `ReminderScheduler` once:

```dart
class LocalNotificationsScheduler implements ReminderScheduler {
  LocalNotificationsScheduler(this._plugin);
  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<bool> schedule(ReminderSlot slot) async {
    // zonedSchedule needs a TZDateTime; the slot is UTC, so convert with the
    // tz database, never with DateTime.toLocal().
    final bool? ok = await _plugin.zonedSchedule(
      slot.id, 'MindRace', _copyFor(slot.kind),
      tz.TZDateTime.from(slot.atUtc, tz.UTC),
      const NotificationDetails(android: AndroidNotificationDetails('daily', 'Daily nudge')),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: null,
    );
    return ok ?? false;
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
```

4. Swap the provider body: `Provider<ReminderScheduler>((ref) => LocalNotificationsScheduler(...))`.
5. Flip `AppConfig.remindersEnabled = true` **and** add a test that flips it back — the switch is
   the only thing between a user and an unexpected notification.
6. On Android 13+, request `POST_NOTIFICATIONS` from the Settings row (not at first launch), and
   keep the current behaviour when it is denied: the toggle stays off and the snackbar explains.

Do not use `AndroidScheduleMode.exactAllowWhileIdle`: exact alarms need a special permission on
Android 12+ and Play asks why. A 07:30 nudge can be inexact by a few minutes.

## 5. Launcher icon and splash

The founder supplies the artwork; the config ships ready.

`pubspec.yaml` (dev_dependencies): `flutter_launcher_icons: ^0.14.1`, `flutter_native_splash: ^2.4.1`

```yaml
flutter_launcher_icons:
  android: "launcher_icon"
  ios: false                    # iOS is not in scope yet (Phase 9+)
  image_path: "assets/icon/app_icon.png"        # 1024x1024, no alpha, no rounded corners
  adaptive_icon_background: "#2C2BE8"           # AppColors.primary
  adaptive_icon_foreground: "assets/icon/app_icon_foreground.png"  # 432x432, 66% safe zone

flutter_native_splash:
  color: "#2C2BE8"
  image: "assets/icon/splash_logo.png"
  android_12:
    color: "#2C2BE8"
    image: "assets/icon/splash_logo.png"
  android: true
  ios: true
```

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Files needed from the founder, in `assets/icon/`: `app_icon.png` (1024²), 
`app_icon_foreground.png` (432², artwork inside the middle 66%), `splash_logo.png` (768², 
transparent). Until they exist, do **not** run the generators — the default Flutter icon is
honest, a half-rendered one is not.

## 6. Pre-release gate

```bash
flutter gen-l10n
flutter analyze
flutter test                                   # 441 cases
TZ=Asia/Kolkata flutter test
TZ=America/New_York flutter test
python3 tool/check_project.py
python3 tool/build_content.py --check
python3 test/goal_pack_validator_test.py
```

Then `docs/PHASE9-RELEASE.md` §7 (30-minute hand test) and `docs/V2-VERIFY-CHECKLIST.md`
(the eight V2 screens, both flavors).
