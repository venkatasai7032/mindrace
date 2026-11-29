#!/usr/bin/env python3
"""Self-test for `tool/check_goal_pack.py` (V2.0).

Runs without Flutter, so it is part of the "no SDK" gate:

    python3 test/goal_pack_validator_test.py

It asserts that specific validator rules FIRE on a deliberately broken fixture and that
the shipped pack (if present) passes. This is the regression net for the content gate:
docs/V2-JOURNEYS.md §1.5.
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tool"))

import check_goal_pack  # noqa: E402

FIXTURES = ROOT / "test" / "fixtures" / "goals"
FIXTURE = FIXTURES / "bad_pack"

failures: list[str] = []


def expect(problems: list[str], needle: str, label: str) -> None:
    if not any(needle in p for p in problems):
        failures.append(f"{label}: expected a problem containing {needle!r}")


def _check_without_catalogue_entry() -> list[str]:
    """Validate the bad fixture against a catalogue that does not list it."""
    import json
    import shutil
    import tempfile

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        shutil.copytree(FIXTURE, root / "bad_pack")
        catalogue = json.loads((FIXTURES / "index.json").read_text(encoding="utf-8"))
        catalogue["goals"] = []
        (root / "index.json").write_text(json.dumps(catalogue), encoding="utf-8")
        return check_goal_pack.check_folder(root / "bad_pack")


def _check_reuse_rules() -> dict[str, list[str]]:
    """Build three tiny packs in a temp dir to exercise V16 in both directions."""
    import json
    import shutil
    import tempfile

    out: dict[str, list[str]] = {"dangling": [], "inlined": [], "clean": []}
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        shutil.copytree(FIXTURE, root / "bad_pack")
        base = json.loads((root / "bad_pack" / "placement.json").read_text(encoding="utf-8"))
        questions = json.loads(
            (root / "bad_pack" / "questions.json").read_text(encoding="utf-8")
        )
        bank_id = questions["questions"][0]["id"]

        def run_with(questions_list: list) -> list[str]:
            data = dict(base)
            data["questions"] = questions_list
            (root / "bad_pack" / "placement.json").write_text(json.dumps(data), encoding="utf-8")
            return check_goal_pack.check_folder(root / "bad_pack")

        # 1. a ref to a question that does not exist
        out["dangling"] = [
            p for p in run_with([{"ref": "no_such_question"}]) if "not in questions.json" in p
        ]
        # 2. a full inline copy of a bank question
        copy = dict(questions["questions"][0])
        out["inlined"] = [
            p for p in run_with([copy]) if "use {" in p
        ]
        # 3. a valid ref is clean
        problems = run_with([{"ref": bank_id}])
        out["clean"] = [
            p for p in problems if "not in questions.json" in p or "use {" in p
        ]
    return out


def main() -> int:
    problems = check_goal_pack.check_folder(FIXTURE)

    if not problems:
        failures.append("bad fixture produced no problems (the gate is not working)")

    # One assertion per rule so a regression names the rule that broke.
    expect(problems, "reviewStatus 'reviewed' needs reviewedBy", "rule 7 / reviewedBy")
    expect(problems, "unsupported lang 'hi'", "V3 / language")
    expect(problems, "planHorizonDays cannot exceed durationDays", "D-V2 / horizon")
    expect(problems, "not in pack.subjects", "V5 / subject")
    expect(problems, "marked indicative: true", "V11 / indicative")
    expect(problems, "weightPct totals", "weights / sum")
    expect(problems, "'indicative': true required", "V11 / syllabus")
    expect(problems, "options.en must have exactly 4 items", "V4 / four options")
    expect(problems, "correct must be 0..3", "V4 / answer range")
    expect(problems, "duplicate id", "V2 / ids")
    expect(problems, "has duplicates", "V4 / distinct options")
    expect(problems, "duplicate stem", "V15 / duplicate stem")
    expect(problems, "banned claim", "V12 / banned claim")
    expect(problems, "missing 'en' text", "V3 / empty text")
    expect(problems, "exactly 15 questions", "V8 / placement size")
    expect(problems, "needs at least 2 steps", "lessons / steps")
    expect(problems, "missing from rubrics.json", "V10 / rubric link")
    expect(problems, "exactly 3 levels", "V10 / three levels")
    expect(problems, "secondsPerQuestion", "V9 / mock timing")
    expect(problems, "sections total", "V9 / section sum")
    expect(problems, "needs 4 Telugu options", "V9 / mock options")

    # Layout regression: the catalogue is goals/index.json, a SIBLING of the pack
    # folders (docs/V2-JOURNEYS.md §1.1). V2.0 looked for it inside each pack, so
    # the shipped layout could never pass and a pack with no catalogue entry went
    # unchecked. Both halves are asserted here.
    expect(problems, "not in pack.subjects", "layout: catalogue entry still read")
    missing_entry = _check_without_catalogue_entry()
    expect(missing_entry, "no entry for pack", "layout: pack missing from catalogue")

    # V16: a test must reference the bank by id, never inline a copy of a bank
    # question (two copies of one question drift apart on the first fix).
    v16 = _check_reuse_rules()
    expect(v16["dangling"], "is not in questions.json", "V16 / dangling ref")
    expect(v16["inlined"], "use {\"ref\"", "V16 / inlined copy")
    if v16["clean"]:
        failures.append("V16 / a correctly referenced question was flagged")

    # The shipped pack must pass. Absent pack = not an error (school build).
    goals = ROOT / "assets" / "content" / "goals"
    packs = [p for p in goals.iterdir() if p.is_dir()] if goals.exists() else []
    for pack in packs:
        pack_problems = check_goal_pack.check_folder(pack)
        if pack_problems:
            failures.append(f"shipped pack {pack.name} has problems:")
            failures.extend(pack_problems)

    if failures:
        print(f"FAIL ({len(failures)})")
        for failure in failures:
            print(f"  x  {failure}")
        return 1
    print(f"goal-pack validator ok ({len(problems)} problems caught on the bad fixture, "
          f"{len(packs)} shipped pack(s) clean)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
