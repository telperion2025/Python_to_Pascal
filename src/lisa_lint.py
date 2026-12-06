#!/usr/bin/env python3
"""lisa_lint - static subset checker for the lisa_* units.

The lisa_ units have only ever been "temp-checked" (compiled with
{$mode objfpc}); no real Clascal-era Lisa Pascal toolchain has seen
them (HANDOVER.md section 7). This script is the cheap interim check:
it mechanically flags constructs a Clascal-era dialect is unlikely to
accept, so "temp-checked" at least becomes "statically vetted against
a written subset contract".

Exit code: 0 = clean (advisories allowed), 1 = hard violations found.
Advisories are printed but never fail the run.

Usage: python3 src/lisa_lint.py units/lisa_pascal [file.pas ...]
"""

import re
import sys
from pathlib import Path

# --- Hard violations: constructs Clascal-era Lisa Pascal almost
# --- certainly does not accept, or that betray a misgenerated file.

HARD = [
    # FPC mode directives have no meaning in Lisa Pascal; their presence
    # means the down-port was not made (temp-check "prepends" objfpc,
    # so sources must contain none).
    (re.compile(r"\{\$\s*mode", re.I), "FPC mode directive in source"),
    (re.compile(r"\{\$\s*H\+", re.I), "{$H+} ansistring directive"),
    (re.compile(r"\bSetLength\b"), "SetLength (dynamic array/string sizing)"),
    (re.compile(r"\braise\b"), "raise (exceptions)"),
    (re.compile(r"\bclass\s*\("), "class declaration (Clascal uses OBJECT)"),
    (re.compile(r"\bspecialize\b|\bgeneric\b"), "generics"),
    (re.compile(r"//"), "// line comment (Lisa Pascal uses { } or (* *))"),
]

# --- Advisory: likely friction points for the real Lisa toolchain,
# --- plausible in some Lisa dialects or acceptable only via adaptation.

ADVISORY = [
    (re.compile(r"\btry\b"), "try block (no exceptions in Clascal-era Pascal)"),
    (re.compile(r"\bexcept\b|\bfinally\b"), "except/finally (no exceptions)"),
    (re.compile(r"\bout\s+\w+\s*:"), "out parameter"),
    (re.compile(r"@"), "@ operator (procedural/type value-of — Clascal-era?"),
    (re.compile(r"\bResult\b"), "Result identifier (Lisa assigns the function name)"),
    (re.compile(r"\bnew\s*\("), "New() for objects — Lisa uses New(p) for records/objects only"),
    (re.compile(r"\bobject\b", re.I), "OBJECT declaration — Clascal-era Clascal object model (verify against Lisa Workshop docs)"),
]

# Any 'uses' entry outside this set is advisory-flagged: Lisa Pascal has
# no SysUtils/Math/Classes; dependencies must be sibling lisa_ units.
ALLOWED_USES = {"system"}

# Internal exception types (E...) surface as advisory.
EXCEPTION_TYPE = re.compile(r"\bE[A-Z]\w+\b")


def strip_comments(text: str) -> str:
    """Remove { } and (* *) comments (but not their content markers),
    leaving directives visible only to the raw scan."""
    text = re.sub(r"\{[^}]*\}", " ", text)
    text = re.sub(r"\(\*.*?\*\)", " ", text, flags=re.S)
    return text


def strip_strings(text: str) -> str:
    return re.sub(r"'[^']*''[^']*'", "'...'", text).replace("''", "'...'")


def lint_unit(path: Path, findings: dict):
    raw = path.read_text(errors="replace")
    code = strip_strings(strip_comments(raw))

    for rx, msg in HARD:
        for i, line in enumerate(raw.splitlines(), 1):
            if rx.search(line):
                findings["hard"].append(f"{path.name}:{i}: HARD: {msg}: {line.strip()[:100]}")

    for rx, msg in ADVISORY:
        for i, line in enumerate(code.splitlines(), 1):
            if rx.search(line):
                findings["adv"].append(f"{path.name}:{i}: advisory: {msg}")

    # uses clauses: allowed entries only
    for m in re.finditer(r"\buses\b([^;]*);", raw, re.I):
        entries = [e.strip() for e in m.group(1).split(",") if e.strip()]
        bad = [e for e in entries
               if e.lower() not in ALLOWED_USES
               and not e.lower().startswith("lisa_")]
        if bad:
            findings["adv"].append(
                f"{path.name}: advisory: uses of unit(s) unknown to Lisa Pascal: {', '.join(bad)}")


def main(argv):
    root = Path(argv[1]) if len(argv) > 1 else Path("units/lisa_pascal")
    if root.is_dir():
        files = sorted(root.glob("lisa_*.pas"))
    else:
        files = [root]
    if len(argv) > 2:
        files = [Path(p) for p in argv[2:]]

    findings = {"hard": [], "adv": []}
    for f in files:
        lint_unit(f, findings)

    for line in findings["hard"]:
        print(line)
    for line in findings["adv"]:
        print(line)
    print(f"{len(files)} unit source(s) linted: "
          f"{len(findings['hard'])} hard, {len(findings['adv'])} advisory")
    return 1 if findings["hard"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
