#!/usr/bin/env python3
"""Run 57 lead (step 0 item 7): the lead-owned registration hunks, added BEFORE the lanes branch. Every edit hits exactly ONE site
(asserted: Run 22 lesson 1) and sits inside `# R57 begin` / `# R57 end`. Re-running is refused (the markers are already there).

  python tools/r57/step0_hunks.py
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def edit(rel: str, old: str, new: str) -> None:
    p = ROOT / rel
    s = p.read_text(encoding="utf-8")
    assert new not in s, f"{rel}: already applied"
    assert s.count(old) == 1, f"{rel}: expected 1 site of {old!r}, found {s.count(old)}"
    p.write_text(s.replace(old, new), encoding="utf-8", newline="\n")
    print("OK", rel)


def main() -> int:
    # 1. BOSSES > R57 WASTELAND BOSS and WORLD > R57 MOONSHOT at setup, right after R42Enemies' rows (Loadout.register_f2: every entry path)
    old = "\tR42Enemies.register_f2()  # Run 43 E: BOSSES > R42 NEW ENEMIES, R42 WARDEN'S EYE and R43 DRAWN SOLDIERS at setup (they registered lazily at the first spawn)\n"
    edit("game/autoload/loadout.gd", old,
         old + "\t# R57 begin\n\tR57Scope.register_f2()  # Run 57 lead: BOSSES > R57 WASTELAND BOSS and WORLD > R57 MOONSHOT at setup, OFF\n\t# R57 end\n")
    # 2. STORY > R57 NO FALL at the top of Story.register_f2() (the title's setup)
    old = "static func register_f2() -> void:\n\tKit.register_f2()  # Run 30 S: F2 STORY > R30 START WITH NOTHING\n"
    edit("game/story/story.gd", old,
         "static func register_f2() -> void:\n\t# R57 begin\n\tR57Scope.register_story()  # Run 57 lead: STORY > R57 NO FALL at setup, OFF\n\t# R57 end\n"
         "\tKit.register_f2()  # Run 30 S: F2 STORY > R30 START WITH NOTHING\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
