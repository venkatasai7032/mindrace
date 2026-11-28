# 07 — Open Decisions & Assumptions

Phase 0 is only "done" when these are closed. Each entry: the decision, why it matters,
the options, **my recommendation**, and the deadline (which phase forces it).

Legend: 🔴 blocks Phase 1 · 🟠 blocks the phase named · 🟢 can slip past beta

> **Status (28 Nov 2026):** the four decisions that block Phase 1 were put to the founder and
> not answered, so the **recommended options are applied as defaults** to unblock the build:
> **D2 = AP+TS SSC (with CBSE overlap tags), D4 = email+password, D7 = no ads at launch,
> D8 = ₹79/mo + ₹649/yr.** Every default is written as a single constant/config value, so
> changing one is a small change, not a rewrite. Say the word and I'll flip any of them.

---

## Decisions I need from you

### D1 🔴 Brand name — "MindRace" 🔴
**Why:** trademark + domain + school trust. "MindRace" is used by an existing psychology
research game, and the name is generic enough that an Indian EdTech mark may exist.
**Options:** (a) lock MindRace now and accept re-brand risk, (b) hold the name, ship as
"MindRace" internally, run TM search in parallel, (c) adopt mascot-led **PuliLap** / **LapUp**
now (cheaper to clear, more ownable, weaker for English-medium parents).
**Recommendation:** (b) for the next 3 weeks, then decide once the TM search is back. Do not
print merch, do not buy a big branding package, keep the name in **one Dart constant** so a
rename is a 2-hour job. This is why `AppConfig.appName` exists from Phase 1.

### D2 🔴 Syllabus alignment
**DEFAULT APPLIED: AP + TS SSC, tagged with CBSE overlap.** Ask me to change before Phase 8.
**Why:** every question, tip and revision card must map to something the child is examined on.
**Options:** (a) AP SSC only, (b) TS SSC only, (c) AP + TS SSC ("Telugu states"), (d) CBSE only,
(e) common-core overlap of all three.
**Recommendation:** (c) as the *primary* label with (e) as the content rule — 80% of Class 6–10
Maths/Science is common across SSC and CBSE; tag each question with `boards: ["ap","ts","cbse"]`
so we can filter later without re-authoring. Telangana and AP together = 1.2 crore students;
that's a big enough beachhead.

### D3 🟠 Parent verification strength
**Options:** (a) OTP-verified email/phone + self-declared name & birth year (MVP),
(b) + a photo of a government ID (no — storing ID documents is a liability),
(c) + DigiLocker token (Rule 10(c)), (d) + a ₹1 UPI mandate as "adult proof" (works, ugly).
**Recommendation:** (a) for beta, (c) for school plan and before May 2027 if the lawyer says
self-declaration is insufficient. Never do (b).

### D4 🔴 Parent auth method
**DEFAULT APPLIED: email + password (phone OTP in Phase 9).**
**Options:** (a) email + password, (b) phone OTP, (c) both.
**Recommendation:** (a) for beta — zero SMS cost, no OTP-deliverability fire during a school
pilot, works on any phone. Add (b) in Phase 9 for parents who live on WhatsApp. **Not**
Google Sign-In (Play policy risk in a child-targeted app).

### D5 🟠 Content depth vs breadth
**Options:** (a) 5 subjects × 5 classes shallow, (b) 2 subjects (Maths + Science) × 5 classes
deep, then expand.
**Recommendation:** (b). A parent judges us on one subject they know their child struggles
with. 500 excellent Maths/Science questions beat 500 mediocre questions spread over six
subjects. Telugu + Social arrive in Phase 8b.

### D6 🔴 Leaderboard scope & default privacy
**Options:** (a) global class-wise top 100, (b) class + medium bucket with percentile bands,
(c) school/class-group codes only, (d) personal-best only, no public board.
**Recommendation:** (b) + (d) as the default tab. Nickname-only, opt-in at consent (separate
checkbox), no public bottom ranking, hide exact rank in buckets < 100 entrants. School codes
(Phase 6/11) are additive.

### D7 🟠 Ads at launch
**DEFAULT APPLIED: no ads at launch.**
**Options:** (a) none, (b) banner on free tier from day 1, (c) rewarded video only.
**Recommendation:** (a). See `00-product-spec.md` §12 — child-directed eCPM is tiny, the Play
risk is real, and ads on a 12-year-old's study screen poison the parent relationship. Keep the
Remote Config flag; revisit at 20k DAU with real ARPU data.

### D8 🟠 Premium price
**DEFAULT APPLIED: ₹79/mo + ₹649/yr + ₹49 intro.**
**Options:** (a) ₹79/mo + ₹649/yr, (b) ₹49/mo + ₹399/yr, (c) ₹99/mo + ₹799/yr.
**Recommendation:** (a), with a ₹49 first-month intro. ₹49/mo signals "toy app" to a parent
paying ₹1,500/mo for tuition, and it can't fund content. Offer a 3-child family plan at
₹99/mo so siblings don't double-pay.

### D9 🟢 Selling coins for ₹
**Recommendation:** **No, never.** Cosmetic-only coin packs are the most common reason a
children's app looks like it's monetising kids. Coins are earned only, spent on cosmetics.

### D10 🟠 Analytics layer
**Options:** (a) first-party `logEvent` → BigQuery only, (b) Firebase Analytics with all ad
features off, (c) both.
**Recommendation:** (a) for launch (cheapest compliance story, enough for the four dashboards),
evaluate (b) after the lawyer's answer to question 4 in `05-compliance` §12.

### D11 🟢 iOS timing
**Recommendation:** after Play launch + 1,000 users. Flutter makes it a 3-week port, but
Kids Category rules on iOS are stricter on ads and analytics, and our test devices are Android.
Don't split focus.

### D12 🟠 School/B2B timing
**Recommendation:** pilot 3 schools *manually* (spreadsheet + class codes) in Phase 10 without
building a dashboard. Build the teacher dashboard (Phase 11) only when 3 schools say "we'll pay
for that". Selling a dashboard before proving the loop is the classic EdTech way to die.

### D13 🔴 Device floor
**Recommendation:** Android 8.0 (API 26) minimum, 2 GB RAM target, 720p. This covers ~95% of
our users' devices in tier-2/3 AP/TS. Test on a real Redmi 9A/Realme C-series, not an emulator.

### D14 🟠 Telugu script vs transliteration in UI
**Recommendation:** full Telugu script for the UI, with an English toggle. Do **not** invent
"Tenglish romanised" UI strings — it reads as unserious to Telugu-medium parents and is a
maintenance burden. Keep spoken-style Tenglish for *push notifications and mascot lines* only
(where warmth beats formality).

---

## Assumptions I made in Phase 0 (veto any of these)

| # | Assumption | Where it's used |
|---|---|---|
| A1 | Day boundary is 04:00 IST, not midnight | lap, streak, leaderboard |
| A2 | All three lap components are mandatory for a lap (not "any two") | §6.1 |
| A3 | Child never has their own login in v1 (sub-profile of parent) | auth, rules, DPDP |
| A4 | Max 3 children per parent account (premium) | onboarding, pricing |
| A5 | One rewarded quiz ladder per day; extra ladders are XP-only practice | economy, anti-cheat |
| A6 | Leaderboards are weekly, reset Monday 00:00 IST | Phase 6 |
| A7 | Parent confirmation of a task is optional (+5 bonus), never required | Phase 2 |
| A8 | Questions are single-select, 4 options, ≤ 140 characters | content, UI |
| A9 | Competitive exam prep (EAMCET/NEET) is out of scope for v1 | content |
| A10 | English is the second language for all UI; no other Indian languages at launch | i18n |
| A11 | We will not build chat or any 1:1 messaging, ever, in this product line | safety |
| A12 | Billing only through Google Play (no website payments) | Phase 11 |

---

## Honest risks you should hear from a co-founder, not from a customer

1. **The retention problem is not the app, it's the homework load.** Class 9–10 students in
   AP/TS have 2–3 hours of homework; a 10-minute game competes with sleep. Expect D30 to be
   brutal (7–14%). Our answer must be *exam utility*, not more gamification — the parent report
   and "revise what you got wrong" are the retention features, not confetti.
2. **Telugu content is the moat and the bottleneck.** Two reviewers, 100 questions/week each,
   is 6 months to a credible bank. Budget for it (₹15–25k/month freelance subject teachers) or
   the app becomes a shell with 40 questions.
3. **"Meelo Evaru Koteswarudu" familiarity is an asset and a legal trap.** We copy the *tension
   mechanic* (ladder + pit stops), never the branding, host lines, music or question text.
4. **A solo founder + AI tools can ship this UI in 10 weeks, but cannot ship 500 reviewed
   questions in 10 weeks.** Start content hiring in Phase 1, in parallel with code. This is
   the #1 execution risk in the plan and it's not a code risk.
5. **School sales will be slower than you think** (academic year cycles, principal approvals,
   parent consent letters). Don't let a school promise delay the Play launch.

---

## What I need from you before Phase 1 starts

1. Answers to **D2 (syllabus)**, **D4 (auth)**, **D13 (device floor)** — these change code.
2. A **Firebase project** (Blaze plan) created in `asia-south1`, with 2 apps (`dev`, `prod`).
3. A **Google Play Console** account (₹1,700 one-time) — needed for App Check / Play Integrity
   and Families testing, even before the listing exists.
4. Confirmation that you're okay with **no ads and no Google Sign-In** at launch (D7, D4).
5. One real low-end Android phone for testing.
