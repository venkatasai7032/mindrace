"""Goal-pack validator for MindRace V2.

Design: docs/V2-JOURNEYS.md §1.5 (rules V1–V15).

This module is imported by `tool/build_content.py` and also runnable on its own:

    python3 tool/check_goal_pack.py                          # every pack in assets/content/goals
    python3 tool/check_goal_pack.py assets/content/goals/police_constable
    python3 tool/check_goal_pack.py --fixtures               # the test fixtures (self-test)

It is deliberately dependency-free (stdlib only) so it runs on a Windows laptop with
plain Python 3 — the same constraint as `tool/build_content.py`.

Exit code 0 = every pack valid, 1 = at least one problem (printed).
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

# --------------------------------------------------------------------------- limits
MAX_PACK_BYTES = 2 * 1024 * 1024          # V13: MVP pack budget (2 MB)
MAX_INDEX_BYTES = 8 * 1024                # V13: the catalogue is fetched first
MIN_PER_TOPIC = 20                        # V6: enough for one 10-question session + repeats
MIN_PER_TOPIC_DIFFICULTY = 5              # V6: a thin tier cannot fill a session
PLACEMENT_SIZE = 15                       # V8
RUBRIC_LEVELS = 3                         # V10
SYLLABUS_MAX_AGE_DAYS = 366               # V11 (12 months, inclusive)

# V12: claims that must never reach a user. Lower-case substrings, matched against
# every string in the pack. Deliberately blunt — a false positive costs one word.
BANNED_CLAIMS = (
    "guaranteed",
    "guarantee",
    "100% success",
    "sure selection",
    "confirmed job",
    "job guaranteed",
    "will be selected",
    "definitely selected",
    "rank 1",
    "toppers use",
    "only few seats",
    "hurry",
    "last chance",
    "assured",
)

LANG_KEYS = ("en", "te")
REVIEW_STATES = ("draft", "reviewed")
PACK_STATES = ("active", "coming_soon", "retired")


class Problem(Exception):
    """Raised internally, collected by the checker."""


class Checker:
    def __init__(self, pack_dir: pathlib.Path) -> None:
        self.pack_dir = pack_dir
        self.problems: list[str] = []
        self.drafts = 0
        self.reviewed = 0
        self.stems: dict[str, str] = {}
        # The catalogue sits beside the pack folders (docs/V2-JOURNEYS.md §1.1:
        # goals/index.json -> goals/<pack>/*.json). It used to be looked up inside
        # the pack folder, which the shipped layout could never satisfy.
        self.catalogue_path: pathlib.Path = pack_dir.parent / "index.json"

    # ------------------------------------------------------------------ helpers
    def fail(self, message: str) -> None:
        self.problems.append(f"{self.pack_dir.name}: {message}")

    def load(self, name: str, base: pathlib.Path | None = None) -> dict:
        path = (base or self.pack_dir) / name
        if not path.exists():
            return {}
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as error:
            self.fail(f"{name}: invalid JSON ({error})")
            return {}

    def resolve(self, question: object) -> dict | None:
        """`{"ref": "<bank id>"}` -> the bank question, or None if unknown.

        An inline question is returned as-is. Used by every file that may point at
        the bank instead of copying it (V16).
        """
        if not isinstance(question, dict):
            return None
        ref = question.get("ref")
        if ref is None:
            return question
        if not hasattr(self, "_bank_cache"):
            data = self.load("questions.json")
            self._bank_cache = {
                q.get("id"): q
                for q in (data.get("questions") or [])
                if isinstance(q, dict) and isinstance(q.get("id"), str)
            }
        return self._bank_cache.get(ref)

    def text(self, value: object, where: str) -> bool:
        """V3: bilingual text, both sides non-empty."""
        if not isinstance(value, dict):
            self.fail(f"{where}: expected an object with {LANG_KEYS}")
            return False
        ok = True
        for lang in LANG_KEYS:
            raw = value.get(lang)
            if not isinstance(raw, str) or not raw.strip():
                self.fail(f"{where}: missing '{lang}' text")
                ok = False
        return ok

    def claims(self, value: object, where: str) -> None:
        """V12: walk any JSON value and ban guarantee-claims."""
        if isinstance(value, str):
            low = value.lower()
            for banned in BANNED_CLAIMS:
                if banned in low:
                    self.fail(f"{where}: banned claim {banned!r} in {value[:60]!r}")
                    return
        elif isinstance(value, dict):
            for key, item in value.items():
                self.claims(item, f"{where}.{key}")
        elif isinstance(value, list):
            for index, item in enumerate(value):
                self.claims(item, f"{where}[{index}]")

    # --------------------------------------------------------------------- index
    def check_index(self) -> dict[str, dict]:
        index_path = self.catalogue_path
        if not index_path.exists():
            self.fail(f"{index_path.parent.name}/index.json: missing")
            return {}
        if index_path.stat().st_size > MAX_INDEX_BYTES:
            self.fail(f"{index_path.parent.name}/index.json: {index_path.stat().st_size} bytes > {MAX_INDEX_BYTES}")
        index = self.load("index.json", base=self.catalogue_path.parent)
        if index.get("schemaVersion") != 1:            # V1
            self.fail(f"index.json: schemaVersion must be 1, got {index.get('schemaVersion')!r}")
        goals = index.get("goals")
        if not isinstance(goals, list) or not goals:
            self.fail("index.json: 'goals' must be a non-empty list")
            return {}
        seen: set[str] = set()
        by_id: dict[str, dict] = {}
        for i, goal in enumerate(goals):
            where = f"index.json.goals[{i}]"
            if not isinstance(goal, dict):
                self.fail(f"{where}: not an object")
                continue
            gid = goal.get("id")
            if not isinstance(gid, str) or not re.fullmatch(r"[a-z0-9_]{3,40}", gid):
                self.fail(f"{where}: id must match [a-z0-9_]{{3,40}}, got {gid!r}")
                continue
            if gid in seen:
                self.fail(f"index.json: duplicate goal id {gid!r}")   # V2
            seen.add(gid)
            by_id[gid] = goal
            self.text(goal.get("name"), f"{where}.name")
            if goal.get("state") not in PACK_STATES:
                self.fail(f"{where}: state must be one of {PACK_STATES}")
            if goal.get("selectable") is not None and not isinstance(goal.get("selectable"), bool):
                self.fail(f"{where}: selectable must be a bool when present")
            if goal.get("state") == "coming_soon":
                # A coming-soon goal needs no content and no syllabus gate.
                continue
            # V11: an active pack must say where its syllabus came from. An EMPTY
            # value is allowed and means "not verified yet" — the app then shows the
            # "indicative" banner (AppConfig.showIndicativeSyllabus) and the pack's
            # questions must all be drafts. This is the graceful path for pack 1.
            url = goal.get("syllabusSourceUrl")
            if url is not None and not isinstance(url, str):
                self.fail(f"{where}: syllabusSourceUrl must be a string or null")
            verified = goal.get("syllabusVerifiedOn") or ""
            if verified:
                if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(verified)):
                    self.fail(f"{where}: syllabusVerifiedOn must be YYYY-MM-DD or empty")
            if goal.get("packVersion") is not None and not isinstance(goal.get("packVersion"), int):
                self.fail(f"{where}: packVersion must be an int")
            if not isinstance(goal.get("minDays"), int) or goal["minDays"] < 1:
                self.fail(f"{where}: minDays must be a positive int")
        self.claims(index, "index.json")
        return by_id

    # ---------------------------------------------------------------------- pack
    def check_pack(self, index_entry: dict) -> dict:
        pack = self.load("pack.json")
        if not pack:
            self.fail("pack.json: missing")
            return {}
        if pack.get("schemaVersion") != 1:
            self.fail(f"pack.json: schemaVersion must be 1, got {pack.get('schemaVersion')!r}")
        if pack.get("packId") != self.pack_dir.name:
            self.fail(f"pack.json: packId {pack.get('packId')!r} != folder {self.pack_dir.name!r}")
        if pack.get("reviewStatus") not in REVIEW_STATES:
            self.fail(f"pack.json: reviewStatus must be one of {REVIEW_STATES}")
        if pack.get("reviewStatus") == "reviewed" and not pack.get("reviewedBy"):
            self.fail("pack.json: reviewStatus 'reviewed' needs reviewedBy")   # rule 7
        for lang in pack.get("langs", []):
            if lang not in LANG_KEYS:
                self.fail(f"pack.json: unsupported lang {lang!r}")               # V3
        if pack.get("defaultLang") not in LANG_KEYS:
            self.fail("pack.json: defaultLang must be 'te' or 'en'")

        horizon = pack.get("planHorizonDays")
        if not isinstance(horizon, int) or horizon < 1:
            self.fail("pack.json: planHorizonDays must be a positive int")
        elif horizon > int(pack.get("durationDays", horizon)):
            self.fail("pack.json: planHorizonDays cannot exceed durationDays")

        subjects = {s.get("id") for s in pack.get("subjects", []) if isinstance(s, dict)}
        topics = {
            t.get("id"): t for t in pack.get("topics", []) if isinstance(t, dict)
        }
        if not topics:
            self.fail("pack.json: 'topics' must be a non-empty list")
        weight_total = 0.0
        for tid, topic in topics.items():
            where = f"pack.json.topics[{tid}]"
            if not isinstance(tid, str) or not re.fullmatch(r"[a-z0-9_]{3,40}", tid):
                self.fail(f"{where}: id must match [a-z0-9_]{{3,40}}")
            if topic.get("subject") not in subjects:
                self.fail(f"{where}: subject {topic.get('subject')!r} not in pack.subjects")  # V5
            self.text(topic.get("name"), f"{where}.name")
            weight = topic.get("weightPct")
            if not isinstance(weight, (int, float)) or weight <= 0:
                self.fail(f"{where}: weightPct must be a positive number")
            else:
                weight_total += float(weight)
            if topic.get("indicative") is not True:
                self.fail(
                    f"{where}: every weight must be marked indicative: true until a "
                    f"reviewer verifies the official notification (V11)"
                )
            bucket = topic.get("placementBucket")
            if bucket is not None and (not isinstance(bucket, int) or bucket < 1):
                self.fail(f"{where}: placementBucket must be a positive int")
        if topics and not (95 <= weight_total <= 105):
            self.fail(f"pack.json: weightPct totals {weight_total:.1f}, expected ~100")

        for rubric_id in pack.get("rubricIds", []):
            if not isinstance(rubric_id, str):
                self.fail("pack.json: rubricIds must be strings")
        self.claims(pack, "pack.json")
        return {"pack": pack, "subjects": subjects, "topics": topics, "index": index_entry}

    # ----------------------------------------------------------------- questions
    def check_questions(self, ctx: dict) -> None:
        data = self.load("questions.json")
        questions = data.get("questions")
        if not isinstance(questions, list) or not questions:
            self.fail("questions.json: 'questions' must be a non-empty list")
            return
        topics: dict = ctx.get("topics", {})
        subjects: set = ctx.get("subjects", set())
        seen: set[str] = set()
        per_topic: dict[str, int] = {}
        per_topic_tier: dict[tuple[str, int], int] = {}
        verified = bool((ctx.get("index") or {}).get("syllabusVerifiedOn"))

        for i, q in enumerate(questions):
            where = f"questions.json[{i}]"
            if not isinstance(q, dict):
                self.fail(f"{where}: not an object")
                continue
            qid = q.get("id")
            if not isinstance(qid, str) or not qid:
                self.fail(f"{where}: missing id")
                continue
            if qid in seen:
                self.fail(f"questions.json: duplicate id {qid!r}")             # V2
            seen.add(qid)
            if not qid.startswith(self.pack_dir.name.split("_")[0]):
                self.fail(f"{qid}: id should be namespaced (e.g. pc_q_0001)")  # V2

            self.text(q.get("q"), f"{qid}.q")                                  # V3
            self.text(q.get("explain"), f"{qid}.explain")
            self.text(q.get("hint"), f"{qid}.hint")

            options = q.get("options")
            if not isinstance(options, dict):
                self.fail(f"{qid}: options must be an object")
            else:
                for lang in LANG_KEYS:
                    values = options.get(lang)
                    if not isinstance(values, list) or len(values) != 4:
                        self.fail(f"{qid}: options.{lang} must have exactly 4 items")   # V4
                    elif len({str(v).strip() for v in values}) != 4:
                        self.fail(f"{qid}: options.{lang} has duplicates")               # V4
                    elif any(not isinstance(v, str) or not v.strip() for v in values):
                        self.fail(f"{qid}: options.{lang} has an empty choice")

            correct = q.get("correct")
            if not isinstance(correct, int) or not 0 <= correct <= 3:
                self.fail(f"{qid}: correct must be 0..3")

            topic = q.get("topic")
            if topic not in topics:
                self.fail(f"{qid}: topic {topic!r} not in pack.json.topics")             # V5
            subject = q.get("subject")
            if subject not in subjects:
                self.fail(f"{qid}: subject {subject!r} not in pack.subjects")            # V5

            review = q.get("reviewStatus", "reviewed")
            if review not in REVIEW_STATES:
                self.fail(f"{qid}: reviewStatus must be one of {REVIEW_STATES}")
            is_draft = review == "draft"
            if is_draft:
                self.drafts += 1
            else:
                self.reviewed += 1
                if not verified:
                    # Rule 7 + the honest gate: without a verified syllabus nobody
                    # can honestly mark a question reviewed.
                    self.fail(
                        f"{qid}: reviewed questions need index.json.syllabusVerifiedOn "
                        f"(nothing is reviewed before the syllabus is checked)"
                    )

            difficulty = q.get("difficulty")
            if not isinstance(difficulty, int) or not 1 <= difficulty <= 3:
                self.fail(f"{qid}: difficulty must be 1..3")
            elif not is_draft and topic in topics:
                per_topic[topic] = per_topic.get(topic, 0) + 1
                key = (topic, difficulty)
                per_topic_tier[key] = per_topic_tier.get(key, 0) + 1

            if q.get("sourceNote") is not None and not isinstance(q.get("sourceNote"), str):
                self.fail(f"{qid}: sourceNote must be a string")                        # V14

            stem = q.get("q")
            if isinstance(stem, dict):
                norm = re.sub(r"\s+", " ", str(stem.get("en", "")).strip().lower())
                if norm:
                    if norm in self.stems:
                        self.fail(
                            f"{qid}: duplicate stem of {self.stems[norm]} "
                            f"({norm[:50]!r})"                                          # V15
                        )
                    else:
                        self.stems[norm] = qid

        # V6 only applies to reviewed content: drafts are not served, so they cannot
        # promise a phase that does not exist yet.
        if self.reviewed:
            for tid in topics:
                count = per_topic.get(tid, 0)
                if count < MIN_PER_TOPIC:
                    self.fail(f"topic {tid}: only {count} reviewed questions (need {MIN_PER_TOPIC})")
            for tier in (1, 2, 3):
                for tid in topics:
                    count = per_topic_tier.get((tid, tier), 0)
                    if count and count < MIN_PER_TOPIC_DIFFICULTY:
                        self.fail(
                            f"topic {tid} difficulty {tier}: {count} reviewed "
                            f"(need {MIN_PER_TOPIC_DIFFICULTY})"
                        )
        self.claims(data, "questions.json")

    # ----------------------------------------------------------------- placement
    def check_reuse(self, ctx: dict) -> None:
        """V16: a test that claims to reuse the bank must reference it by id.

        `questions.json` is the bank. A placement question is allowed to be shown
        with the fields inline (a learner meets it cold), but a WEEKLY TEST, a
        MILESTONE or a MOCK that carries its own copy of a question is a second
        copy of content that has to be reviewed twice and can drift: fixing the
        bank leaves the mock wrong. Those must use {"ref": "<bank id>"}.

        This rule exists because the plan in docs/V2-JOURNEYS.md §5.2 budgets
        weekly tests as "reusing bank" — the schema had no way to express it, so
        the budget and the file format disagreed.
        """
        bank_data = self.load("questions.json")
        bank = {
            q.get("id")
            for q in (bank_data.get("questions") or [])
            if isinstance(q, dict) and isinstance(q.get("id"), str)
        }
        for name in ("placement.json", "mocks/mock_*.json"):
            if name.startswith("mocks/"):
                files = sorted(self.pack_dir.glob("mocks/mock_*.json"))
            else:
                path = self.pack_dir / name
                files = [path] if path.exists() else []
            for path in files:
                data = self.load(path.name, base=path.parent) if path.exists() else {}
                for i, q in enumerate(data.get("questions") or []):
                    if not isinstance(q, dict):
                        continue
                    where = f"{path.name}[{i}]"
                    ref = q.get("ref")
                    if ref is not None:
                        if ref not in bank:
                            self.fail(f"{where}: ref {ref!r} is not in questions.json")
                        continue
                    if q.get("id") in bank:
                        self.fail(
                            f"{where}: duplicates bank question {q.get('id')!r} inline; "
                            f"use {{\"ref\": \"{q.get('id')}\"}} so the copy cannot drift"
                        )

    def check_placement(self, ctx: dict) -> None:
        data = self.load("placement.json")
        questions = data.get("questions")
        if not isinstance(questions, list):
            self.fail("placement.json: 'questions' must be a list")
            return
        if len(questions) != PLACEMENT_SIZE:                                   # V8
            self.fail(f"placement.json: exactly {PLACEMENT_SIZE} questions, got {len(questions)}")
        topics: dict = ctx.get("topics", {})
        seen: set[str] = set()
        buckets: set[int] = set()
        tiers = {1: 0, 2: 0, 3: 0}
        for i, raw_q in enumerate(questions):
            where = f"placement.json[{i}]"
            if not isinstance(raw_q, dict):
                self.fail(f"{where}: not an object")
                continue
            # V16: placement entries are refs into the bank by default.
            q = self.resolve(raw_q)
            if q is None:
                self.fail(f"{where}: ref {raw_q.get('ref')!r} is not in questions.json")
                continue
            qid = q.get("id")
            if not isinstance(qid, str) or not qid:
                self.fail(f"{where}: missing id")
                continue
            if qid in seen:
                self.fail(f"placement.json: duplicate id {qid!r}")
            seen.add(qid)
            topic = q.get("topic")
            if topic not in topics:
                self.fail(f"{where}: topic {topic!r} not in pack.json.topics")
            else:
                bucket = topics[topic].get("placementBucket")
                if isinstance(bucket, int):
                    buckets.add(bucket)
                else:
                    self.fail(f"{where}: topic {topic!r} has no placementBucket")
            difficulty = q.get("difficulty")
            if difficulty in tiers:
                tiers[difficulty] += 1
            self.text(q.get("q"), f"{where}.q")
        if len(questions) == PLACEMENT_SIZE:
            for tier, count in tiers.items():
                if count < 3:
                    self.fail(f"placement.json: needs >= 3 difficulty-{tier} questions, got {count}")
        self.claims(data, "placement.json")

    # -------------------------------------------------------------------- lessons
    def check_lessons(self, ctx: dict) -> None:
        data = self.load("lessons.json")
        lessons = data.get("lessons")
        if not isinstance(lessons, list) or not lessons:
            self.fail("lessons.json: 'lessons' must be a non-empty list")
            return
        topics: dict = ctx.get("topics", {})
        seen: set[str] = set()
        for i, lesson in enumerate(lessons):
            where = f"lessons.json[{i}]"
            if not isinstance(lesson, dict):
                self.fail(f"{where}: not an object")
                continue
            lid = lesson.get("id")
            if not isinstance(lid, str) or not lid:
                self.fail(f"{where}: missing id")
                continue
            if lid in seen:
                self.fail(f"lessons.json: duplicate id {lid!r}")
            seen.add(lid)
            if lesson.get("topic") not in topics:
                self.fail(f"{lid}: topic {lesson.get('topic')!r} not in pack.json.topics")
            self.text(lesson.get("title"), f"{lid}.title")
            body = lesson.get("body")
            if not isinstance(body, dict):
                self.fail(f"{lid}: body must be an object with en/te")
            else:
                for lang in LANG_KEYS:
                    if not isinstance(body.get(lang), str) or not str(body.get(lang)).strip():
                        self.fail(f"{lid}: body.{lang} is empty")
            steps = lesson.get("steps")
            if not isinstance(steps, list) or len(steps) < 2:
                self.fail(f"{lid}: needs at least 2 steps")
            review = lesson.get("reviewStatus", "reviewed")
            if review not in REVIEW_STATES:
                self.fail(f"{lid}: reviewStatus must be one of {REVIEW_STATES}")
        self.claims(data, "lessons.json")

    # -------------------------------------------------------------------- rubrics
    def check_rubrics(self, ctx: dict) -> None:
        data = self.load("rubrics.json")
        rubrics = data.get("rubrics")
        pack = ctx.get("pack", {})
        wanted: list = pack.get("rubricIds", [])
        if not isinstance(rubrics, dict) or not rubrics:
            self.fail("rubrics.json: 'rubrics' must be a non-empty object")
            return
        for rubric_id in wanted:
            if rubric_id not in rubrics:
                self.fail(f"pack.json: rubricId {rubric_id!r} missing from rubrics.json")  # V10
        for rid, rubric in rubrics.items():
            where = f"rubrics.json.{rid}"
            if not isinstance(rubric, dict):
                self.fail(f"{where}: not an object")
                continue
            self.text(rubric.get("title"), f"{where}.title")
            levels = rubric.get("levels")
            if not isinstance(levels, list) or len(levels) != RUBRIC_LEVELS:              # V10
                self.fail(f"{where}: exactly {RUBRIC_LEVELS} levels, got "
                          f"{len(levels) if isinstance(levels, list) else 'none'}")
                continue
            seen_n: set[int] = set()
            for level in levels:
                if not isinstance(level, dict):
                    self.fail(f"{where}: level is not an object")
                    continue
                n = level.get("n")
                if n not in (1, 2, 3):
                    self.fail(f"{where}: level n must be 1..3")
                elif n in seen_n:
                    self.fail(f"{where}: duplicate level n={n}")
                else:
                    seen_n.add(n)
                self.text(level.get("label"), f"{where}.level{n}.label")
                self.text(level.get("copy"), f"{where}.level{n}.copy")
                xp = level.get("xp")
                if not isinstance(xp, int) or xp < 0 or xp > 2:
                    self.fail(f"{where}.level{n}: xp must be 0..2 (practice kind cap)")
            checklist = rubric.get("checklist")
            if not isinstance(checklist, list) or len(checklist) < 2:
                self.fail(f"{where}: needs at least 2 checklist items")
        self.claims(data, "rubrics.json")

    # ---------------------------------------------------------------------- mocks
    def check_mocks(self, ctx: dict) -> None:
        topics: dict = ctx.get("topics", {})
        mock_dir = self.pack_dir / "mocks"
        if not mock_dir.exists():
            self.fail("mocks/: folder missing")
            return
        files = sorted(mock_dir.glob("mock_*.json"))
        if not files:
            self.fail("mocks/: no mock_*.json files")
            return
        for path in files:
            data = json.loads(path.read_text(encoding="utf-8"))
            where = f"mocks/{path.name}"
            declared = data.get("questionCount")
            questions = data.get("questions")
            if not isinstance(questions, list) or not questions:
                self.fail(f"{where}: 'questions' must be a non-empty list")
                continue
            if declared != len(questions):                                          # V9
                self.fail(f"{where}: questionCount {declared} != {len(questions)} questions")
            seconds = data.get("secondsPerQuestion")
            if not isinstance(seconds, int) or seconds < 10:
                self.fail(f"{where}: secondsPerQuestion must be an int >= 10")
            sections = data.get("sections")
            if not isinstance(sections, list) or not sections:
                self.fail(f"{where}: 'sections' must be a non-empty list")
            else:
                total = 0
                for section in sections:
                    if not isinstance(section, dict):
                        self.fail(f"{where}: section is not an object")
                        continue
                    count = section.get("questionCount")
                    if not isinstance(count, int) or count < 1:
                        self.fail(f"{where}: section questionCount must be a positive int")
                    else:
                        total += count
                    if section.get("topic") not in topics:
                        self.fail(f"{where}: section topic {section.get('topic')!r} unknown")
                if isinstance(declared, int) and total != declared:
                    self.fail(f"{where}: sections total {total} != questionCount {declared}")
            ids: set[str] = set()
            tiers = {1: 0, 2: 0, 3: 0}
            for i, raw_q in enumerate(questions):
                if not isinstance(raw_q, dict):
                    self.fail(f"{where}[{i}]: not an object")
                    continue
                # V16: a mock may REFER to the bank instead of copying it. Resolve
                # first, then every check below operates on the real question.
                q = self.resolve(raw_q)
                if q is None:
                    self.fail(f"{where}[{i}]: ref {raw_q.get('ref')!r} is not in questions.json")
                    continue
                qid = q.get("id")
                if isinstance(qid, str):
                    if qid in ids:
                        self.fail(f"{where}: duplicate id {qid!r}")
                    ids.add(qid)
                if q.get("topic") not in topics:
                    self.fail(f"{where}[{i}]: topic {q.get('topic')!r} unknown")
                correct = q.get("correct")
                opts = q.get("options")
                if not isinstance(opts, dict) or not isinstance(opts.get("te"), list) \
                        or len(opts.get("te", [])) != 4:
                    self.fail(f"{where}[{i}]: needs 4 Telugu options")
                if not isinstance(correct, int) or not 0 <= correct <= 3:
                    self.fail(f"{where}[{i}]: correct must be 0..3")
                if q.get("difficulty") in tiers:
                    tiers[q["difficulty"]] += 1
            for tier, count in tiers.items():
                if count == 0:
                    self.fail(f"{where}: no difficulty-{tier} question")
            self.claims(data, where)

    # ------------------------------------------------------------------- syllabus
    def check_syllabus(self) -> None:
        data = self.load("syllabus.json")
        topics = data.get("topics")
        if not isinstance(topics, list) or not topics:
            self.fail("syllabus.json: 'topics' must be a non-empty list")
            return
        for i, entry in enumerate(topics):
            where = f"syllabus.json[{i}]"
            if not isinstance(entry, dict):
                self.fail(f"{where}: not an object")
                continue
            self.text(entry.get("name"), f"{where}.name")
            if entry.get("indicative") is not True:
                self.fail(f"{where}: 'indicative': true required until verified")
        self.claims(data, "syllabus.json")

    # ------------------------------------------------------------------------ size
    def check_size(self) -> None:
        total = sum(
            p.stat().st_size for p in self.pack_dir.rglob("*") if p.is_file()
        )
        if total > MAX_PACK_BYTES:                                              # V13
            self.fail(f"pack is {total} bytes > {MAX_PACK_BYTES} (MVP budget)")

    # ------------------------------------------------------------------------ run
    def run(self) -> list[str]:
        index = self.check_index()
        entry = index.get(self.pack_dir.name, {})
        if not entry:
            self.fail(f"index.json: no entry for pack {self.pack_dir.name!r}")
        ctx = self.check_pack(entry)
        self.check_syllabus()
        self.check_questions(ctx)
        self.check_placement(ctx)
        self.check_lessons(ctx)
        self.check_rubrics(ctx)
        self.check_mocks(ctx)
        self.check_reuse(ctx)
        self.check_size()
        return self.problems


def check_folder(pack_dir: pathlib.Path) -> list[str]:
    """Validate one pack folder. Returns a list of problems (empty = good)."""
    if not pack_dir.exists():
        return [f"{pack_dir}: folder missing"]
    return Checker(pack_dir).run()


def check_catalogue(goals_root: pathlib.Path) -> tuple[list[str], int, int, int]:
    """Validate every pack under `goals_root`. Returns (problems, packs, reviewed, drafts)."""
    problems: list[str] = []
    if not goals_root.exists():
        return ([f"{goals_root}: folder missing"], 0, 0, 0)
    packs = 0
    reviewed = 0
    drafts = 0
    for child in sorted(goals_root.iterdir()):
        if not child.is_dir():
            continue
        packs += 1
        checker = Checker(child)
        problems.extend(checker.run())
        reviewed += checker.reviewed
        drafts += checker.drafts
    return problems, packs, reviewed, drafts


def main(argv: list[str]) -> int:
    root = pathlib.Path(__file__).resolve().parent.parent
    goals_root = root / "assets" / "content" / "goals"

    args = [a for a in argv[1:] if not a.startswith("--")]
    if "--fixtures" in argv:
        goals_root = root / "test" / "fixtures" / "goals"

    if args:
        targets = [pathlib.Path(a) for a in args]
        problems: list[str] = []
        reviewed = drafts = 0
        for target in targets:
            checker = Checker(target)
            problems.extend(checker.run())
            reviewed += checker.reviewed
            drafts += checker.drafts
        packs = len(targets)
    else:
        problems, packs, reviewed, drafts = check_catalogue(goals_root)

    if problems:
        print(f"{len(problems)} goal-pack problem(s):")
        for problem in problems:
            print(f"  x  {problem}")
        return 1
    print(f"goal packs ok: {packs} pack(s) · {reviewed} reviewed · {drafts} draft (hidden in the app)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
