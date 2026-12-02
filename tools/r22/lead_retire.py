#!/usr/bin/env python3
"""Run 22 lead: retire the unplayed side of every F2 toggle in one tab (GG's approved list, RETIRE_LIST "Approved by GG on 13 Nov").

  python tools/r22/lead_retire.py <TAB> [--dry] [--skip=id1,id2]

For each toggle row of the tab (static scan, tools/r22/lead_f2_scan.py):
  - the played side = GG's saved value (his f2_tunables.cfg backup) when he has one, else the literal default;
    a row GG saved OFF its default, or with no literal default and no saved value, is SKIPPED (DECIDE / by hand);
  - its add_toggle(...) call is removed (single statement; a multi-line call is removed whole);
  - every F2Tunables.get_b(<id or its const>, ...) read becomes the played literal (true/false), with a marker comment;
  - lists tests that set the row (they pin a side: the lead edits them by hand).
Prints what it did; the lead then simplifies `if true` / `not true` branches by hand and runs the suites.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r22"))
import lead_f2_scan as scan  # noqa: E402

GG_CFG = Path("C:/Users/gaige/calamity-saves-backup/r22_start/f2_tunables.cfg")


def gg_values() -> dict[str, str]:
    """GG's own choices: an [f2] value that differs from the [f2_defaults] value saved beside it (else the row just follows its default)."""
    sec: dict[str, dict[str, str]] = {}
    cur = ""
    if GG_CFG.exists():
        for ln in GG_CFG.read_text(encoding="utf-8").splitlines():
            if ln.startswith("["):
                cur = ln.strip("[] ")
            elif "=" in ln:
                k, v = ln.split("=", 1)
                sec.setdefault(cur, {})[k.strip()] = v.strip()
    f2, dd = sec.get("f2", {}), sec.get("f2_defaults", {})
    return {k: v for k, v in f2.items() if k in dd and dd[k] != v}


def call_span(t: str, start: int) -> tuple[int, int]:
    """From the start of 'F2Tunables.add_toggle(' to the end of its line after the matching ')'."""
    i = t.index("(", start)
    depth, q = 0, False
    while i < len(t):
        c = t[i]
        if c == '"' and t[i - 1] != "\\":
            q = not q
        elif not q:
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
                if depth == 0:
                    break
        i += 1
    ls = t.rfind("\n", 0, start) + 1
    le = t.find("\n", i)
    return ls, (le + 1 if le >= 0 else len(t))


def main() -> int:
    tab = sys.argv[1]
    dry = "--dry" in sys.argv
    skip = set()
    for a in sys.argv[2:]:
        if a.startswith("--skip="):
            skip |= set(a[7:].split(","))
    gg = gg_values()
    rows = [r for r in scan.scan() if r["tab"] == tab and r["kind"] == "toggle"]
    done, skipped = [], []
    files: dict[str, str] = {}
    for r in rows:
        rid = r["id"]
        if rid in skip or rid.startswith("?"):
            skipped.append((rid, "skip list" if rid in skip else "id not resolved"))
            continue
        d = r["default"].strip()
        lit = d if d in ("true", "false") else ""
        g = gg.get(rid, "")
        if g and g != lit:
            skipped.append((rid, f"GG chose {g} (default {d}): DECIDE"))
            continue
        played = g or lit
        if played not in ("true", "false"):
            skipped.append((rid, f"no literal default ({d}) and no saved value: by hand"))
            continue
        p = r["file"]
        t = files.get(p) or (ROOT / p).read_text(encoding="utf-8")
        m = re.search(r"F2Tunables\.add_toggle\(\s*[^,]+,\s*(&?\"" + re.escape(rid) + r"\"|[A-Z_][A-Za-z_.]*)\s*,\s*\"" + re.escape(r["label"]) + "\"", t)
        if not m:
            skipped.append((rid, "add_toggle call not found"))
            continue
        a, b = call_span(t, m.start())
        line = t[a:b]
        indent = re.match(r"\s*", line).group(0)
        if line.strip().startswith("F2Tunables.add_toggle"):
            t = t[:a] + t[b:]
        else:
            skipped.append((rid, "add_toggle is not its own statement: by hand"))
            continue
        files[p] = t
        # the const names that hold this id (any file)
        names = {f'&"{rid}"', f'"{rid}"'}
        bare: dict[str, set[str]] = {}
        for q in list((ROOT / "game").rglob("*.gd")) + list((ROOT / "rooms").rglob("*.gd")):
            s = files.get(str(q.relative_to(ROOT)).replace("\\", "/")) or q.read_text(encoding="utf-8", errors="replace")
            cn = re.search(r"^class_name\s+(\w+)", s, re.M)
            for cm in re.finditer(r"^const\s+(\w+)\s*(?::\s*StringName)?\s*=\s*&?\"" + re.escape(rid) + "\"", s, re.M):
                bare.setdefault(str(q.relative_to(ROOT)).replace("\\", "/"), set()).add(cm.group(1))  # Run 22 fix: a bare const only in its own file
                if cn:
                    names.add(cn.group(1) + "." + cm.group(1))
        reads = 0
        for q in list((ROOT / "game").rglob("*.gd")) + list((ROOT / "rooms").rglob("*.gd")):
            key = str(q.relative_to(ROOT)).replace("\\", "/")
            s = files.get(key) or q.read_text(encoding="utf-8", errors="replace")
            n0 = s
            for nm in names | bare.get(key, set()):
                s = re.sub(r"(?:bool\()?F2Tunables\.get_b\(\s*" + re.escape(nm) + r"\s*,[^()]*(?:\([^()]*\))?[^()]*\)\)?" if False else
                           r"F2Tunables\.get_b\(\s*" + re.escape(nm) + r"\s*,[^()\n]*(?:\([^()\n]*\)[^()\n]*)*\)", played, s)
            if s != n0:
                reads += n0.count("F2Tunables.get_b(") - s.count("F2Tunables.get_b(")
                files[key] = s
        tests = [str(tp.relative_to(ROOT)) for tp in (ROOT / "tests").glob("*.gd")
                 if any(nm in tp.read_text(encoding="utf-8", errors="replace") for nm in names if nm.startswith("&") or "." in nm)]
        done.append((rid, played, p, reads, tests))
    if not dry:
        for p, t in files.items():
            (ROOT / p).write_text(t, encoding="utf-8", newline="")
    print(f"== {tab}: {len(done)} retired{' (dry)' if dry else ''}, {len(skipped)} skipped")
    for rid, played, p, reads, tests in done:
        print(f"  RETIRED {rid:<30} played={played:<5} reads={reads} {p}" + (f"  TESTS: {', '.join(tests)}" if tests else ""))
    for rid, why in skipped:
        print(f"  SKIP    {rid:<30} {why}")
    return 0


if __name__ == "__main__" and not (len(sys.argv) > 1 and sys.argv[1] in ("--tidy", "--unwrap")):
    raise SystemExit(main())


def tidy(text: str) -> str:
    """Simplify what the literal reads leave behind (Run 22): `not true or X` -> X, `true and X` -> X, an empty func body -> pass."""
    t = text
    # Run 22: a literal is dropped only where it stands as its own operand (after `if `, `(`, `= `, `and `/`or `), never after == / !=
    for a, b in [(r"(?<=if )not true or ", ""), (r"(?<=if )not false and ", ""), (r"(?<=if )true and ", ""),
                 (r"(?<=[(] )true and |(?<=[(])true and ", ""), (r"(?<![=!<>]=) and true\b(?=\s*[:)])", ""),
                 (r"(?<=if )false or ", ""), (r"(?<![=!<>]=) or false\b(?=\s*[:)])", "")]:
        t = re.sub(a, b, t)
    lines = t.split("\n")
    out: list[str] = []
    for i, ln in enumerate(lines):
        out.append(ln)
        m = re.match(r"^(\t*)(static )?func .*:\s*(#.*)?$", ln)
        if m:
            ind = m.group(1) + "\t"
            j = i + 1
            while j < len(lines) and lines[j].strip() == "":
                j += 1
            if j >= len(lines) or not lines[j].startswith(ind):
                out.append(ind + "pass  # Run 22: its F2 rows retired (RETIRE_LIST R22-L*)")
    return "\n".join(out)


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "--tidy":
    for f in sys.argv[2:]:
        p = ROOT / f
        s = p.read_text(encoding="utf-8")
        t = tidy(s)
        if t != s:
            p.write_text(t, encoding="utf-8", newline="")
            print("tidied", f)


def unwrap_if_true(text: str) -> str:
    """`if true:` + its block -> the block one tab left (Run 22); `if false:` blocks are left for the lead."""
    lines = text.split("\n")
    out: list[str] = []
    i = 0
    while i < len(lines):
        dead = re.match(r"^(\t*)if (not true|false|.* and not true|.* and false):\s*(#.*)?$", lines[i])
        if dead:  # an always-false if (no else after it): drop it and its block
            ind = dead.group(1)
            j = i + 1
            while j < len(lines) and (lines[j].strip() == "" or lines[j].startswith(ind + "\t")):
                j += 1
            while j > i + 1 and lines[j - 1].strip() == "":
                j -= 1
            if not (j < len(lines) and re.match(r"^" + ind + r"(elif|else)\b", lines[j])):
                i = j
                continue
        m = re.match(r"^(\t*)if true:\s*(#.*)?$", lines[i])
        if m:
            ind = m.group(1)
            j = i + 1
            while j < len(lines) and (lines[j].strip() == "" or lines[j].startswith(ind + "\t")):
                j += 1
            while j > i + 1 and lines[j - 1].strip() == "":
                j -= 1
            if j < len(lines) and re.match(r"^" + ind + r"(elif|else)\b", lines[j]):
                out.append(lines[i])  # an else follows: leave it for the lead
                i += 1
                continue
            for k in range(i + 1, j):
                out.append(lines[k][1:] if lines[k].startswith("\t") else lines[k])
            i = j
            continue
        out.append(lines[i])
        i += 1
    return "\n".join(out)


if __name__ == "__main__" and len(sys.argv) > 1 and sys.argv[1] == "--unwrap":
    for f in sys.argv[2:]:
        p = ROOT / f
        s = p.read_text(encoding="utf-8")
        t = unwrap_if_true(s)
        if t != s:
            p.write_text(t, encoding="utf-8", newline="")
            print("unwrapped", f)
