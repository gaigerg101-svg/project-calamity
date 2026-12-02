"""Run 63 R (L2): writes release/PROMPT_LOG.md: every kickoff prompt of the project in the order it was added to git
(docs/kickoff/*.md, docs/goal*/KICKOFF.txt), with its date, path, its own first heading and, for the short paste lines,
the text itself. Facts only from the repo; GG checks it.
  python tools/r63r/prompt_log.py
"""
from __future__ import annotations

import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "release" / "PROMPT_LOG.md"
SECRET = re.compile(r"(sk-[A-Za-z0-9_\-]{8,}|api[_-]?key\s*[:=]\s*\S+|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,})", re.I)


def added() -> list[tuple[str, str]]:
    out = subprocess.run(["git", "-C", str(ROOT), "log", "--reverse", "--diff-filter=A", "--name-only",
                          "--date=format:%Y-%m-%d %H:%M", "--format=@@%ad", "--", "docs/kickoff", "docs/goal*/KICKOFF.txt"],
                         capture_output=True, text=True, encoding="utf-8", check=True).stdout
    rows: list[tuple[str, str]] = []
    seen: set[str] = set()
    date = ""
    for ln in out.splitlines():
        ln = ln.strip()
        if ln.startswith("@@"):
            date = ln[2:]
        elif ln and ln not in seen and (ROOT / ln).exists():
            seen.add(ln)
            rows.append((date, ln))
    return rows


def heading(p: Path) -> str:
    for ln in p.read_text(encoding="utf-8", errors="replace").splitlines():
        s = ln.strip()
        if s:
            s = s.lstrip("#").strip()
            return (s[:140] + " ...") if len(s) > 140 else s
    return ""


def clean(s: str) -> str:
    return SECRET.sub("[removed]", s)


def main() -> int:
    rows = added()
    L: list[str] = [
        "# Project Calamity: prompt log (draft)",
        "",
        "Studio Havoc · AME 294 Games and AI · Fall 2026. **Draft for GG to edit; due 9 Dec.**",
        "",
        "How the game was made: GG wrote what he wanted after playing each build (his words are kept verbatim in each brief,",
        "typos and all). A lead agent turned them into a written brief (a \"kickoff\") with rows, checks and a clock; builder agents",
        "worked from it in their own copies of the project; GG played the result and wrote the next notes. The briefs live in the",
        "dev repo under `docs/kickoff/`; from Run 57 on, the one-line paste that started each run is `docs/goalNN/KICKOFF.txt`.",
        "",
        f"{len(rows)} prompt files, oldest first (the date is when the file entered git).",
        "",
        "| # | Added | File | First line |",
        "|---|---|---|---|",
    ]
    for i, (d, f) in enumerate(rows, 1):
        L.append(f"| {i} | {d} | `{f}` | {clean(heading(ROOT / f)).replace('|', '/')} |")
    L += ["", "## The paste lines that started the last runs (verbatim)", ""]
    for d, f in rows:
        if f.endswith("KICKOFF.txt"):
            txt = clean((ROOT / f).read_text(encoding="utf-8", errors="replace").strip())
            L += [f"### `{f}` ({d})", "", "```", txt, "```", ""]
    L += ["## [GG: fill in]", "", "- Which prompts mattered most and why.", "- What did not work (the reports in `docs/reports/` list it run by run).", ""]
    OUT.write_text("\n".join(L), encoding="utf-8", newline="\n")
    print(f"PROMPT_LOG rows={len(rows)} -> {OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
