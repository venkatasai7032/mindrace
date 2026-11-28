# Phase 9 — Beta, Play listing and the Data Safety form

**Goal:** everything the Play reviewer checks, done before the first upload — not
after the first rejection.

Three things ship in this phase:

1. **In-app account deletion** (code — done, see §2).
2. **A hosted privacy policy** (`docs/PRIVACY-POLICY.md`) + a web deletion page.
3. **This runbook**: listing copy, Data Safety answers, content rating, testing
   tracks, and the checklist that has to pass on every submission.

---

## 1. The 6 things that actually block a Play review

| # | Requirement | Where it is satisfied | Status |
|---|---|---|---|
| 1 | Privacy policy URL, in-app **and** web | `docs/PRIVACY-POLICY.md` → host at `/privacy`; in-app `PrivacyScreen` | doc ready, host pending |
| 2 | Account deletion in-app **and** a web link | `settings_screen.dart` → `DeleteAccountTile`; web form at `/delete` | in-app done, web pending |
| 3 | Families policy: no AAID, no Google Sign-In/Play Games on child profiles | `AndroidManifest.xml` has no `AD_ID`; auth is email+password only | verified in Phase 1/2 |
| 4 | Neutral age gate + adult verification before consent | `adult_check_screen.dart` + consent record | done |
| 5 | Data Safety form matches reality | §4 of this doc (mirrors `docs/05-compliance-and-safety.md` §7) | answers ready |
| 6 | Content rating questionnaire honest (kids' education, no ads, no user-generated content) | §5 | answers ready |

---

## 2. Account deletion — how it works

Code: `lib/features/profile/data/account_deletion.dart`,
`lib/features/profile/presentation/delete_account.dart`.

```
Settings → Delete account → PIN → confirm dialog → progress (cannot be dismissed)
  1. parents/{uid}/children/{childId}/srs/*      (batches of 200)
  2. laps           where parentUid == uid       (batches of 200)
  3. pointEvents    where parentUid == uid       (batches of 200)
  4. parents/{uid}/children/{childId}            then parents/{uid}
  5. Firebase Auth user  ← last, because every step needs the session
```

Deliberate choices, and why:

* **Auth user last.** If the network dies halfway, the account still exists and the
  parent can retry; nothing is orphaned behind a deleted sign-in.
* **Consent records are kept.** The DPDP Rules require a fiduciary to prove consent
  was taken. The record holds a parent ID, a policy version and a timestamp — no
  content, no child data. This is disclosed in the policy (§3, §7).
* **`requires-recent-login` is not hidden.** Firebase refuses to delete an Auth user
  on an old session; the app then says "please sign in again", which is the correct
  behaviour for an irreversible action.
* **Rules now allow owner deletes** on `laps`, `pointEvents`, `children`, `srs` and the
  parent document. That is the erasure right; the anti-cheat protection that used to
  rely on "delete is always false" is replaced by
  `LapEngine.payOnlyNew`, which pays **nothing** for a ledger line that already
  exists — so deleting a lap and replaying it earns nothing unless the parent also
  deletes the ledger, and the day ceilings bound one date anyway.

### Testing it on a laptop

```bash
flutter test test/lap/pay_only_new_test.dart     # the duplicate-payment guard
cd test/rules && npm install
firebase emulators:exec --only firestore --project mindrace-test "npm test"
# 4 new cases: owner can delete own lap; others cannot; signed-out cannot;
# ledger lines are never updatable
```

Manual, on a device: create an account with two children, tick tasks, finish a quiz,
study a card, play a game, then delete. Afterwards check in the Firebase console:
no `parents/{uid}` document, no `laps` or `pointEvents` rows for that uid, and the
Auth user gone. Keep the consent record — that is expected.

---

## 3. Store listing copy (ready to paste)

**(Telugu first, because the first release targets Andhra Pradesh.)**

**App name (both):** MindRace — Daily Study Lap
**Short description (te, 80 chars):**
> రోజూ 15 నిమిషాల చదువు — laps, quiz, games. తల్లిదండ్రులకు పూర్తి నియంత్రణ.

**Short description (en, 80 chars):**
> A 15-minute daily study lap for classes 6–10. No ads, no tracking, parent PIN.

**Full description (en, first paragraph is what the reviewer reads):**
> MindRace turns homework into a race the child runs for themselves. Each day a
> child gets three small habits, a 15-question quiz built for their class and
> medium, and two short games — all in Telugu and English. Points, coins and
> streaks are earned on the phone and spent in the Pit Stop Pass, which protects a
> streak on a day the child is ill.
> A parent sets it up with their own email, a PIN, and a nickname for each child
> (never a real name). Parents see the week at a glance, not minute-by-minute.
> **We collect no photos, contacts, location or advertising ID. There are no ads.
> The account is deleted from inside the app.**

**Screenshots (5, 1080×1920, no real child data):**
1. Lap home — three habits ticked, streak 12.
2. Quiz question in Telugu with the hint open.
3. Result screen: XP earned + a badge unlocked.
4. Pit Stop Pass card with the free pass from a 7-day streak.
5. Parent view: PIN gate + "Delete account" visible (shows the reviewer the flow).

**Feature graphic:** the racer avatar at the start line, wordmark, "రోజూ ఒక ల్యాప్".

---

## 4. Data Safety answers (Play Console → App content)

| Question | Answer | Reason |
|---|---|---|
| Does your app collect or share any of the required user data types? | **Yes, collects** | email, name, app activity |
| Is all collected data encrypted in transit? | **Yes** | HTTPS only |
| Do you provide a way for users to request deletion? | **Yes** | in-app + `/delete` |
| Personal info → Email address | Collected · Account management · Not shared · Required | Firebase Auth |
| Personal info → Name | Collected · Account management · Not shared · Optional | parent display name |
| Personal info → Other info (child nickname, class, medium) | Collected · App functionality · Not shared | own product data |
| App activity → In-app search history / Other actions | Collected · App functionality, Analytics · Not shared | answers, laps, streaks |
| App activity → Other user-generated content | **No** | no chat, no sharing |
| Location, Photos, Contacts, Microphone, Camera, Files, SMS, Calendar, Health, Web browsing | **No** | not collected anywhere in code |
| Device or other IDs → Device or other IDs | **No AAID.** Firebase Installation ID only for crash/notification delivery — declare under "App info and performance → Crash logs" | `AD_ID` not in the manifest |
| Is any data shared with third parties? | **No** (Google acts as our processor, which Play does not count as sharing) | §5 of the policy |
| Is data used for advertising or marketing? | **No** | no ads SDK |
| Does the app collect data from children? | **Yes**, via a parent account; no advertising, no AAID, no social features | Families policy |

Keep this table in sync with `docs/05-compliance-and-safety.md` §7 — if one changes,
both change, in the same commit.

---

## 5. Content rating questionnaire

* Category: **Education** (not "Games", even though there are games — the app's
  primary purpose is study habits; choosing "Games" drags in families/games rules
  that do not apply).
* Violence, sexuality, profanity, drugs, gambling: **No** to all.
* User-generated content or user-to-user communication: **No**.
* Shares location: **No**. Purchases: **Yes** (subscription, PIN-gated).
* Ads: **No**.
* Data collection disclosed: see §4.

Expected rating: **Everyone / 3+** with "In-app purchases" and "Digital purchases".

---

## 6. Release train

| Track | Who | What must be true |
|---|---|---|
| Internal testing | 2 parents + 2 children (one Class 6, one Class 9), 1 week | every flow in §7 passes; no crash in Play Console |
| Closed testing (alpha) | 20 families, 2 weeks | crash-free sessions ≥ 99%, quiz completion ≥ 70%, 0 P1 bugs |
| Open testing (beta) | whoever wants it, 2 weeks | rating ≥ 4.0, no new P1 |
| Production | staged 10% → 50% → 100% | crash-free ≥ 99.5% at each step |

Signing: Play App Signing on, upload key in the team vault, `key.properties` **never**
committed. Version: `versionCode` increments by 1 per upload; tag `v1.0.0+1` in git.
Data deletion requests: watch `/delete` inbox daily during beta.

---

## 7. Hand-test checklist (30 minutes, do it every release)

- [ ] Fresh install → welcome → language → adult check (under 18 rejected) → consent → child → PIN
- [ ] Kill the app mid-onboarding; reopen; you land where you left off
- [ ] Airplane mode: lap home loads from bundled content; nothing crashes
- [ ] Tick a task; reopen the app; it is still ticked; a second device sees it
- [ ] Quiz: answer 15 questions, kill the app at question 7, reopen — no double points
- [ ] Games: play each once; the free-play rules and "practice" payout match `docs/PHASE4-GAMES.md`
- [ ] Practice a card twice; the second review shows "later" (SRS)
- [ ] Pit Stop Pass: buy with coins, then check the streak protection on a missed day
- [ ] Parent gate rejects a wrong PIN 5× and locks for a minute
- [ ] Settings → Privacy: bullets match `legal_texts.dart`; version matches `AppConfig.privacyVersion`
- [ ] Settings → Delete account: PIN, confirm, progress, account gone
- [ ] Reinstall: the deleted email can sign up again fresh
- [ ] Telugu: switch language everywhere; no clipped text on a 360 dp screen
- [ ] Play Console: Data Safety answers still match §4; policy URL 200s; `/delete` 200s

---

## 8. What is still missing before production (be honest in the launch post)

| Gap | Impact | Owner |
|---|---|---|
| Server-side grading + callables (Phase 7b) | a modified client can fake a game score (badges only, no money) | engineering |
| Weekly parent report screen | parents see progress in-app only, no email yet | product |
| Telugu review of the privacy policy and `legal_texts.dart` | legal exposure if wording is off | native reviewer |
| Web deletion form at `/delete` | **required by Play** | engineering, before upload |
| Content at scale (500 questions) | 45 today; per-class coverage is thin for classes 6 and 10 | content |
| Legal entity, address, grievance phone | placeholders in the policy fail review | founder |

**Launch-day rule:** do not publish a number we cannot prove. "500 questions" and
"30 habits" appear in the listing only when `tool/build_content.py` prints them.
