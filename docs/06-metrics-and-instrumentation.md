# 06 — Metrics & Instrumentation

Phase 7 implements this; Phase 2 must already emit `lap_*` events, because retention data
you didn't collect in week 4 cannot be recovered in week 12.

> Privacy constraint (`05-compliance` §4): **no ad ID, no device fingerprint, no cross-session
> behavioural profile, no user-level export to any ad platform.** Every event below is a
> product-functionality event. `child_id_hash` = SHA-256(childId + rotating salt) — one-way,
> salted, re-hashed monthly so long-term tracking of one child is impossible by design.

---

## 1. North Star and the three levers

**North Star: WLAS — Weekly Laps Completed per Weekly Active Student.** Target ≥ 3.5 (month 3),
≥ 4.5 (month 6). A "lap" is the only unit that means *"this child studied today"*.

```
WLAS = laps_completed(this week) / weekly_active_students
```

Levers (in priority order):

```
        ┌───────────────────────┐
        │  Activation           │  first lap completed within 24 h of install  (target ≥ 35%)
        └──────────┬────────────┘
                   ▼
        ┌───────────────────────┐
        │  Habit                │  D7 retention (≥ 28%), median streak (≥ 6)
        └──────────┬────────────┘
                   ▼
        ┌───────────────────────┐
        │  Learning (trust)     │  accuracy trend, parent report opens → renewal
        └──────────┬────────────┘
                   ▼
        ┌───────────────────────┐
        │  Revenue              │  free→premium 4%, MRR, 12-month churn < 45%
        └───────────────────────┘
```

---

## 2. Metric definitions (write these down so nobody argues later)

| Metric | Formula | Notes |
|---|---|---|
| **Activation** | child with ≥ 1 `lap_complete` within 24 h of `onboard_complete` | the "aha" moment |
| **DAU / WAU / MAU** | distinct `child_id_hash` firing `app_open` | child-level, not device-level |
| **Stickiness** | DAU / MAU | target ≥ 0.25 by month 3 |
| **D1 / D7 / D30** | of children who activated on day 0, % active on day 1 / 7 / 30 (window ±1 day) | cohort by activation week |
| **Lap completion rate** | `lap_complete` / (`lap_open` with ≥1 task) | target 30% → 45% |
| **Partial-lap rate** | laps with 1–2 components done / laps started | if > 60%, the loop is too long |
| **Median streak** | median `streak.current` among DAU | if < 3, habit isn't forming |
| **Quiz completion** | `quiz_end{status != abandoned}` / `quiz_start` | measure abandonment per question index |
| **Quiz accuracy** | correct / answered, by class and subject | feeds content QA + parent report |
| **Learn engagement** | `srs_session_end` per WAU | target ≥ 0.8 |
| **Free → premium** | `purchase_success` / parent accounts | 4% by month 6 |
| **Trial → paid** | paid after 7 days / trial starts | target ≥ 35% |
| **Parent report open** | `report_view` / reports sent | target ≥ 40% |
| **Coin inflation** | coins spent / coins earned (weekly) | target 0.8–1.0; < 0.6 = dead economy |
| **Content smell** | questions with correct-rate < 15% or > 95% after 200 attempts | retire |
| **Support load** | tickets / 1,000 DAU | target < 2 |

---

## 3. Funnel (track exactly this)

```
Install ─► app_open ─► audience_gate(parent) ─► signup_success ─► consent_accept
   │          100%            88%                   70%              65%
   ▼
child_create ─► onboard_complete ─► lap_open ─► lap_complete ─► day-2 open
     62%              55%              45%           35%            18%
```

Drop-off alarms (Slack/email alert in Phase 7):

| Alarm | Threshold | Likely cause |
|---|---|---|
| `consent_view → consent_accept` < 55% | daily | notice too long/scary, or Telugu copy bad |
| `signup_start → signup_success` < 60% | daily | OTP/email deliverability |
| `child_create → lap_open` < 60% | daily | onboarding too long, or first-run confusion |
| `lap_open → lap_complete` < 15% | daily | quiz too hard/slow, task list confusing |
| `purchase_start → purchase_success` < 70% | daily | Play Billing config / parent gate friction |

---

## 4. Event taxonomy (implement in Phase 2, complete by Phase 7)

**Common properties (every event):**
`child_id_hash`, `class_level`, `medium`, `is_premium`, `app_version`, `platform`, `screen`,
`session_id` (ephemeral, per app launch), `network` (`wifi|4g|2g|offline`), `device_tier`
(`low|mid|high` from RAM), `event_ts` (server-assigned when analytics runs server-side).

**Names are `object_action`, snake_case, no spaces, no PII in names or values.**

| Area | Events |
|---|---|
| App/session | `app_open` `app_background` `app_exception` `offline_entered` `update_required` |
| Onboarding | `welcome_view` `lang_select` `audience_gate` `signup_start` `signup_success` `otp_result` `consent_view` `consent_accept` `consent_withdraw` `child_create` `notif_rationale_view` `notif_permission_result` `onboard_complete` |
| Track/lap | `lap_open` `task_complete` `task_confirm_parent` `lap_progress` `lap_complete` `streak_broken` `pitstop_used` `comeback_bonus` |
| Quiz | `quiz_start` `quiz_question_view` `quiz_answer` `quiz_lifeline_use` `quiz_pitstop_action` `quiz_end` `quiz_review_open` `quiz_resume` |
| Games | `game_start` `game_end` `game_retry` |
| Learn | `technique_view` `flashcard_deck_open` `flashcard_review` `srs_session_end` |
| Social/race | `lb_view` `lb_privacy_toggle` `race_lobby_view` `race_start` `race_end` `race_badge` |
| Money | `paywall_view` `purchase_start` `purchase_success` `purchase_fail` `restore_success` `subscription_cancel` |
| Parent | `parent_gate_result` `parent_zone_open` `report_view` `export_request` `delete_request` |
| Content QA | `question_flag` `content_report` |

**Key event payloads**

```jsonc
// lap_complete
{ "lap_id_hash": "...", "tasks_done": 3, "quiz_score": 150, "game_done": true,
  "streak_day": 12, "xp_earned": 205, "coins_earned": 48, "minutes_in_app": 11,
  "time_since_open_sec": 640, "source": "track" }

// quiz_answer
{ "q_num": 7, "segment": 2, "subject": "science", "difficulty": 2,
  "correct": true, "ms": 8400, "lifeline": null, "streak_of_correct": 3 }

// quiz_end
{ "status": "won|banked|champion_exit|lost|abandoned|expired",
  "score": 150, "correct": 9, "questions_seen": 15, "time_sec": 260,
  "lifelines_left": 1 }

// paywall_view
{ "source": "parent_zone|flashcards|quiz_limit|game_limit", "plan_shown": "monthly_79" }
```

**Rules:** no free text in event values (except `content_report` reason, which is an enum);
never send nickname, email, phone, or question text; sample heavy events at 100% until 5k DAU,
then 25% for `quiz_question_view` only.

---

## 5. Where the data lives

```
Client → AnalyticsService (single wrapper, one place to enforce privacy)
   │
   ├─ (v1) Cloud Function `logEvent` → BigQuery (streaming insert) + aggregate counters
   └─ (v2, if approved) GA4 export → BigQuery

BigQuery dataset: mindrace_analytics
  events            (raw, partitioned by event_date, 14-month partition expiry)
  dim_children      (hashed child id, class, medium, cohort_week — no PII)
  agg_daily         (materialised: DAU, laps, activation, retention)
  agg_weekly        (WLAS, streaks, premium)
```

**Why not just GA4?** DPDP concerns (§4 above) + we need SQL joins to our own ledgers
(`pointEvents` export) for economy and content quality. A thin `logEvent` function also lets
us **hard-block** any event carrying forbidden properties.

**Firestore mirror (cheap dashboards):** `metricsDaily/{date}` with ~30 counters, written by a
nightly aggregation function. The founder's dashboard reads 7 docs, not a warehouse.

---

## 6. Dashboards (build 4, not 40)

| Dashboard | Audience | Cards |
|---|---|---|
| **1. Pulse (daily)** | founder | DAU, new installs, activation %, laps today, crash-free %, alarms |
| **2. Habit (weekly)** | founder + PM | D1/D7/D30 cohort heatmap, WLAS, streak distribution, partial-lap rate, notification opt-out % |
| **3. Learning (weekly)** | content lead | accuracy by subject/class, hardest topics, questions to retire, SRS adherence |
| **4. Money (monthly)** | founder | MRR, free→premium, trial→paid, churn, ARPPU, school pipeline |

If a metric is on a dashboard and nobody would make a decision from it, delete it.

---

## 7. Sample queries (BigQuery, Phase 7)

```sql
-- D7 retention by activation cohort (child-level, hashed)
WITH activation AS (
  SELECT child_id_hash, DATE(MIN(event_ts)) AS d0
  FROM `mindrace_analytics.events`
  WHERE event_name = 'lap_complete'
  GROUP BY child_id_hash
),
activity AS (
  SELECT DISTINCT child_id_hash, DATE(event_ts) AS d
  FROM `mindrace_analytics.events`
  WHERE event_name = 'app_open'
)
SELECT a.d0 AS cohort,
       COUNT(DISTINCT a.child_id_hash) AS activated,
       COUNT(DISTINCT IF(act.d = DATE_ADD(a.d0, INTERVAL 7 DAY), a.child_id_hash, NULL)) AS d7,
       SAFE_DIVIDE(COUNT(DISTINCT IF(act.d = DATE_ADD(a.d0, INTERVAL 7 DAY), a.child_id_hash, NULL)),
                   COUNT(DISTINCT a.child_id_hash)) AS d7_rate
FROM activation a
LEFT JOIN activity act USING (child_id_hash)
GROUP BY cohort
ORDER BY cohort DESC;

-- WLAS for the current ISO week
SELECT SAFE_DIVIDE(COUNTIF(event_name = 'lap_complete'),
                   COUNT(DISTINCT IF(event_name = 'app_open', child_id_hash, NULL))) AS wlas
FROM `mindrace_analytics.events`
WHERE event_date BETWEEN DATE_TRUNC(CURRENT_DATE(), WEEK(MONDAY))
                     AND CURRENT_DATE();
```

---

## 8. Guardrail metrics (the ones that page you)

| Guardrail | Threshold | Why |
|---|---|---|
| Crash-free sessions | < 99.0% | Play rating dies first |
| ANR rate | > 1.0% | low-end devices |
| `submitAnswer` p95 latency | > 800 ms | quiz feels broken |
| Cold start p95 | > 3.0 s | abandonment before the lap |
| Notification opt-out | > 25% in a week | we're being spammy |
| Support tickets | > 5 / 1,000 DAU | something is confusing |
| Content flags | > 0.5% of questions answered | quality issue |
| Coin inflation | outside 0.6–1.1 | economy bug or exploit |

---

## 9. What NOT to measure (and why)

- **Time in app as a success metric.** It's a study app for children; "more minutes" is an
  anti-goal. Track it as a *guardrail* (nudge after 45 min), never as growth.
- **Per-child behavioural profiles** for personalisation beyond class/medium/accuracy —
  DPDP §9(3) risk, and unnecessary.
- **Leaderboard rank of individual children** in dashboards — aggregate distributions only.
- **Ad revenue per child** — we're not building that business.
