#!/usr/bin/env python3
"""Content pipeline gate for MindRace (Phase 8).

What it does
------------
1. **Validates** every file in `assets/content/` against the rules the app
   enforces at runtime (ids unique, both languages present, four options per
   question, answers in range, counts above the minimum the engine needs).
2. **Writes** `assets/content/manifest.json` with a version number and the
   sha256 of each file, so the app can tell whether a hosted copy is newer.

Why this exists
---------------
Content is the part of the app that grows after release (Phase 8's 500
questions, 30 tasks, 100 tips). A typo in a JSON file must fail **here**, on the
builder's laptop, and never on a child's phone.

Usage
-----
    python3 tool/build_content.py            # validate + rewrite the manifest
    python3 tool/build_content.py --check    # validate only (CI friendly)
    python3 tool/build_content.py --bump     # validate, then version + 1

Exit code 0 = all good, 1 = at least one content problem (printed).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import check_goal_pack  # noqa: E402  (same folder, dependency-free)

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONTENT = ROOT / "assets" / "content"
MANIFEST = CONTENT / "manifest.json"

# Minimums the app needs (mirrors AppConfig / the loaders).
MIN_QUESTIONS = 15
MIN_TASKS = 3
MIN_CARDS = 6

problems: list[str] = []


def fail(message: str) -> None:
    problems.append(message)


def load(name: str) -> dict:
    path = CONTENT / name
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        fail(f"{name}: file missing")
        return {}
    except json.JSONDecodeError as error:
        fail(f"{name}: invalid JSON ({error})")
        return {}


def bilingual(block: object, where: str, keys=("en", "te")) -> bool:
    if not isinstance(block, dict):
        fail(f"{where}: expected an object with {keys}")
        return False
    ok = True
    for key in keys:
        value = block.get(key)
        if not isinstance(value, str) or not value.strip():
            fail(f"{where}: missing '{key}' text")
            ok = False
    return ok


def check_questions() -> int:
    data = load("questions.json")
    questions = data.get("questions")
    if not isinstance(questions, list):
        fail("questions.json: 'questions' must be a list")
        return 0
    if len(questions) < MIN_QUESTIONS:
        fail(f"questions.json: need at least {MIN_QUESTIONS}, found {len(questions)}")

    seen: set[str] = set()
    tiers: dict[int, int] = {}
    drafts = 0
    for index, q in enumerate(questions):
        where = f"questions.json[{index}]"
        if not isinstance(q, dict):
            fail(f"{where}: not an object")
            continue
        qid = q.get("id")
        if not isinstance(qid, str) or not qid:
            fail(f"{where}: missing id")
            continue
        if qid in seen:
            fail(f"questions.json: duplicate id {qid}")
        seen.add(qid)

        bilingual(q.get("q"), f"{qid}.q")
        bilingual(q.get("explain"), f"{qid}.explain")
        bilingual(q.get("hint"), f"{qid}.hint")

        options = q.get("options")
        if not isinstance(options, dict):
            fail(f"{qid}: options must be an object")
        else:
            for lang in ("en", "te"):
                values = options.get(lang)
                if not isinstance(values, list) or len(values) != 4:
                    fail(f"{qid}: options.{lang} must have exactly 4 items")
                elif len(set(values)) != 4:
                    fail(f"{qid}: options.{lang} has duplicates")
                elif any(not isinstance(v, str) or not v.strip() for v in values):
                    fail(f"{qid}: options.{lang} has an empty choice")

        correct = q.get("correct")
        if not isinstance(correct, int) or not 0 <= correct <= 3:
            fail(f"{qid}: correct must be 0..3")

        # `reviewStatus` is optional: missing means a reviewed question, so the
        # original content needs no edit. A draft is validated just as strictly
        # (a broken draft would still ship in the bundle) but is NOT counted
        # towards the minimums — the app drops drafts before a child sees them
        # (AppConfig.showDraftQuestions == false).
        review = q.get("reviewStatus", "reviewed")
        if review not in ("draft", "reviewed"):
            fail(f"{qid}: reviewStatus must be 'draft' or 'reviewed', got {review!r}")
        is_draft = review == "draft"
        if is_draft:
            drafts += 1

        difficulty = q.get("difficulty")
        if not isinstance(difficulty, int) or not 1 <= difficulty <= 3:
            fail(f"{qid}: difficulty must be 1..3")
        elif not is_draft:
            tiers[difficulty] = tiers.get(difficulty, 0) + 1

        class_level = q.get("classLevel")
        if not isinstance(class_level, int) or not 6 <= class_level <= 10:
            fail(f"{qid}: classLevel must be 6..10")

    reviewed = len(seen) - drafts
    if reviewed < MIN_QUESTIONS:
        fail(
            f"questions.json: only {reviewed} reviewed questions "
            f"(need {MIN_QUESTIONS}) — drafts do not reach a child"
        )
    for tier in (1, 2, 3):
        if tiers.get(tier, 0) < 5:
            fail(
                f"questions.json: difficulty {tier} needs at least 5 reviewed "
                f"questions (one ladder segment), found {tiers.get(tier, 0)}"
            )
    if drafts:
        print(f"  questions: {reviewed} reviewed · {drafts} draft (hidden in the app)")
    return len(questions)


def check_tasks() -> int:
    data = load("daily_tasks.json")
    tasks = data.get("tasks")
    if not isinstance(tasks, list):
        fail("daily_tasks.json: 'tasks' must be a list")
        return 0
    if len(tasks) < MIN_TASKS:
        fail(f"daily_tasks.json: need at least {MIN_TASKS}, found {len(tasks)}")

    seen: set[str] = set()
    for index, task in enumerate(tasks):
        where = f"daily_tasks.json[{index}]"
        if not isinstance(task, dict):
            fail(f"{where}: not an object")
            continue
        tid = task.get("id")
        if not isinstance(tid, str) or not tid:
            fail(f"{where}: missing id")
            continue
        if tid in seen:
            fail(f"daily_tasks.json: duplicate id {tid}")
        seen.add(tid)
        # schema: { id, emoji, en: {title, why}, te: {title, why} }
        bilingual(task.get("en"), f"{tid}.en", keys=("title", "why"))
        bilingual(task.get("te"), f"{tid}.te", keys=("title", "why"))
        if not isinstance(task.get("emoji"), str) or not task.get("emoji"):
            fail(f"{tid}: missing emoji")
    if len(tasks) < 10:
        fail(
            "daily_tasks.json: with fewer than 10 habits the deterministic picker "
            "starts repeating within a fortnight"
        )
    return len(tasks)


def check_flashcards() -> int:
    data = load("flashcards.json")
    cards = data.get("cards")
    if not isinstance(cards, list):
        fail("flashcards.json: 'cards' must be a list")
        return 0
    if len(cards) < MIN_CARDS:
        fail(f"flashcards.json: need at least {MIN_CARDS}, found {len(cards)}")

    seen: set[str] = set()
    subjects: dict[str, int] = {}
    for index, card in enumerate(cards):
        where = f"flashcards.json[{index}]"
        if not isinstance(card, dict):
            fail(f"{where}: not an object")
            continue
        cid = card.get("id")
        if not isinstance(cid, str) or not cid:
            fail(f"{where}: missing id")
            continue
        if cid in seen:
            fail(f"flashcards.json: duplicate id {cid}")
        seen.add(cid)
        bilingual(card.get("front"), f"{cid}.front")
        bilingual(card.get("back"), f"{cid}.back")
        subject = card.get("subject")
        if isinstance(subject, str):
            subjects[subject] = subjects.get(subject, 0) + 1
        class_level = card.get("classLevel")
        if not isinstance(class_level, int) or not 6 <= class_level <= 10:
            fail(f"{cid}: classLevel must be 6..10")
    if len(subjects) < 2:
        fail("flashcards.json: expected at least two subjects")
    return len(cards)


def check_goal_packs() -> tuple[int, int, int]:
    """V2: validate every goal pack (docs/V2-JOURNEYS.md §1.5).

    Returns (packs, reviewed, drafts). A missing `goals/` folder is not an error:
    the V1 product ships without packs, and so does a school-only build.
    """
    goals_root = CONTENT / "goals"
    if not goals_root.exists():
        return 0, 0, 0
    pack_problems, packs, reviewed, drafts = check_goal_pack.check_catalogue(goals_root)
    for problem in pack_problems:
        fail(problem)
    return packs, reviewed, drafts


def sha256(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_manifest(bump: bool) -> None:
    version = 1
    if MANIFEST.exists():
        try:
            version = int(json.loads(MANIFEST.read_text(encoding="utf-8")).get("version", 1))
        except (json.JSONDecodeError, TypeError, ValueError):
            version = 1
    if bump:
        version += 1

    files = {}
    for name in ("daily_tasks.json", "questions.json", "flashcards.json"):
        path = CONTENT / name
        if path.exists():
            files[name] = sha256(path)

    MANIFEST.write_text(
        json.dumps(
            {
                "version": version,
                "generatedBy": "tool/build_content.py",
                "note": (
                    "Upload this folder to Firebase Hosting (or any static host) and point "
                    "AppConfig.contentBaseUrl at it. The app validates every payload with the "
                    "same parsers as the bundled copy and keeps the bundled copy on any failure."
                ),
                "files": files,
            },
            indent=2,
            ensure_ascii=False,
        )
        + "\n",
        encoding="utf-8",
    )
    print(f"manifest.json written (version {version}, {len(files)} files)")


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate content and write the manifest.")
    parser.add_argument("--check", action="store_true", help="validate only")
    parser.add_argument("--bump", action="store_true", help="increment the manifest version")
    args = parser.parse_args()

    if not CONTENT.exists():
        print(f"content folder not found: {CONTENT}")
        return 1

    counts = {
        "questions": check_questions(),
        "tasks": check_tasks(),
        "flashcards": check_flashcards(),
    }
    packs, pack_reviewed, pack_drafts = check_goal_packs()

    if problems:
        print(f"{len(problems)} content problem(s):")
        for problem in problems:
            print(f"  ✗  {problem}")
        return 1

    print(
        "content ok: "
        f"{counts['tasks']} tasks · {counts['questions']} questions · "
        f"{counts['flashcards']} cards"
    )
    if packs:
        print(
            f"goal packs: {packs} pack(s) · {pack_reviewed} reviewed · "
            f"{pack_drafts} draft (hidden until a reviewer marks them)"
        )
    if not args.check:
        write_manifest(args.bump)
    return 0


if __name__ == "__main__":
    sys.exit(main())
