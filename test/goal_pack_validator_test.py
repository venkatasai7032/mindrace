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

FIxture = ROOT / "test" / "fixtures" / "goals" / "bad_pack"

failures: list[str] = []


def expect(problems: list[str], needle: str, label: str) -> None:
    if not any(needle in p for p in problems):
        failures.append(f"{label}: expected a problem containing {needle!r}")


def main() -> int:
    problems = check_goal_pack.check_folder(FIxture)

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
