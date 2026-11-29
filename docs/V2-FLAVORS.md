# V2 — Flavors: two apps from one codebase

**Decision:** D-V1 in [`V2-DECISIONS.md`](V2-DECISIONS.md). One codebase, two Play listings,
a compile-time flavor switch. **No runtime toggle** — the school build must not be *able* to
show the 18+ surface.

| Flavor | App id | Listing | Audience | Flutter entry |
|---|---|---|---|---|
| `school` | `in.mindrace.app` | MindRace — Daily Study Lap | Play Families, 6–10 class | `lib/main.dart` |
| `goals` | `in.mindrace.goals` | MindRace Goals | 18+, general | `lib/main.goals.dart` |

---

## 1. The switch

```dart
// lib/core/config/app_config.dart
static const String appFlavor =
    String.fromEnvironment('APP_FLAVOR', defaultValue: 'school');
static bool get isGoals => appFlavor == 'goals';
```

`String.fromEnvironment` is compile-time: it is folded into the binary, so a `school` build
has the goal surface **removed by tree-shaking**, not hidden by an `if` at runtime.

Every gate reads from `AppConfig`, in the same style the repo already uses for
`premiumEnabled` / `teacherEnabled`:

| Flag | `school` | `goals` |
|---|---|---|
| `goalPacksEnabled` | `false` | `true` |
| `mockTestsEnabled` | `false` | `true` |
| `selfServeLearnerEnabled` | `false` | `false` until the legal answer (D-V10) |
| school Lap (habits/games/badges) | `true` | `false` |

## 2. Running it on a laptop (no Gradle work needed yet)

```powershell
# school build (today's behaviour, default)
flutter run

# goals build
flutter run --dart-define=APP_FLAVOR=goals
```

## 3. Gradle / Android (the part that needs `android/`, which the repo does not hold)

`android/` is created per machine (`docs/RUN-ON-PHONE.md` §3), so these blocks are a
**checklist item**, not a committed file. Add to `android/app/build.gradle`:

```gradle
flavorDimensions += "audience"

productFlavors {
    school {
        dimension "audience"
        applicationId "in.mindrace.app"
        resValue "string", "app_name", "MindRace"
    }
    goals {
        dimension "audience"
        applicationId "in.mindrace.goals"
        resValue "string", "app_name", "MindRace Goals"
        // A separate Firebase app registration is REQUIRED:
        // google-services.json must contain both package names, or one flavor
        // will boot to the "could not start" screen.
    }
}
```

Build:
```powershell
flutter build appbundle --flavor goals --dart-define=APP_FLAVOR=goals
flutter build appbundle --flavor school
```

**Gotcha, written down because it costs an hour every time:** a Gradle flavor plus
`flutter run` needs `--flavor` *and* the `--dart-define`; the flavor alone decides the
package id, the define decides which Dart code is compiled. They must agree, and
`tool/check_project.py` cannot check a file that is not in the repo — so the runbook says
"check `AppConfig.appFlavor` on the debug banner" instead.

## 4. Two listings: what differs

| Item | `school` | `goals` |
|---|---|---|
| Target audience | children 6–13 (class 6–8) and 13–17 (class 9–10), Families | 18+ |
| Data Safety | as Phase 9 §4 (today) | same answers **minus** child data; add "goal selection" |
| Content rating | Everyone 3+ | Everyone 3+ (still no violence/ads), audience 18+ |
| Account model | parent-managed only | parent-managed **and** (later) self-serve 18+ |
| In-app purchase | Premium (flag off) | Premium (flag off) |
| Privacy policy | `/privacy` | `/privacy` (same text; both collect the same things) |

The `/privacy` and `/delete` pages already exist in `hosting/` and need **no change** — the
goal product collects nothing new. That is a benefit of D-V8/D-V9 being conservative.

## 5. What is deliberately shared (and why that is safe)

| Shared | Why it is safe |
|---|---|
| `LapDay`, economy, `SrsReview`, streak rules | pure maths, no policy content |
| Parent PIN, consent record, erasure flow | same legal basis in both listings |
| `ContentLoader`, manifest, validator | content pipeline is audience-agnostic |
| Tests | one suite covers both flavors; flavor-specific behaviour is tested by parameter, never by mocking the constant |

`AppConfig.appFlavor` is a `const`, so a test **cannot** flip it. Anything
flavor-dependent is therefore written as a function/class that *takes* the flavor as an
argument (e.g. `GoalGate.build({required bool goalsFlavor})`) and the widget reads the
constant once at the top. This is why the goal tests run in the `school` build too.
