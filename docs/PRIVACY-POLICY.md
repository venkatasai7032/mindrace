# MindRace — Privacy Policy / गोपनीयता విధానం

**Version:** 1.0 · **Effective:** on public launch (Play Console requires the URL to resolve before review)
**Who we are:** MindRace is operated by _[legal entity name]_, [_address_], India — the Data Fiduciary under the Digital Personal Data Protection Act, 2023 and the DPDP Rules, 2025.
**Contact / Grievance Officer:** grievance@mindrace.in · +91-____________ (a human answers within 7 days)

> This file is the **hosted** policy. The in-app summary (`lib/core/constants/legal_texts.dart`)
> must never contradict it — the app is the plain-language version, this is the legal one.
> Telugu translation must be reviewed by a native speaker before launch (see
> `docs/PHASE9-RELEASE.md` §5).

---

## 1. The short version

MindRace helps students in classes 6–10 build a daily study habit. We collect the
minimum needed for that: a **nickname** your child picks, the **class** and
**medium**, what they answered, and the **parent's email**. We do not collect
photos, contacts, location, microphone, camera, health data or the advertising ID,
and we show **no advertisements to children**. You can delete everything from inside
the app, and a web link does the same thing if you cannot open the app.

## 2. Who the account belongs to

The account belongs to a **parent or guardian aged 18 or over**, verified with a
year-of-birth check at sign-up. A child never creates an account, never enters an
email address, and never sees a sign-in screen. One account covers up to three
children.

## 3. What we collect, why, and for how long

| What | From | Why | Kept for |
|---|---|---|---|
| Parent email + password (managed by Firebase Authentication; we never see the password) | Parent | Sign-in, receipts, support | Account life + 30 days |
| Parent name, year of birth | Parent | 18+ check, support | Account life |
| Child nickname, class (6–10), medium (Telugu/English), avatar | Parent | Display, choosing the right questions | Account life |
| Learning activity: answers, laps, XP, coins, streaks, badges, revision schedule | The app, while your child uses it | The product itself, and the weekly parent view | 24 months, then aggregated |
| Consent record: parent ID, version, timestamp, hashed IP | Parent | Proving consent was taken (DPDP Rules) | 7 years after the last consent |
| Purchase token hash | Google Play | Verifying a subscription, tax records | 8 years (Indian tax law) |
| Device model, OS, app version, crash traces | Device | Fixing crashes | 90 days |
| Notification token | Device | Reminders you asked for | Until you turn reminders off or delete the account |
| Per-topic practice counters (`learners/{uid}/topicStats`) — attempts and correct per topic | The app, while you practise | Showing a practice-readiness percentage. **Not** used for advertising or ranking | Account life |
| Goal interest: your parent ID + which goal you asked about (`goalInterests`) | Parent, when you tap "tell me when this is ready" | Knowing which exam pack to build next. No name, no child, no free text | Until the pack ships, then deleted |

**We never collect:** contacts, photos, camera, microphone, precise location, SMS,
calendar, health data, the Android advertising ID (AAID), or an IMEI.

> **Added 29 Nov 2026, when the rules changed.** Two collections were added to
> `firestore.rules` this round: `learners/**` (the 18+ self-serve path, shipped with its feature
> flag **off**, so nothing writes there today) and `goalInterests/**` (the "notify me" counter,
> written only when a parent taps the button). Both are in the table above because a policy that
> lists what the *spec* collects and not what the *rules allow* is the kind of gap a regulator
> reads as a misstatement. `learners/**` has no live writer, so if you never enable that flag you
> may remove its row — but remove it from the rules too, or the two disagree.

## 4. Children's data

* We do **not** show behavioural advertising to children, and no advertising SDK is
  included in the app for a child profile.
* We do **not** create a public profile. A leaderboard shows a **racer nickname only**,
  and only if you explicitly allowed it in Settings → Privacy.
* We do **not** send marketing to your child's device.
* A child cannot make a purchase: every purchase goes through the parent PIN.
* We do **not** use Google Sign-In or Play Games Services on child profiles (Play
  Families rules for apps in this category).

## 5. Who we share data with

We do not sell data and we do not share it for advertising. We use these
processors, each under contract and each bound to act only on our instructions:

| Processor | What it sees | Where |
|---|---|---|
| Google Firebase (Authentication, Cloud Firestore, Hosting, Crashlytics, FCM) | The data above | Firestore data is stored in the **asia-south1 (Mumbai)** region |
| Google Play Billing | Purchase state, no payment details (Google handles them) | Global |

Government or law-enforcement requests are answered only when legally binding, and
we publish the number of requests received in our annual transparency note.

## 6. How we protect it

* All traffic is HTTPS (TLS 1.2+); Firebase encrypts data at rest.
* Security rules on our database enforce, server-side, that a parent can read only
  their own children's records — not by trusting the app, but by rule.
* Rewards are append-only and bounded by the same limits the app enforces, so a
  modified app cannot invent points.
* Access to production data is limited to one named engineer with 2-factor login;
  access is logged.
* A leaked credential is rotated within 24 hours; a personal-data breach is
  reported to the Data Protection Board and to affected parents within 72 hours
  (contact details in §1).

## 7. Your rights

You can, at any time, from **Settings → Privacy**:

1. **See** everything we hold about your family.
2. **Correct** a child's nickname, class or medium.
3. **Export** your family's data as a JSON file.
4. **Withdraw consent** — the app stops working for your family, nothing else changes.
5. **Delete** the account and every record under it.

Deletion in the app removes the child profiles, laps, points, revision schedules
and the parent profile immediately, then deletes the sign-in itself. The only thing
we keep is the **consent record** (parent ID, policy version, timestamp) because
the DPDP Rules require us to be able to prove that consent was taken, and the
**purchase records** that Indian tax law requires us to keep for 8 years.

If you cannot open the app, the same deletion can be requested at
**https://mindrace.in/delete** (verified by a link to your registered email; the
request is completed within 7 days, and we confirm by email).

## 8. Where the data lives

Firestore data is stored in Google Cloud's **Mumbai** region. Crash reports and
notification tokens may be processed outside India by Google, under Google's
standard contractual clauses. We do not transfer personal data to any other
country.

## 9. Notifications

Reminders are capped (one per evening, none between 21:30 and 07:00) and can be
turned off in Settings. We never send a notification that pretends to be a school
or a teacher.

## 10. Changes to this policy

If a change affects what we collect or why, we ask for consent again in-app — the
version number on the consent screen and this page always match
(`AppConfig.consentVersion`). Minor wording changes are published here with a new
date; the previous version stays readable at `/privacy/archive`.

## 11. Complaints

Write to grievance@mindrace.in. If you are not satisfied within 30 days, you may
complain to the **Data Protection Board of India**.

---

## తెలుగు సారాంశం (Telugu summary)

* ఖాతా తల్లిదండ్రులది (18 ఏళ్లు పైబడినవారు). పిల్లలు ఖాతా సృష్టించరు, email ఇవ్వరు.
* మేము సేకరించేది: పిల్లల nickname, తరగతి, medium, జవాబులు, XP, coins, streak — మరియు మీ email.
* ఫోటోలు, contacts, location, mic, camera, advertising ID — ఏవీ సేకరించము. పిల్లలకు ads చూపించము.
* Leaderboard లో మీరు అనుమతిస్తే racer nickname మాత్రమే కనిపిస్తుంది; అసలు పేరు, ఫోటో కాదు.
* Settings → Privacy లో ఎప్పుడైనా చూడవచ్చు, సరిచేయవచ్చు, export చేయవచ్చు, లేదా **ఖాతాను తొలగించవచ్చు**.
* తొలగింపు అనంతరం సమ్మతి రికార్డు (version, తేదీ) మాత్రమే చట్టం కోసం ఉంచుతాము; billing records 8 సంవత్సరాలు.
* ఫిర్యాదులకు: grievance@mindrace.in

---

### Hosting notes (not part of the policy text)

* Publish at `https://mindrace.in/privacy` and `https://mindrace.in/delete`; both URLs
  go into the Play Console. The web deletion form must be reachable **without**
  installing the app — that is a Play requirement for apps with accounts.
* Keep every published version; the consent screen quotes the version it stored.
* Placeholders `[legal entity name]`, `[address]`, phone must be filled before review —
  the release gate in `docs/PHASE9-RELEASE.md` fails otherwise.
