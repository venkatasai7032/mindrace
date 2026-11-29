#!/usr/bin/env python3
"""Static sanity checks for the MindRace Flutter project.

Runs without the Flutter SDK (useful in CI sandboxes and before `flutter analyze`).
Checks:
  1. every local import resolves to a real file
  2. ARB files have identical key sets and identical placeholders
  3. every `l10n.<key>` reference exists in the ARB
  4. every ARB key is referenced somewhere (warning only)
  5. balanced braces / parens / brackets outside strings and comments
  6. no unfinished markers (TODO/FIXME/XXX) in lib/
Exit code 1 if any hard check fails.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "lib"
ARB_EN = ROOT / "lib/l10n/app_en.arb"
ARB_TE = ROOT / "lib/l10n/app_te.arb"

errors: list[str] = []
warnings: list[str] = []


def dart_files() -> list[Path]:
    return sorted(p for p in LIB.rglob("*.dart") if "l10n/generated" not in p.as_posix())


# ---------------------------------------------------------------- 1. imports
IMPORT_RE = re.compile(
    r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""", re.MULTILINE
)


def check_imports(files: list[Path]) -> None:
    for path in files:
        text = path.read_text(encoding="utf-8")
        for target in IMPORT_RE.findall(text):
            resolved: Path | None = None
            if target.startswith("package:mindrace/"):
                resolved = LIB / target[len("package:mindrace/"):]
            elif target.startswith("dart:") or target.startswith("package:"):
                continue
            else:
                resolved = (path.parent / target).resolve()
            if resolved is None:
                continue
            if not resolved.exists():
                if "l10n/generated/" in resolved.as_posix():
                    # Produced by `flutter gen-l10n` (runs automatically on build).
                    warnings.append(
                        f"{path.relative_to(ROOT)}: import awaits generated file -> {target}"
                    )
                else:
                    errors.append(f"{path.relative_to(ROOT)}: missing import -> {target}")


# ------------------------------------------------------------------- 2. ARB
def load_arb(path: Path) -> dict:
    if not path.exists():
        errors.append(f"missing ARB file {path.relative_to(ROOT)}")
        return {}
    return json.loads(path.read_text(encoding="utf-8"))


def message_keys(arb: dict) -> set[str]:
    return {k for k in arb if not k.startswith("@")}


def placeholders(message: str) -> set[str]:
    return set(re.findall(r"\{([A-Za-z][A-Za-z0-9_]*)\}", message))


def check_arb() -> tuple[set[str], set[str]]:
    en, te = load_arb(ARB_EN), load_arb(ARB_TE)
    en_keys, te_keys = message_keys(en), message_keys(te)

    for key in sorted(en_keys - te_keys):
        errors.append(f"ARB: '{key}' present in en but missing in te")
    for key in sorted(te_keys - en_keys):
        errors.append(f"ARB: '{key}' present in te but missing in en")

    for key in sorted(en_keys & te_keys):
        en_ph, te_ph = placeholders(en[key]), placeholders(te[key])
        if en_ph != te_ph:
            errors.append(
                f"ARB: placeholder mismatch for '{key}': en={sorted(en_ph)} te={sorted(te_ph)}"
            )
        if en_ph:
            meta = en.get("@" + key, {})
            declared = set(meta.get("placeholders", {}))
            if declared != en_ph:
                errors.append(
                    f"ARB: '{key}' uses {sorted(en_ph)} but declares {sorted(declared)}"
                )

    for key in en_keys:
        if en[key].strip() == "":
            errors.append(f"ARB: empty message for '{key}'")
    return en_keys, te_keys


# ------------------------------------------------------- 3/4. l10n references
L10N_REF_RE = re.compile(r"\bl10n\.([a-z][A-Za-z0-9_]*)")
# extension helpers that are methods, not ARB messages
NON_ARB = {"failureText", "fieldError", "of", "maybeOf", "supportedLocales", "localizationsDelegates"}


def check_l10n_usage(files: list[Path], arb_keys: set[str]) -> None:
    corpus = "\n".join(p.read_text(encoding="utf-8") for p in files)
    referenced = set(L10N_REF_RE.findall(corpus))

    for key in sorted(referenced - arb_keys - NON_ARB):
        errors.append(f"l10n: reference to missing ARB key '{key}'")

    for key in sorted(arb_keys):
        if not re.search(rf"\b{re.escape(key)}\b", corpus):
            warnings.append(f"ARB: key '{key}' is never referenced")


# ------------------------------------------------------- 5. bracket balance
def strip_code(text: str) -> str:
    """Remove comments and string literals so brackets can be counted safely."""
    out: list[str] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                i += 1
        elif c == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
        elif c in "'\"":
            raw = i > 0 and text[i - 1] == "r"
            triple = text[i:i + 3] in ("'''", '"""')
            quote = text[i:i + 3] if triple else c
            i += len(quote)
            while i < n:
                if not raw and text[i] == "\\":
                    i += 2
                    continue
                if text[i:i + len(quote)] == quote:
                    i += len(quote)
                    break
                i += 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def check_brackets(files: list[Path]) -> None:
    pairs = {")": "(", "]": "[", "}": "{"}
    for path in files:
        code = strip_code(path.read_text(encoding="utf-8"))
        stack: list[tuple[str, int]] = []
        line = 1
        for ch in code:
            if ch == "\n":
                line += 1
            elif ch in "([{":
                stack.append((ch, line))
            elif ch in ")]}":
                if not stack or stack[-1][0] != pairs[ch]:
                    errors.append(
                        f"{path.relative_to(ROOT)}:{line}: unmatched '{ch}'"
                    )
                    break
                stack.pop()
        else:
            if stack:
                ch, line_no = stack[-1]
                errors.append(
                    f"{path.relative_to(ROOT)}:{line_no}: unclosed '{ch}'"
                )


# --------------------------------------------------------------- 6. markers
MARKER_RE = re.compile(r"\b(TODO|FIXME|XXX|HACK)\b")


def check_markers(files: list[Path]) -> None:
    for path in files:
        for idx, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            if MARKER_RE.search(line):
                warnings.append(f"{path.relative_to(ROOT)}:{idx}: {line.strip()[:80]}")


# ------------------------------------------------- 7. ledger kinds ↔ rules
KIND_RE = re.compile(r"static const String kind\w+ = '([a-z_]+)';")


def check_ledger_kinds() -> None:
    """Every `LapAward.kind*` constant must be whitelisted in firestore.rules.

    Phase 6 caught a real production bug this way: the quiz/game/practice kinds
    were added to the engine but the rules still listed only the Phase 2 three,
    so every quiz answer would have been `permission-denied` at runtime while
    every unit test passed.
    """
    engine = ROOT / "lib/features/lap/domain/lap_engine.dart"
    rules_path = ROOT / "firestore.rules"
    if not engine.exists() or not rules_path.exists():
        return

    kinds = set(KIND_RE.findall(engine.read_text(encoding="utf-8")))
    rules = rules_path.read_text(encoding="utf-8")

    # the `kind in [...]` whitelist on pointEvents create
    match = re.search(r"request\.resource\.data\.kind in \[(.*?)\]", rules, re.S)
    if match is None:
        errors.append("firestore.rules: no pointEvents `kind in [...]` whitelist found")
        return
    listed = set(re.findall(r"'([a-z_]+)'", match.group(1)))

    for kind in sorted(kinds - listed):
        errors.append(
            f"firestore.rules: ledger kind '{kind}' is written by the app but "
            "missing from the pointEvents whitelist"
        )
    for kind in sorted(listed - kinds):
        warnings.append(
            f"firestore.rules: ledger kind '{kind}' is whitelisted but no longer used"
        )

    # the earn-table function must judge every kind
    if "function awardIsFromEarnTable" not in rules:
        errors.append("firestore.rules: awardIsFromEarnTable() is missing")


# ------------------------------------------------- 8. billing blast radius
BILLING = "in_app_purchase"
BILLING_HOME = "lib/features/premium/"


def check_billing_blast_radius(files: list[Path]) -> None:
    """Only the premium feature may talk to the store.

    Two things this protects:
    * a child-facing screen cannot grow a purchase call by copy-paste — the
      import simply is not allowed there, so the leak fails the build instead of
      shipping;
    * swapping in server receipt verification (Phase 7b) means touching one
      folder, which is the only way it gets done on a small codebase.
    """
    for path in files:
        rel = path.relative_to(ROOT).as_posix()
        if rel.startswith(BILLING_HOME) or rel.startswith("test/"):
            continue
        text = path.read_text(encoding="utf-8")
        if BILLING in text:
            errors.append(
                f"{rel}: '{BILLING}' may only be imported under {BILLING_HOME}"
            )


def check_goal_packs() -> None:
    """V2: the goal-pack gate (docs/V2-JOURNEYS.md §1.5), run from here so the
    no-SDK workflow has exactly one command to remember."""
    goals = ROOT / "assets" / "content" / "goals"
    if not goals.exists():
        return
    sys.path.insert(0, str(ROOT / "tool"))
    import check_goal_pack  # noqa: PLC0415  (local, avoids a cycle at import time)

    problems, packs, reviewed, drafts = check_goal_pack.check_catalogue(goals)
    for problem in problems:
        errors.append(f"goal pack: {problem}")
    if packs:
        print(
            f"Goal packs: {packs} pack(s), {reviewed} reviewed, {drafts} draft "
            f"({drafts} hidden from users until a reviewer marks them)"
        )


def main() -> int:
    files = dart_files()
    if not files:
        print("No Dart files found.")
        return 1

    check_imports(files)
    en_keys, _ = check_arb()
    check_l10n_usage(files, en_keys)
    check_brackets(files)
    check_markers(files)
    check_ledger_kinds()
    check_billing_blast_radius(files)
    check_goal_packs()

    print(f"Checked {len(files)} Dart files, {len(en_keys)} localised strings.")

    if warnings:
        print(f"\n{len(warnings)} warning(s):")
        for w in warnings:
            print("  ⚠ ", w)

    if errors:
        print(f"\n{len(errors)} error(s):")
        for e in errors:
            print("  ✗ ", e)
        return 1

    print("\n✅ All static checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
