# 05 — Safety, Child Privacy & Compliance Map

**This is not legal advice.** It is an engineer's translation of the rules into product
decisions, plus a precise list of what a lawyer must confirm (see §12). Everything here is
written against the state of the law as of **28 Nov 2026**.

> ⚠️ **The single most important fact:** under India's DPDP Act a **child is anyone under 18**.
> Our entire user base (Class 6–10, ages 10–16) is legally a child. There is no "13+ gets a
> normal account" escape hatch. The hidden upside: designing for the strictest case
> (consent-first, no tracking, no ads targeting) makes Play review, school sales and parent
> trust dramatically easier.

---

## 1. Who we are under the law

| Question | Answer |
|---|---|
| Our role | **Data Fiduciary** (we decide why/how children's data is processed) |
| Data Principal | The child (represented by the parent/guardian) |
| Child | Under 18 → **all** our students |
| Parent's role | Gives **verifiable consent** (DPDP §9(1) + Rules 2025 r.10), exercises the child's rights |
| Applied law | DPDP Act 2023 + DPDP Rules 2025; Google Play Families policy; Play Developer Programme Policy; IT Act 2000 (security); Consumer Protection (E-Commerce) Rules if we sell directly (we don't — Play Billing) |
| Processors | Google (Firebase Auth/Firestore/FCM/Crashlytics/Hosting), Google Play Billing, email provider. Each needs a DPA and must be listed in the privacy policy. |

### Enforcement timeline (why "later" is a lie)

| Date | What starts | Our stance |
|---|---|---|
| **13 Nov 2025** | Rules notified; Data Protection Board machinery live | Done — it's the current baseline |
| 13 Nov 2026 | Consent Manager registration opens | Not our problem (we're not a Consent Manager) |
| **13 May 2027** | Core obligations: consent notices, children's data, security safeguards, breach reporting, erasure, grievance officer | **We launch in 2027. This is our launch-day law, not a future task.** |

The 18-month runway is *not* a grace period for a new app launching mid-2027 — it's the
deadline we'd otherwise blow through. Build it now, because retrofitting consent into an
existing child-data schema is a rewrite, not an edit.

---

## 2. Obligation → product decision → where it lives

| # | Obligation (DPDP) | What MindRace does | Implemented in |
|---|---|---|---|
| 1 | Verifiable parental consent **before** processing (§9(1), r.10) | Parent signs up, verifies 18+, reads notice, gives granular consent; **no child doc, no FCM token, no analytics event exists before** `consents/*` is written | S02–S05, `consents/*`, Phase 1 gate |
| 2 | Notice must be itemised, plain-language, available in English **or any Eighth Schedule language** (r.3) | Notice written in Telugu **and** English, toggle at top; itemised list of data/purpose/retention/rights/grievance contact | S04, `docs/legal/notice-te.md` (Phase 9) |
| 3 | No processing likely to harm a child's well-being (§9(2)) | No infinite scroll, no dark patterns, no loot boxes, no shame loops, screen-time nudge after 45 min, max 2 pushes/day, quiet hours | §6 below, product spec §6.3 |
| 4 | **No tracking or behavioural monitoring** of children (§9(3)) | No ad IDs, no location, no cross-app tracking, no behavioural ad profiles; analytics limited to product-functionality events | §8 below |
| 5 | **No targeted advertising** to children (§9(3)) | Ads off at launch; if ever enabled: child-directed tag + max content rating G + no remarketing | §9 below |
| 6 | Data minimisation & purpose limitation (§6) | Only 6 child fields; no contacts/photos/mic/location; no full DOB (birth year only) | `03-data-model.md` §3 |
| 7 | Erasure / right to delete (r.8) | In-app delete + web deletion link + 30-day SLA + reference ID | S36/S37, `deletionRequests` |
| 8 | Right to access & correction | "Download my data" JSON + editable nickname/class/medium | S36, Phase 9 |
| 9 | Withdraw consent | One tap in privacy center; kills child session immediately server-side | S36 + `parents.status` |
| 10 | Security safeguards (r.6) | Encryption in transit, Firestore rules, least-privilege IAM, audit logs, encrypted backups, no secrets in the repo | Phase 7 |
| 11 | Breach notification (r.7) | 72-hour runbook to the Board + affected parents; incident log | §11 below (write before launch) |
| 12 | Grievance officer (r.9) | Named person + email **inside the app**, response within 30 days | S36/S38, Phase 9 |
| 13 | Retention limits (r.8) | Per-collection retention table | `03-data-model.md` §13 |
| 14 | Children's rights via parent (§9(4)) | All rights flows sit behind the parent gate | S09 |

**What we do NOT rely on:** the Fourth Schedule exemptions (schools/health) — those cover
*educational institutions* doing tracking for education/safety, not a private app. If a school
buys MindRace (Phase 11), the school becomes a joint player and the consent model changes.
Do not assume the school's consent covers our app.

---

## 3. Google Play Families — the release-blocking rules

Because ages 10–12 are in our audience, the Families policy applies to the whole app.

| Requirement | Our decision |
|---|---|
| **Target audience** declaration | "Designed for Families", age groups 9–12 and 13–15 (and 16–17 for Class 10). Not "everyone" — our product is genuinely for children. |
| **Neutral age screen** if mixed audience | Yes, S02 (parent vs student) — it does not hint at the "right" answer, and the child path is not a dead end |
| **Only Families self-certified ad SDKs** | AdMob (certified) only — and **ads off at launch** |
| **No personalised ads / remarketing** | `tagForChildDirectedTreatment(true)` + `maxAdContentRating = G` on **every** request, forever |
| **No AAID / IMEI / MAC / BSSID from children** | Do not merge `AD_ID` permission into the manifest; GMA SDK ≥ 20.6.0 (no ad ID when child-tagged) |
| **No Google Sign-In / Play Games in a child-targeted app** | Parent auth = email+password or phone OTP. **Google Sign-In is deliberately not used.** (Policy lists Google Sign-In among APIs/OAuth services that apps *solely* targeting children must not contain.) |
| **Data safety form must match reality** | Built from the SDK/data inventory in §7 — fill it from that table, not from memory |
| **Privacy policy link in-app + on listing** | Required; must name every SDK and data type; Telugu version too |
| **Account deletion** | Google Play requires apps with accounts to offer **in-app** deletion *and* a **web** deletion request path. Both are in scope (S37 + `mindrace.in/delete`). |
| **In-app purchases** | Play **re-authenticates** the adult before IAP in child-targeted apps; we add our own parent gate + PIN on top |
| **Content rating** | IARC questionnaire; expect "Everyone / 3+" with ads declared later |
| **No social/UGC without safeguards** | We ship **no chat, no comments, no photo upload, no free-text sharing** — leaderboard nickname is filtered and is not free-form social content |
| **No real or simulated gambling** | Coins have no cash value, no wagering, no loot boxes, no "spin to win" |

**Practical consequence:** a rejection here is a 2–6 week delay and, in the worst case, a
suspension that takes the app down for every user. Treat this table as a **release gate**
(§13) reproduced in the Phase 9 checklist.

---

## 4. The analytics dilemma (be deliberate, not default)

DPDP §9(3) bars "tracking" and "behavioural monitoring" of children. A standard Firebase
Analytics setup with a persistent `app_instance_id`, user properties and ad-personalisation
signals is exactly the kind of behavioural profile the section is aimed at. Also, under the
Play Families policy, data collection from children must be disclosed and non-targeted.

**Decision for v1 (recommended, decision #10 in `07-open-decisions.md`):**

| Layer | Allowed? | Config |
|---|---|---|
| **Crashlytics** | ✅ | No user ID, no custom keys with PII, stack traces only. Purpose = app stability (legitimate product function). |
| **App Check** | ✅ | Device/app attestation only; no advertising ID. |
| **First-party product events** | ✅ | Event name + coarse props (`screen`, `classLevel`, `medium`, `success`) written via a thin wrapper → BigQuery/Firestore aggregate. **No cross-session profile, no ad features, no demographics, no interest targeting.** |
| **Firebase Analytics (GA4)** | ⚠️ off for child sessions at launch | If enabled later: `analytics_storage` denied for ad personalisation, no ad ID, disable all advertising features, and only after legal sign-off |
| **Third-party attribution SDKs** (AppsFlyer, Meta SDK, etc.) | ❌ | Not in a child app. Ever. |
| **Session recording / heatmaps** | ❌ | Behavioural monitoring. |
| **Remote Config / FCM** | ✅ | No personalisation based on behaviour beyond app function (e.g. "you have 2 tasks left" is fine — it's the product working) |

This costs us some funnels. It buys us: Play approval, school trust, DPDP defensibility, and
a much smaller breach surface. Worth it.

---

## 5. Ads (Phase 11, and only if the math works)

Current reality: child-directed inventory is contextual-only, low eCPM (₹15–40), and Play
requires a certified SDK, no AAID, no interstitials at launch, no deceptive formats, and
closeable rewarded ads after 5 s. Our recommendation is **no ads at launch**
(`00-product-spec.md` §12). If we do enable them:

```dart
// Required AdMob configuration — every request, every time
final request = AdRequest(
  keywords: const [],                 // no keywords => no contextual gaming of a child
  nonPersonalizedAds: true,
  extras: const {
    'npa': '1',                       // legacy mediation flag
  },
);
await MobileAds.instance.updateRequestConfiguration(
  RequestConfiguration(
    tagForChildDirectedTreatment: TagForChildDirectedTreatment.yes,
    tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.yes,
    maxAdContentRating: MaxAdContentRating.g,
  ),
);
```
- Never show an ad: on Track, during a lap celebration, during a quiz, in the parent zone, or
  on any screen where a child is mid-task.
- No "watch an ad to keep your streak" (turns a child's anxiety into inventory).
- Re-run the Families checklist before the release that turns ads on. A new SDK = new review risk.

---

## 6. Anti-dark-pattern rules (children's well-being, §9(2))

These are product rules, not slogans. Each one is testable in review.

| ❌ Never | ✅ Instead |
|---|---|
| "Your streak will die" countdown pressure | "10 minutes left in today's lap" once |
| Notification spam (> 2/day) | Capped, quiet hours 21:30–07:00, one tap to disable |
| Loss-framed quiz feedback | "Close! Here's why" + explanation |
| Paywall at app open / mid-lap | Paywall only from parent zone or a clearly-labelled premium feature |
| "Only ₹79 — less than your tuition!" guilt copy | Neutral value statement |
| Random rewards / loot boxes / spin wheels | Deterministic rewards, visible earn rates |
| Selling streak protection | Pit Stop Pass with coins only (capped at 2) |
| Auto-play video / endless feed | Nothing auto-plays; every session has a natural end |
| Asking for a 5-star rating from a child | Rating prompt only in the parent zone, once, after 7 days |
| Sharing child data with "partners" | No partners. Firebase is a processor, not a partner. |

---

## 7. Data inventory (the source of truth for privacy policy + Data Safety form)

| Data | Collected from | Purpose | Retention | Shared with |
|---|---|---|---|---|
| Parent email / phone | Parent | Auth, receipts, support | Account life + 30 days | Google (Auth processor) |
| Parent birth year | Parent | 18+ verification | Account life | No |
| Parent name | Parent | Emails, support | Account life | No |
| Child nickname | Parent/child | Display, leaderboard (opt-in) | Account life | Other users (alias only) |
| Class (6–10) | Parent | Content level, buckets | Account life | Aggregated |
| Medium (TE/EN) | Parent | Language | Account life | Bucket only |
| Learning activity (answers, laps, XP, streaks) | App | Core product, parent report | 24 months | Aggregated only |
| Device model, OS, app version | Device | Crash triage, compatibility | 90 days (logs) | Google (Crashlytics) |
| FCM token | Device | Notifications | Until revoked | Google (FCM) |
| Hashed IP + timestamp | Consent event | Legal audit trail | 7 years (consent record) | No |
| Purchase token hash | Play Billing | Entitlement verification | 8 years (tax) | Google |
| **Not collected** | — | contacts, photos, mic, camera, precise location, ad ID, IMEI, SMS, calendar, health data | — | — |

**Data Safety (Play) answers implied:** data is encrypted in transit ✅ · users can request
deletion ✅ · no data sold ✅ · no data shared with third parties (processors acting on our
behalf are not "shared") ✅ · no advertising ID ✅ · account creation required ✅.

---

## 8. Consent UX requirements (checklist for S04)

- [ ] Notice appears **before** any checkbox, not behind a "read more"
- [ ] Language toggle (తెలుగు / English) works *before* consent
- [ ] Core consent is one checkbox; the three optional purposes are **separate** and
      **not pre-ticked**; refusing them does not block the app
- [ ] Every data type we collect is listed in plain words ("your child's nickname and class")
- [ ] Grievance officer name + email visible on the same screen
- [ ] Link to full privacy policy and to the Data Protection Board complaint route
- [ ] "Withdraw consent" path described on the same screen
- [ ] Button copy is neutral: "I agree and continue" (not "Accept to unlock")
- [ ] A written record is created (`consents/*`) with version, language, timestamp, method
- [ ] Re-consent is required if the notice version changes materially
- [ ] Works with screen reader, 200% text scale, and on a 5" screen

---

## 9. India-specific extras to confirm

| Topic | Why it might apply | Action |
|---|---|---|
| **Online gaming law (2025)** | Our games are skill-based with no stakes and no cash prizes; coin purchases (if ever) are cosmetic-only | Ask lawyer to confirm we're out of scope; never add wagering or "pay to enter a prize contest" |
| **Prize competitions / lottery laws** | We award **virtual** badges/coins only, no cash or goods | Keep it that way; no physical prizes without legal review |
| **Consumer protection (dark patterns)** | CCPA guidelines on misleading UI | Our §6 rules already comply; keep cancellation ≤ 2 taps |
| **IT Act / CERT-In directions** | Log retention (180 days), incident reporting | Keep security logs 180 days; add to the breach runbook |
| **Cross-border transfer (r.15)** | Firebase stores data in Google's regions (we choose Mumbai) | Prefer `asia-south1`; confirm no restricted-country transfer; disclose in policy |
| **Significant Data Fiduciary (S.10)** | Volume-based designation; triggers DPIA + India-based DPO + audit | Not at launch; re-assess at ~1M users |
| **School/B2B (Phase 11)** | School consent + our processing = two fiduciaries | Get a separate legal opinion before signing the first school |

---

## 10. Moderation (small surface, still needs a plan)

We ship no UGC, so the only user-generated text is the **racer nickname**. Plan:

1. Client-side filter (blocklist + regex for phone numbers, emails, URLs, caste/abuse terms —
   Telugu + English + transliterated Telugu).
2. Server-side re-check on write (`submitNickname` function) — client filters are advisory.
3. Report path: parent zone → "report a nickname" → `contentReports` → 24 h review → rename.
4. No images are uploaded, so no image moderation stack is needed in v1.
5. Content (questions/tips) is moderated by two humans before publish (Phase 8), with a
   `reviewedBy` field enforced by rules.

If we ever add a class-group chat (we shouldn't), it triggers: adult-only moderation,
pre-review, abuse reporting, and a completely new risk assessment. **Don't.**

---

## 11. Breach runbook (write this before launch, not after)

1. **Detect** (Crashlytics alert / Firebase alert / report from a parent / pen-test).
2. **Contain** within 1 hour: rotate keys, disable the affected function, revoke sessions.
3. **Assess**: what data, how many children, which parents.
4. **Notify** the Data Protection Board within **72 hours** (r.7) with the prescribed details.
5. **Notify affected parents** in plain Telugu + English: what happened, what we did, what
   they should do; include the grievance officer's contact.
6. **Post-mortem** in `docs/incidents/YYYY-MM-DD.md`; fix, test, and add a regression check.
7. Keep an incident log (date, scope, actions, notifications) — the Board can ask for it.

Owner: founder (until we hire). The 72-hour clock starts at *awareness*, not at certainty.

---

## 12. What to ask a lawyer (print this and take it to the meeting)

> Ask for a **written opinion**, budget ₹40–80k for an initial review. Do this **before**
> the beta, not before launch.

1. **Verifiable parental consent, MVP level.** Is OTP-verified email/phone + self-declared
   name and birth year ("voluntarily provided identity and age details", r.10(b)) sufficient
   for a Class 6–10 study app from May 2027, or is a DigiLocker-based token (r.10(c)) required
   in practice? What evidence must we retain to *prove* consent?
2. **Consent notice content & language.** Does our two-language (Telugu/English) itemised
   notice satisfy r.3? Do we need all Eighth Schedule languages or just a choice of English +
   the user's language?
3. **Who consents for a 16–17-year-old?** The Act says under-18 → parent. Is there any
   practical relief for a 17-year-old Class 10 student, or do we always need the parent?
   (This affects our Class 10 funnel — it's a growth question as much as a legal one.)
4. **Analytics.** Does pseudonymous, first-party, non-profiling product analytics (no ad ID,
   no cross-session behavioural profile) count as "tracking/behavioural monitoring" under
   §9(3)? Is Crashlytics acceptable? Can we use Firebase Analytics with ad features off?
5. **Leaderboards.** Is a nickname-based, class-wise leaderboard with an opt-out and no public
   bottom-ranking lawful and consistent with §9(2) (well-being)?
6. **Gamification & well-being.** Do streaks, daily reminders and time-limited events risk
   being "processing likely to cause a detrimental effect on well-being"? What safeguards
   would a regulator expect (notification caps, quiet hours, screen-time nudges)?
7. **Retention.** Are our periods defensible — 24 months activity, 7 years consent records,
   8 years billing, 90 days logs — and do we need a published retention policy (r.8)?
8. **Deletion.** Is a 30-day SLA acceptable for erasure, and what must we keep (and for how
   long) to defend a legal claim? How do we handle deletion requests where a school also holds
   the data (Phase 11)?
9. **Cross-border.** With Firestore in `asia-south1` and Firebase processors in the US, is
   anything needed beyond disclosure (r.15)?
10. **Children's data + schools.** When a school buys licences, who is the Data Fiduciary for
    each data set, and what must the school contract say?
11. **IAP in a child-targeted app.** Any Indian consumer-law issue with a subscription bought
    by a parent inside an app whose primary audience is children (auto-renew consent, refunds)?
12. **Trademark.** "MindRace" availability in classes 9/16/41/42 in India, plus the risk from
    the existing MindRace psychology game.
13. **Privacy policy + Terms + Data Safety form.** Review the actual published text against
    our actual data flows (I'll provide the inventory in §7 and the SDK list).
14. **Grievance officer / DPO.** Do we need a DPO now or only when designated an SDF? What
    response SLA must we publish?

---

## 13. Release gate (run before *every* Play submission)

- [ ] No new SDK added without checking the Families self-certified list
- [ ] `AD_ID` permission not merged into the manifest
- [ ] Data Safety form still matches §7 of this doc
- [ ] Privacy policy in-app, linked, Telugu + English, version dated
- [ ] Consent screen still writes an audit record; no child data before consent
- [ ] Delete-account flow works end-to-end (in-app **and** the web link resolves)
- [ ] No string in the app asks for a rating, payment, or review *from a child*
- [ ] Notification caps + quiet hours still enforced server-side
- [ ] No "share to WhatsApp" that includes a child's real name or score detail
- [ ] Crashlytics has no user ID / PII
- [ ] Screenshots show no real child's name or data
- [ ] Target audience + content rating questionnaire still accurate

---

## 14. Sources (verified 28 Nov 2026)

| Source | Link |
|---|---|
| DPDP Act, 2023 — MeitY | https://www.meity.gov.in |
| DPDP Rules, 2025 (G.S.R. 846(E), notified 13 Nov 2025) | https://www.meity.gov.in |
| PIB explainer on the DPDP Rules 2025 | https://static.pib.gov.in |
| Google Play Families policy | https://support.google.com/googleplay/android-developer/answer/9893335 |
| Play target audience & content settings | https://support.google.com/googleplay/android-developer/answer/9867159 |
| Play Developer Programme Policy — SDKs / ads / families self-certification | https://support.google.com/googleplay/android-developer/answer/17517561 |
| AdMob — comply with Families policy | https://support.google.com/admob/answer/6223431 |
| DPDP FAQ (secondary, useful summary) | https://dpdpa.dcomply.in/faq/ |

Keep this page dated. Re-verify before each phase that touches data collection, ads, or
billing — and definitely again in **January 2027**, before the May 2027 compliance date.
