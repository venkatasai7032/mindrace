# 04 — Brand Guide (v1.0)

**Brand idea:** *A night race on a village track.* Fast, glowing, exciting — but warm and
familiar, not a Silicon Valley fitness app. Your competitor is boredom, not Byju's.

**Personality:** encouraging coach · playful rival · proud Telugu local · honest about effort.

**We are:** energetic, warm, plain-spoken, a little cheeky.
**We are not:** preachy, exam-obsessed, guilt-tripping, "English-only", gamer-bro.

---

## 1. Logo & app icon

### Wordmark
`MindRace` — geometric rounded sans (Baloo Tammudu 2 ExtraBold, -2% tracking), set in
**Ink** on light backgrounds and **White** on indigo.

Signature detail: the **counter of the "R"** is a small checkered-flag wedge; the **dot of
the "i"** is a racing-light dot. One detail only — if both fight for attention, keep the flag.

```
        ██   ██ ██ ███    ██ ██████   ██████   █████  ██████ ███████
        ███ ███ ██ ████   ██ ██   ██  ██   ██ ██   ██ ██     ██
        ██ █ ██ ██ ██ ██  ██ ██   ██  ██████  ███████ ██     █████
        ██   ██ ██ ██  ██ ██ ██   ██  ██  ██  ██   ██ ██     ██
        ██   ██ ██ ██   ████ ██████   ██   ██ ██   ██  ██████ ███████
```
*(type specimen above is indicative — final wordmark to be drawn as SVG, not typed)*

### App icon (48 dp legibility test first)
- **Primary concept:** Puli's head (mascot) in a rounded-square **Turbo Indigo** tile, with a
  thin **Podium Gold** speed arc behind his ear. At 48 px you should see: tiger face + a
  gold swoosh. No text.
- **Alt concept:** a checkered flag folded into a "race track loop" forming an abstract "M".
- Test on a Redmi 9A home screen against WhatsApp/YouTube icons; if it blurs, simplify.
- Adaptive icon: foreground = mascot head (safe zone 66%), background = indigo gradient
  (`#2C2BE8 → #4B3BFF`, 135°).

### Don'ts
No gradients on text. No drop shadows on the wordmark. No mascot + wordmark + tagline in one
icon. No stock "brain with lightning" clip-art (every competitor uses it).

---

## 2. Colour system

Race-night palette: indigo track, orange speed, gold podium. **Indigo is the brand**;
orange and gold are seasonings — never 50% of a screen.

### Core palette

| Token | Hex | Use | Notes |
|---|---|---|---|
| `primary` Turbo Indigo | `#2C2BE8` | primary buttons, active tab, links, progress | white text, 8.2:1 |
| `primaryDark` | `#1B1AA8` | pressed, dark-mode primary | |
| `primaryLight` | `#E8E7FF` | chips, selected row backgrounds | ink text |
| `secondary` Sprint Orange | `#FF6A2B` | streak flame, "energy" accents, urgency | **not** for text on white |
| `accentGold` Podium Gold | `#FFC53D` | coins, badges, trophies, level frames | always with **ink** text |
| `success` Track Green | `#16A34A` | correct answers, completed ticks | pair with a ✓ icon |
| `successText` | `#0F7B3D` | success text on white (AA) | |
| `danger` Flag Red | `#DC2626` | errors, wrong answer | pair with ✕ + text, never colour alone |
| `warning` Amber | `#F59E0B` | offline banner, sync pending | |
| `ink` | `#0B1020` | headings, primary text | 17:1 on white |
| `slate` | `#4A5468` | body text | 8.6:1 |
| `steel` | `#8A93A6` | captions, disabled | 3.5:1 — **not for body** |
| `mist` | `#E6E9F0` | borders, dividers | |
| `cloud` | `#F5F7FB` | app background (light) | |
| `white` | `#FFFFFF` | cards, sheets | |

### Dark theme ("Night Track")
| Token | Hex |
|---|---|
| `bg` | `#0B1020` |
| `surface` | `#151C33` |
| `surfaceAlt` | `#1E2745` |
| `textPrimary` | `#F2F4FA` |
| `textSecondary` | `#A8B0C4` |
| `primary` (dark) | `#7C74FF` |
| `mist` (dark) | `#2A3350` |

Dark mode is **P2** (post-launch) — but tokens exist now so we never hardcode colours.

### Semantic colours that carry meaning
| Meaning | Colour | Must also appear as |
|---|---|---|
| Correct | `success` | ✓ icon + the word "Correct" |
| Wrong | `danger` | ✕ icon + the word "Not this time" (never "Wrong!" alone) |
| Streak | orange→gold gradient `#FF6A2B → #FFB020` | flame icon |
| Coins | gold | coin icon + number |
| Locked | steel | lock icon |

### Level colours (frames, avatar rings)
Rookie `#8A93A6` · Driver `#2C2BE8` · Racer `#00A3FF` · Champion `#FFB020` · Legend
`#FF3D8B` (+ animated shimmer for Legend only).

### Subject colours (icons/chips only — never full-screen backgrounds)
Maths `#2C2BE8` · Science `#16A34A` · Social `#FF8A00` · English `#A855F7` · Telugu
`#FF3D8B` · Reasoning `#0EA5E9`.

---

## 3. Typography

| Role | Font | Why |
|---|---|---|
| Display / headings | **Baloo Tammudu 2** (700, 800) | rounded, friendly, and it has a **real Telugu** face — one family for both scripts |
| Body (Latin) | **Inter** (400, 500, 600) | best-in-class legibility at 14 sp on low-DPI screens |
| Body (Telugu) | **Noto Sans Telugu** (400, 600) | correct conjuncts, tall ascenders, readable at 15 sp |
| Numbers (timers, score, coins) | **Inter tabular** (`fontFeatures: [FontFeature.tabularFigures()]`) | stops the timer jittering |

### Type scale (sp, before system text scaling)
| Token | Size / line-height | Use |
|---|---|---|
| `display` | 40 / 1.15 | streak number, celebration score |
| `h1` | 28 / 1.25 | screen title |
| `h2` | 22 / 1.3 | section header |
| `h3` | 18 / 1.35 | card title |
| `body` | 15 / 1.45 (Telugu 1.6) | default |
| `bodyStrong` | 15 / 1.45, w600 | emphasis |
| `caption` | 12 / 1.4 | helper text, never the only source of meaning |

**Rules**
- Telugu line-height +15% vs Latin (conjuncts need air). Never reuse a Latin line-height for Telugu.
- Never below 12 sp. Body minimum 15 sp for Class 6 readability.
- Max 60 characters per line in reading screens (technique detail).
- Weight, not colour, carries emphasis in body text.
- **Font size:** Baloo Tammudu 2 + Inter + Noto Sans Telugu regular/semibold ≈ 1.2–1.8 MB.
  Flutter does **not** subset fonts. Use `fonttools pyftsubset` on Noto Sans Telugu
  (Telugu + Latin + basic punctuation, drop unused weights) and ship 2 weights max.
  Target: total font payload **< 700 KB**. Measure it in Phase 1 with `flutter build apk --analyze-size`.

---

## 4. Mascot: **Puli** 🐯

> *"Puli" = tiger in Telugu.* A young tiger cub who races his own best time every day.
> He is the child's training partner, not a teacher and not a clown.

### Name options
| Name | Meaning | Verdict |
|---|---|---|
| **Puli** | tiger (Telugu) | ✅ recommended — short, local, ownable, easy for a 10-year-old to say |
| Nova | star/rocket | safe, generic, less local |
| Zippy | speedy | cute but babyish for a 15-year-old |

### Personality
- 70% coach, 30% goofy younger brother.
- Celebrates effort loudly, never mocks a score.
- Gets tired and takes breaks (models healthy behaviour — he naps, drinks water, stretches).
- Never angry, never scary, never shows fangs.

### Visual spec
| Attribute | Spec |
|---|---|
| Age read | 10–12 years old (a peer, not a baby) |
| Body | chubby cub, short legs, big head (head ≈ 1/3 of height), 2.5-head proportions |
| Coat | warm orange `#FF8A3D` base, cream muzzle/belly `#FFF3E0`, stripes in deep indigo `#1B1F4B` (not black — ties to palette) |
| Eyes | large, round, warm brown, thick upper lid for expression; **no sclera-only angry eyes** |
| Gear | indigo racing headband **+** goggles pushed up on forehead (never covering eyes) |
| Tail | long, expressive, ends in an indigo tuft; used for emotion (up = excited, wrapped = shy) |
| Pose library | sprinting · cheering (arms up) · thinking (paw on chin) · sleepy (nightcap) · pit-stop mechanic (wrench) · podium (trophy) · thumbs-up · sad-but-kind (streak lost) |
| Outline | 4 px rounded stroke, slight offset shadow, flat shading + 1 soft highlight |
| Style | flat vector with 2-stop gradients, no photorealism, no 3D render, no AI-glossy fur |

### Expression sheet (must exist before Phase 2 UI)
`happy`, `super-happy`, `thinking`, `oops`, `sleepy`, `determined`, `proud`, `sympathetic`.
8 expressions × 3 poses = 24 assets, exported as **SVG → optimized**. Budget ≤ 25 KB per asset,
total ≤ 600 KB. Anything animated ships as **Rive** (not Lottie) with a ≤ 120 KB file.

### Concept reference
![Puli concept v1](assets/puli-concept.png)

*Concept v1 — generated mood reference only, **not** final art. What works: the headband +
goggles-on-forehead read, indigo stripes, oversized head, track perspective. What must change
before production: visible fang (Puli never shows fangs), slightly glossy shading (target is
flat 2-tone), and the tail tuft needs to be indigo. Re-draw as clean SVG with a human artist
using this as the brief — do not ship AI-generated art in the app (consistency across 24 poses
and Play Store quality both suffer).*

### Art-direction prompt (for concepting only — final art must be human-drawn/SVG)
> Friendly young Indian tiger cub mascot for a children's study app, flat vector illustration,
> chubby proportions with a big head, warm orange fur with deep indigo stripes, cream muzzle
> and belly, large warm brown eyes, indigo racing headband and goggles pushed up on the
> forehead, running pose on a stylised race track, clean rounded outlines, simple two-tone
> shading, bright indigo-and-orange palette, no text, centered, plain background, children's
> book quality, not 3D, not realistic.

### Mascot rules
- ✅ Puli is always **beside** the child, never above them (no pointing-down finger).
- ✅ Puli can lose too — he shows his own "personal best" board.
- ❌ Never sad-face the child for a wrong answer. Use `thinking` + a hint, not `sympathetic`.
- ❌ Never in an ad. Ads and Puli do not share a screen.
- ❌ Never used as a purchase nudge ("Puli will be sad if you don't subscribe").

---

## 5. Iconography & illustration

- **Icons:** Lucide/Material Symbols Rounded, 2 px stroke, 24 px grid, rounded caps.
  Custom icons only for: streak flame, coin, lap ring, pit stop, lifeline (50-50/skip/hint).
- **Illustration style:** flat, 2–3 colours, thick rounded outlines, no gradients on faces,
  no realistic hands. Reuse the mascot's palette so the app feels like one world.
- **Empty states** always get a Puli illustration + one sentence + one button.
- **Never** use emoji as the primary icon for a function (rendering differs per device).

---

## 6. Layout, shape, depth

| Token | Value |
|---|---|
| Base spacing unit | 4 dp (scale: 4, 8, 12, 16, 20, 24, 32, 40, 48) |
| Screen padding | 16 dp horizontal (20 dp on tablets) |
| Card radius | 20 dp (large), 14 dp (small chips), 12 dp (inputs) |
| Button height | 52 dp primary, 44 dp secondary, min width 120 dp |
| Card elevation | 0 dp + 1 dp `mist` border (light), no heavy shadows |
| Bottom sheet radius | 28 dp top corners, drag handle 4×40 dp |
| Bottom nav height | 64 dp + safe area |
| Grid | single column, max content width 560 dp on tablets |

Depth comes from **colour contrast and borders**, not shadows — shadows look muddy on cheap
LCD screens and cost GPU on old Adreno GPUs.

---

## 7. Motion

| Interaction | Duration | Curve |
|---|---|---|
| Button press / ripple | 120 ms | `easeOut` |
| Screen transition (tab) | 200 ms | `easeOutCubic` (fade-through) |
| Card → detail (shared axis) | 280 ms | `easeInOutCubic` |
| Reward/coin count-up | 400 ms | `easeOutBack` (once, no loop) |
| Lap complete celebration | 1,800 ms max | staged: ring fills → confetti → mascot |
| Level up | 2,400 ms, dismissible | full-screen allowed **once** per level |

**Hard rules:** nothing loops forever except a slow (≥ 3 s) mascot idle blink; animations
must run at 60 fps on a Redmi 9A or they get cut; "Reduce motion" replaces all of the above
with a 120 ms fade; never animate more than 2 properties at once on the home screen.

---

## 8. Sound & haptics

| Event | Sound | Haptic |
|---|---|---|
| Task tick | short "pit-stop click" 80 ms | `selectionClick` |
| Correct answer | rising two-note "rev" 250 ms | `lightImpact` |
| Wrong answer | soft low "thud" 150 ms (**not** a buzzer) | `lightImpact` |
| Lap complete | checkered-flag whoosh + crowd 900 ms | `mediumImpact` |
| Level up / badge | fanfare 1,200 ms | `heavyImpact` |
| Timer last 5 s | tick, 60 ms, once per second | none |

All sounds ≤ 45 KB, mixed at −14 LUFS, and **off** if the device is on silent or the user
disabled them. No music loops in v1 (battery + annoyance + licensing).

---

## 9. Tone of voice (Tenglish, but purposeful)

We speak the way a supportive elder cousin speaks: Telugu warmth, English technical words.

| Moment | ✅ Say | ❌ Never say |
|---|---|---|
| Streak at risk | "Ninna 12 days chesav. Ee roju 10 minutes — streak safe." | "Don't lose your streak! You'll regret it." |
| Wrong answer | "Close! Idi correct answer. Explanation chudu — next time easy." | "Wrong! You failed this question." |
| Paywall | "Premium gives unlimited quizzes and a full parent report. ₹79/month." | "Unlock your child's full potential before it's too late!" |
| Parent report | "Sruthi completed 6 laps. Science is strong; Mensuration needs 15 min." | "Your child is behind 78% of students." |
| Comeback | "Pit stop over. Engine still warm — start a new lap." | "You broke your streak. All that work is gone." |
| Share/leaderboard | "You're in the top 15% of Class 7 this week." | "You are rank 4,182 of 4,300." |

**Banned words:** fail, loser, behind, disappointed, only, last chance, hurry, expensive,
"your parents will be sad". If a string contains a number that could shame, add a frame that
gives the child a next action.

**Language policy:** decide Telugu/English at the *string* level, not the sentence level.
Telugu UI uses Telugu nouns for everyday things (రోజు, పరుగు, నక్షత్రం) and keeps exam terms in
English (quiz, score, revision, syllabus) because that's how students actually talk.

---

## 10. Accessibility & inclusion

- Contrast AA everywhere (body 4.5:1) — verified against the token table above, re-verify
  after any palette change.
- Never colour-only meaning (✓/✕ + text).
- Full support for system text scale to **200%** without clipping (test every P0 screen).
- Reduce-motion + high-contrast modes in Settings from Phase 2.
- Screen-reader labels on every interactive element (`Semantics`), especially the lap ring
  ("2 of 3 tasks done").
- No reliance on precise timing for rewards (timer is generous: 45/35/30 s).
- Works on 5" 720p screens and on 2 GB RAM devices; no feature requires > 100 MB storage.

---

## 11. Brand asset checklist (before Play Store submission)

| Asset | Spec | Status |
|---|---|---|
| Wordmark (SVG + PNG @1x/2x/3x) | light + dark + mono | ⏳ |
| App icon | 512×512 PNG + adaptive foreground/background | ⏳ |
| Play feature graphic | 1024×500, mascot + tagline, no text at edges | ⏳ |
| Screenshots | 6 phone (1080×1920) — Track, Quiz, Games, Learn, Leaderboard, Parent report | ⏳ |
| Telugu screenshots | 3 more with Telugu UI | ⏳ |
| Mascot expression sheet | 8 expressions × 3 poses | ⏳ |
| Empty-state illustrations | 6 | ⏳ |
| Share card template | 1080×1080 (level up, streak, badge) | ⏳ |
| Sound pack | 6 files | ⏳ |

---

## 12. Naming & trademark risk (do this before you print anything)

"MindRace" is used by an existing psychology research game and may exist in Indian EdTech
listings. **Do not** spend on logo/print/packaging until:
1. a TM search on the Indian TM Registry for "MindRace" in classes **9, 16, 41, 42** is done,
2. `mindrace.in` / `mindrace.app` / `@mindrace` handles are checked,
3. a lawyer confirms freedom to operate in India.

Backup names that keep the race metaphor without the crowding: **LapUp**, **MindLap**,
**RaceReady**, **PuliLap** (mascot-led, very local, likely cleaner). See
`07-open-decisions.md` #1.
