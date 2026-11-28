# Phase 11 — Billing: Play Console setup, testing and the risks we are carrying

**Status:** code is in the repo, `AppConfig.premiumEnabled = false`, products not
created in Play Console yet. Nothing can be bought today.

---

## 1. What exists in the app

| Piece | Where |
|---|---|
| Plans and launch prices (₹79/mo, ₹649/yr) | `lib/features/premium/domain/premium_plan.dart`, `AppConfig` |
| Product ids | `mindrace_premium_monthly`, `mindrace_premium_yearly` (`AppConfig`) |
| Entitlement model + local cache | `premium_status.dart`, `premium_repository.dart`, `PrefsService.premiumJson` |
| Store conversation (the only file that imports `in_app_purchase`) | `data/play_premium_gateway.dart` |
| Paywall, behind the parent PIN | `presentation/premium_screen.dart`, `openPremium()` |
| Free vs premium limits | `domain/premium_limits.dart` (pure, unit-tested) |
| Kill switch | `AppConfig.premiumEnabled` — false ⇒ no store call, no price, no button |

**What the money buys** (spec §9): a second and third child profile, 20 new cards a
day instead of 5, and the deeper weekly parent report. **Never gated:** deletion,
privacy controls, export, consent, leaderboard visibility, Grand Race entry, learning
techniques. **No coin is ever sold for money** — coins are earned by studying
(spec §7.2 and the ethics line in `docs/05`).

**What premium does *not* buy yet:** unlimited quiz ladders and unlimited paid games.
Those ceilings live in `firestore.rules`; lifting them from the client is exactly the
coin-farming the ledger exists to stop. They become a server-issued allowance in
Phase 7b. Saying so on the paywall would be false today, so we do not say it.

---

## 2. Play Console setup (one-time, ~2 hours + bank KYC)

Do these in order; each step depends on the one above.

1. **Payments profile** — Play Console → Setup → *Payments profile*. Needs the legal
   entity name, address, and a bank account + PAN for payouts. KYC takes 1–3 days.
   *Do this first; nothing below works before it is approved.*
2. **App in a testing track** — billing cannot be tested on a build that is not
   uploaded. Upload an AAB to **Internal testing** (`flutter build appbundle`).
   The `com.android.vending.BILLING` permission comes from the `in_app_purchase`
   plugin's manifest — do not add it by hand.
3. **Create the subscriptions** — Monetise → Products → **Subscriptions**:
   | Product id | Name | Base plan | Price (India) |
   |---|---|---|---|
   | `mindrace_premium_monthly` | MindRace Premium — Monthly | monthly, auto-renewing | ₹79 |
   | `mindrace_premium_yearly` | MindRace Premium — Yearly | yearly, auto-renewing | ₹649 |
   - Base plan ids: `monthly-autorenew` / `yearly-autorenew` (ids must be lowercase,
     no spaces; they appear in the Play API but not in our code).
   - **Free trial:** 7 days, *one per account* (spec §9) → add an *offer* with a
     7-day free trial on the monthly base plan only. Google enforces "one per
     account"; our copy must not promise more than that.
   - Grace period 3 days, account hold 7 days — default is fine and keeps a parent's
     access while a card is retried.
   - Activate both base plans. An inactive base plan returns **no** `ProductDetails`,
     which is the "no price, no button" state the paywall already handles.
4. **License testers** — Setup → *License testing*: add the Gmail accounts that will
   test. Test purchases are free and renew every ~5 minutes (that is Play's test
   cadence, not a bug).
5. **Real-time developer notifications (optional, needs Blaze)** — Monetise →
   *Monetisation setup* → RTDN via Pub/Sub. Without it we only learn about renewals
   when the app is next opened. Phase 7b.
6. **Refund settings** — Order management is where refunds happen; there is no
   in-app refund button (Play does not allow one). Copy in the app points to
   Play Store → Subscriptions.

---

## 3. Turning it on (the exact switch)

There are three, and all three must agree:

1. `AppConfig.premiumEnabled = true` (this is what removes the "not on sale yet"
   banner and enables the purchase buttons).
2. Product ids in `PremiumPlan` still match Play Console (§2.3).
3. A build uploaded to a track whose testers include your licence accounts.

`AppConfig.premiumEnabled == false` also makes `PremiumLimits` a no-op: every family
keeps 3 children and 20 cards a day. That is deliberate — shipping the ceiling before
the product exists would take something away from a beta family for nothing.

---

## 4. Test plan (do this on a licence tester, in this order)

| # | Step | Expected |
|---|---|---|
| 1 | Fresh install, `premiumEnabled = true`, no purchase | Settings shows "MindRace Premium"; tapping asks for the PIN; paywall shows two plans with **Play's** prices and a 7-day-trial line |
| 2 | Tap Continue on Monthly | Play sheet appears with "test card, no charge"; after confirming, paywall shows "Premium is active until …" within a few seconds |
| 3 | Kill and reopen the app | Still Premium (cache), and no double charge |
| 4 | Add a 4th child | Blocked at 3 with the premium copy, not the generic limit |
| 5 | Learn tab, new cards | Up to 20 new cards, not 5 |
| 6 | Weekly report | Full view: accuracy, games, best day |
| 7 | Play → Subscriptions → Cancel | App keeps Premium until the period end; after that date it drops to free **without** a reinstall |
| 8 | Refund the test purchase in Play Console → Order management | Within one launch, the app drops to free (restore returns nothing) |
| 9 | `premiumEnabled = false` build | No price, no button, "not on sale yet", 3 children still allowed |
| 10 | Airplane mode launch, paid period active | Stays Premium (cache), no error screen |
| 11 | Airplane mode launch, paid period over | Free tier, quietly |
| 12 | Sign out, sign in as another parent on the same phone | Free tier — the cache is cleared on sign-out |
| 13 | A child taps around the Me tab | No purchase entry point anywhere (only Settings → Premium, behind the PIN) |

Automated: `flutter test test/premium test/teacher` (37 cases, 5 files: plan maths, expiry boundaries,
corrupt cache, sign-out, gate limits). Billing itself cannot be unit-tested — Play's
sandbox is the only test for §4 steps 2–8.

---

## 5. Known risks (read before turning the switch on)

| # | Risk | Impact | Mitigation now | Real fix |
|---|---|---|---|---|
| R1 | **Client-side entitlement.** `PremiumStatus` lives in a local prefs file; a modified client can write `active: true`. | A small number of people get premium for free. No money is lost in the other direction: we can never charge someone who did not pay. | Everything premium is cosmetic/UX (children count, cards/day, report depth). Nothing premium grants coins, XP or leaderboard advantage. | **Phase 7b:** verify the purchase token against the Play Developer API in a Cloud Function, store `serverVerified: true`, and gate on that. Schema already has the field. |
| R2 | **No RTDN + no server** means we learn about renewals/refunds only when the app opens. | A refund on an unused device stays "premium" until it is opened. | Restore on every launch. | Phase 7b RTDN + callable. |
| R3 | **Expiry is estimated locally** (`purchase date + period`). A device clock set forward ends access early; set back, it lingers. | Wrong tier on a tampered clock. | The estimate only ever *shortens* on age; Play remains the authority at the next launch. | Phase 7b: server stores `expiresAt` from the Play API. |
| R4 | **`in_app_purchase` code has never run** — the build sandbox has no Play Services and no Android device. | First real run may surface an API detail (e.g. `pendingCompletePurchase` timing). | File is intentionally thin (5 calls), every failure path returns a code instead of throwing. | §4 test plan on a licence tester. Treat step 2 as the code review. |
| R5 | **Prices can drift** between `AppConfig` and Play Console. Play is what the parent pays; `AppConfig` is display only. | Copy could show ₹79 while Play charges ₹99. | UI prefers Play's localised price string; `AppConfig` is the offline fallback. | A pre-release checklist item in this doc: compare both. |
| R6 | **Regional pricing / taxes**: Play may charge a different local amount (and GST) outside the ₹ price. | A Hyderabad parent and a Dubai parent see different numbers. | We never print a price we did not read from Play when the store answers. | Play Console handles tax; nothing to do in the app. |
| R7 | **Refund abuse**: buy → use premium → refund. | A few free months. | Nothing valuable is stored; abuse is invisible at this scale. | Phase 7b entitlement lock + repeat-refund detection (Play's own tooling). |
| R8 | **Play policy**: subscriptions must be cancellable and the app must not imply the child is buying. | Review rejection. | Purchase path is PIN-gated, copy says "for parents", cancel instructions sit on the same screen as the price, no fake urgency, no coin sales. | Keep `docs/05` §13 release gate green. |

**Deliberate non-risks:** we do not store card data (Play does), we do not sell coins
for money, and no child-facing surface can start a purchase. Those three are policy,
not implementation details.

---

## 6. Refund and cancel flow (what a parent actually experiences)

```
Parent taps Manage/cancel  →  Play Store opens on the subscription
   →  Cancel  →  access continues until the paid period ends  →  app drops to free
```

* **Cancel** = Play's own screen. We never build a competing one, and we never show
  "are you sure you want to abandon your child's progress?" (spec §9, dark-pattern
  rules in docs/05 §6).
* **Refund** = Play Console → Order management, by us; or the parent's Play account
  page. Google voids the purchase, our next restore returns nothing, tier drops.
* **Grace period / account hold** keep access while Play retries a card — a
  temporary payment failure must not look like punishment.
* **Partial refunds** are Google's call; the entitlement follows the purchase state,
  not the amount.

---

## 7. What is still missing before this earns money

| Gap | Owner | When |
|---|---|---|
| Payments profile + KYC approved | founder | before any upload with billing |
| Products + 7-day trial created and activated | founder | before step 1 of §4 |
| `premiumEnabled = true` and a store build | engineering | after §4 passes |
| Server receipt verification (R1, R2, R3) | engineering | Phase 7b (needs Blaze) |
| Play Data Safety re-check: "Purchase history" is already declared (policy §3) | founder | with the first billing upload |
| A refund policy page next to `/privacy` and `/delete` | founder | before public launch |
