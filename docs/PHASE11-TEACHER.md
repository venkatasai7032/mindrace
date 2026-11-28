# Phase 11 — Teacher dashboard: design only, and why it must stay off for now

**Status:** `AppConfig.teacherEnabled = false`. There is a read-only screen and a pure
model in the repo; there is **no route** to it, **no Firestore rule** for teacher
access, and **no consent flow**. Enabling any of those before the consent flow exists
would be processing children's data for a second purpose without permission.

Code that exists: `lib/features/teacher/domain/teacher_class_report.dart` (pure,
tested) and `presentation/class_report_screen.dart` (renders "not switched on").

---

## 1. What a teacher should be able to see

The smallest view that answers *"who needs help this week?"*:

| Show | Because |
|---|---|
| Racer alias (or `Racer 3` if the parent did not allow alias sharing) | the teacher needs to match a face to a line without knowing a real name |
| Class level | the roster is a class |
| Active days in the last 7 | the habit is the product |
| Laps completed in the last 7 | effort, not marks |
| A flag on ≤ 2 active days | the only actionable signal |

**Never show:** real name, parent email/phone, address, per-minute activity, answers to
individual questions, messages, or a ranking of children against each other. A teacher
gets a roster, not a surveillance console. (Same rule as the parent report: it answers
"did the habit stick?", never "where was the child?")

What it deliberately is **not**: a grading tool. We do not compute marks, and we do not
let a teacher write anything into a child's record.

---

## 2. Data access model

```
schools/{schoolId}                     ← created by MindRace staff, never by the app
  name, city, createdAt, status: 'pilot' | 'active' | 'ended'

schools/{schoolId}/staff/{uid}         ← who may read this school's roster
  role: 'teacher' | 'admin', classLevels: [6,7,8], addedBy, addedAt

parents/{uid}/children/{childId}
  ...
  school: {                            ← NEW (not written yet)
    schoolId, teacherVisible: true,   ← the parent's explicit opt-in, per child
    consentedAt, consentVersion
  }
```

The teacher's query is therefore *derived from consent*, not from a class list we hold
centrally:

```
laps where schoolId == <teacher's school>
     and dateKey >= last-7-days
     order by childId, dateKey
```

`laps` documents gain two fields in this phase (not yet written, not yet in rules):
`schoolId` and `teacherVisible` — both copied from the child document at write time so
the rules can decide a **single-document** read, and so a teacher query never has to
read `parents/{uid}/children/*` at all.

### Why the copy exists

Firestore rules are evaluated per document and cannot join. If access depended on a
child document, every read would need a second lookup the teacher is not allowed to
make. Mirroring two booleans into the lap document keeps the rule local, the query
provably safe (`where schoolId == resource.schoolId`), and the cost at one read per
lap per teacher per week.

**Cost:** a 40-student class × 7 days = 280 reads per teacher per week. On the Spark
free tier that is ~70 teacher views a day before quota matters — fine for a pilot,
not for a school-wide rollout on Spark.

---

## 3. DPDP and Play Families implications (the reason this is not on)

| Issue | Detail | Consequence |
|---|---|---|
| **Purpose limitation** | The parent consented to MindRace showing *them* their child's week. A teacher seeing it is a **new purpose** — DPDP §6 needs a fresh, specific consent per child. | A per-child toggle, off by default, in the parent's privacy screen, with its own consent version. Not a school-level switch. |
| **Child data** | DPDP treats under-18 data as children's data; the Rules 2025 children provisions bite from **13 May 2027** (verifiable parental consent, no behavioural tracking or targeted ads). | We already have none of those things; keep it that way and record it in the DPDP audit trail. |
| **Who is the fiduciary** | The school may argue *it* is the fiduciary and MindRace is a processor. That changes the DPA, the breach-notification path and the retention period. | **Legal question, not an engineering one.** Do not ship teacher access before it is answered in writing. |
| **Withdrawal** | A parent must be able to revoke teacher visibility in ≤ 2 taps, and the teacher view must lose access **immediately**. | Rules read `teacherVisible`; a revoked child simply stops appearing. No cache allowed in the teacher surface. |
| **Play console** | A teacher surface does not change the target audience (children), but it does add "other users can see your data" to the Data Safety form. | Update `docs/05` §7 and the Data Safety answers in the same release. |
| **Audit** | A teacher reading a child's record should be provable after the fact. | `schools/{id}/accessLog/{eventId}` written by a Phase 7b callable; client-side logging is not trustworthy. |

---

## 4. Rules sketch (**do not deploy yet**)

This is the shape, not a patch — it is deliberately absent from `firestore.rules`
because deploying it without §3 answered would be a breach, not a feature.

```
function teacherSchoolId() {
  // one lookup: schools/{schoolId}/staff/{uid}
  return get(/databases/$(database)/documents/schools/$(request.auth.token.schoolId))
           .data.schoolId;   // set by a callable at onboarding, never by the client
}

match /laps/{lapId} {
  // existing parent read stays exactly as it is …
  // … and a teacher may read a lap only when the parent opted in:
  allow read: if signedIn()
    && resource.data.teacherVisible == true
    && resource.data.schoolId == teacherSchoolId()
    && request.auth.token.schoolStaff == true;
}
```

Hard requirements for that rule to be safe:

1. `schoolId` and `teacherVisible` are **only** writable by a callable (custom claims),
   never by the Family client — otherwise a parent-side bug could leak a child.
2. `request.auth.token.schoolStaff` is set by Admin SDK, not by the app.
3. The teacher query must be **provable** by the rule: `where('schoolId', '==', schoolId)`
   and `where('teacherVisible', '==', true)` in the same query.
4. No teacher access to `parents/*` at all — not even the child document. Aliases come
   from the mirrored `alias` field on the lap document.
5. `schools/*` itself is read-only to staff and written by staff only.

---

## 5. What is built, and what is missing

| Built | Missing before `teacherEnabled = true` |
|---|---|
| `TeacherClassReport` / `TeacherRosterEntry` — pure aggregation over the same `WeeklyReport` the parent sees (4 unit cases) | the per-child consent toggle in the parent's Privacy screen + consent record |
| `ClassReportScreen` — renders "not switched on" while the flag is false | a school/staff onboarding flow (invite, role, class levels) |
| `teacherEnabled` kill switch in `AppConfig` | the rules above + custom claims + the callable that writes the two mirrored fields |
| Design of the access model (§2) and the rules sketch (§4) | a DPA with the school, and the fiduciary question answered |
| — | an access log (callable), and a revocation test: parent revokes → the next teacher query returns nothing |

**Effort estimate once the legal answer exists:** consent toggle 1 day, school/staff
onboarding 2 days, callable + claims + rules 2 days, teacher UI polish 2 days,
audit log 1 day. **Do not start it before the legal answer.**

---

## 6. Why not just enable it for a pilot and see?

Because "we will add consent later" is exactly how a child's data ends up in a school's
hands without permission, and it would be visible in the very first audit. The pilot is
not worth that: the parent report already gives a parent everything they need, and a
teacher can be shown a **printed aggregate with no aliases** (participation rate, laps
total) from `TeacherClassReport` without any child-level access at all. If a school
pilot must start early, start there — anonymous aggregates, no child-level view, no new
rules.

---

## 7. Open questions for the founder / lawyer

1. In the school contract, is the school the Data Fiduciary and MindRace the Processor?
   (Decides the DPA, the retention period, and who answers a parent's request.)
2. Does a school's own consent (an admission form) count as the parent's permission?
   **Assume no** until a lawyer says yes in writing.
3. Should the teacher see the alias at all, or only `Racer 3`-style labels? (Aliases are
   chosen by a child; children reuse them.)
4. How long after a school ends the contract do we keep `schoolId` on laps? (Retention
   schedule, `docs/05` §7.)
5. Who pays for the reads — the school (`₹150–250/student/year`, spec §12) covers the
   Blaze cost; confirm the unit economics before a 300-student pilot.
