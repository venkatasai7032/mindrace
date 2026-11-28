# Phase 8 — Content pipeline (validate, version, refresh without an app update)

**Goal:** content (habits, questions, cards) can grow and be corrected **without
shipping a new APK**, and a broken content file can never reach a child's phone.

What this phase does **not** do: author 500 questions. That is editorial work
(human review, Telugu proof-reading). This phase builds the machine that reviews
and publishes it — the gate every question has to pass.

---

## 1. What is in this phase

| Piece | Where | Notes |
|---|---|---|
| Content validator + manifest writer | `tool/build_content.py` | runnable offline, exits non-zero on any problem |
| Manifest | `assets/content/manifest.json` | version + sha256 per file (regenerate with the tool) |
| Manifest model | `lib/core/content/content_manifest.dart` | pure Dart, 5 unit tests |
| Remote source | `lib/core/content/content_source.dart` | `dart:io` HttpClient, 3 s timeout, no new package |
| Safe loader | `lib/core/content/content_loader.dart` | bundled first, remote only if it parses (7 unit tests) |
| Wiring | quiz bank, flashcard deck, daily tasks | one `contentSourceProvider` switch |
| Config | `AppConfig.contentBaseUrl` | empty = offline only (today's default) |
| Tests | `test/content/*` | 12 cases |

---

## 2. The pipeline

```bash
# 1. edit any file in assets/content/
python3 tool/build_content.py --check     # validate only (CI, pre-commit)
python3 tool/build_content.py             # validate + rewrite manifest.json
python3 tool/build_content.py --bump      # validate + version + 1  (before upload)

# 2. publish (once Hosting is set up)
firebase deploy --only hosting            # serves assets/content/ as static files
# 3. point the app at it
#    AppConfig.contentBaseUrl = 'https://<project>.web.app/content/'
```

The validator checks, per file:

| File | Rules |
|---|---|
| `daily_tasks.json` | ≥ 10 habits, unique ids, `en`/`te` with `title` + `why`, emoji present |
| `questions.json` | ≥ 15, unique ids, 4 **distinct** options per language, `correct` 0–3, difficulty 1–3 with ≥ 5 per tier, class 6–10, `q`/`explain`/`hint` in both languages |
| `flashcards.json` | ≥ 6, unique ids, front + back in both languages, ≥ 2 subjects, class 6–10 |

Every rule mirrors a validator already running in the app — if the tool passes,
the app cannot reject the file.

---

## 3. How a child's phone uses it

```
bundled content  ──parse──►  fallback object  ──────────────►  UI
       │                          ▲
       └── remote fetch (3 s) ────┘  only if it parses
```

* `contentBaseUrl` empty (today): zero network, zero risk, bundled only.
* URL set: one fetch per file per app launch, 3-second cap, then the bundled
  copy.
* **A remote payload that fails to parse is thrown away silently.** A half-uploaded
  CDN file cannot empty a child's quiz ladder or daily habits.
* The bundled copy always parses (it is covered by the unit tests), so the
  worst case is "the app behaves exactly like the last release".

---

## 4. Why not download-on-first-run?

Because the first run is where we lose people, and because a child in a village
with one bar of signal must get a full app. Bundled-first also means the content
works in airplane mode, in a school with no wifi, and after a 3-month gap.

---

## 4b. Drafts: content nobody has checked yet

Every question may carry `reviewStatus`:

| Value | Meaning | Served to a child? |
|---|---|---|
| `reviewed` (or the field missing) | a subject teacher has read it | **yes** |
| `draft` | written, fact-checked by the author only | **no** |

`AppConfig.showDraftQuestions = false` is what enforces that: `QuizBank` parses and
validates every question (a broken draft would still ship in the bundle) and then
drops the drafts before the ladder is built. `tool/build_content.py` enforces the
minimums on **reviewed** questions only — so adding 100 drafts can never make the
live quiz look healthier than it is.

Today: **45 reviewed + 100 draft**. Marking a question reviewed is a content action,
not a build flag: replace `"reviewStatus": "draft"` with `"reviewed"` (or delete the
line), run `python3 tool/build_content.py --bump`, deploy.

Who reviews: a Telugu-speaking teacher of that class band. What they check:
1. the answer is right (`correct` index),
2. the Telugu reads naturally, not like a translation,
3. the explanation teaches something, and the hint does not give the answer away,
4. the class level matches what the syllabus actually covers.

## 5. Growing the content (the honest part of the roadmap row)

| Roadmap target | Today | What is needed |
|---|---|---|
| 30 daily habits | 10 | write + Telugu review; the picker already handles any pool size ≥ 3 |
| 500 questions | 45 reviewed + 100 drafts | drafts exist for classes 6–10 and are hidden until a teacher marks them reviewed; 355 more still to write |
| 100 tips / techniques | 3 (in-app) | a `tips.json` file + a list screen — the loader pattern is identical |

The **pipeline** is done: adding a question is "edit JSON, run the tool, deploy
hosting, bump the manifest". The remaining work is content, and content needs a
Telugu-speaking subject reviewer before it goes to children.

---

## 6. How to test on your laptop

### 6.1 Automated

```bash
flutter test test/content      # 12 cases
flutter test                   # all 231
python3 tool/build_content.py --check
```

Highlights: a remote payload that is not valid JSON falls back to the bundled
copy; a *bundled* payload that does not parse still throws (a real bug must not
be hidden); the manifest round-trips; junk manifest entries are ignored.

### 6.2 Prove the gate works (2 minutes)

```bash
python3 - <<'PY'
import json, pathlib
p = pathlib.Path('assets/content/questions.json')
d = json.loads(p.read_text(encoding='utf-8'))
d['questions'][0]['options']['te'] = d['questions'][0]['options']['te'][:3]   # 3 options
p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding='utf-8')
PY
python3 tool/build_content.py --check     # must fail, naming the question id
git checkout assets/content/questions.json
```

### 6.3 Prove the remote path (optional, needs Hosting)

1. `firebase deploy --only hosting` (serve `assets/content/`).
2. Set `AppConfig.contentBaseUrl` to the Hosting URL, rebuild, run.
3. Change one question's text on hosting → the app shows the new text on the
   next launch.
4. Upload broken JSON → the app keeps showing the bundled questions, no crash.

---

## 7. Common errors → fixes

| Symptom | Cause | Fix |
|---|---|---|
| `tool/build_content.py` says "difficulty 3 needs at least 5" | a tier is too thin for one 5-question segment | add questions to that tier |
| App shows old questions after a deploy | manifest version not bumped / app cached | `--bump`, redeploy, relaunch |
| Content loads slowly on first open | `contentBaseUrl` set but network is bad | expected: 3 s cap, then bundled content |
| `HttpClient` exception on an emulator | no network permission or cleartext HTTP blocked | use HTTPS for the host URL |

---

## 8. Cost

Hosting bandwidth is free at this size (Spark tier), and the app fetches a file
at most once per launch per file — 3 files, ~60 KB total. Offline children fetch
nothing.
