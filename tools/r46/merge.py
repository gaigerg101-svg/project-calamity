"""Run 46 lead: merge one builder head into main and check it (Run 45 LEARNED 7).

  python tools/r46/merge.py <sha> "<message>" [--no-import]

1. git merge --no-ff <sha>; if untracked files main's own import made (.uid / .import) block it, move them to _to_delete/r46/ and retry once;
2. the Desire guard (must be empty);
3. import (own Godot slot, never a walk's), grep SCRIPT ERROR / Parse Error;
4. the save guard (GG's own playtest log is reported, never silently accepted).
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUARD = ["game/bosses/desire*", "assets/bosses/desire_r15", "assets/bosses/desire_true", "rooms/finale/finale.gd",
         "game/story/ending_shot.gd", "game/story/cinema_shot.gd"]


def git(*a: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True)


def main() -> int:
    sha, msg = sys.argv[1], sys.argv[2]
    do_import = "--no-import" not in sys.argv
    full = msg + "\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
    r = git("merge", "--no-ff", sha, "-m", full)
    if r.returncode != 0:
        blocked = re.findall(r"^\s+(\S+\.(?:uid|import))$", r.stderr + r.stdout, re.M)
        if blocked:
            dest = ROOT / "_to_delete" / "r46" / "merge_blockers"
            for b in blocked:
                p = ROOT / b
                if p.exists():
                    (dest / b).parent.mkdir(parents=True, exist_ok=True)
                    shutil.move(str(p), str(dest / b))
            print("moved %d blocking files to %s" % (len(blocked), dest))
            r = git("merge", "--no-ff", sha, "-m", full)
        if r.returncode != 0:
            print("MERGE FAILED\n" + r.stdout + r.stderr)
            return 2
    print(git("log", "--oneline", "-1").stdout.strip())
    g = git("diff", "--stat", "v3-r37-final", "--", *GUARD).stdout.strip()
    print("DESIRE GUARD: " + ("EMPTY" if not g else "NOT EMPTY\n" + g))
    if g:
        return 3
    if do_import:
        env = dict(os.environ, CALAMITY_RUN_DIR="r46", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR46Import")
        imp = subprocess.run([sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path",
                              str(ROOT), "--import"], capture_output=True, text=True, env=env, cwd=str(ROOT))
        errs = [ln for ln in (imp.stdout + imp.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        print("IMPORT exit %d, %d script errors" % (imp.returncode, len(errs)))
        for e in errs[:10]:
            print("  " + e)
    sg = subprocess.run([sys.executable, str(ROOT / "tools" / "gg_save_guard.py")], capture_output=True, text=True, cwd=str(ROOT))
    print("SAVE GUARD: " + (sg.stdout + sg.stderr).strip().splitlines()[-1] if (sg.stdout + sg.stderr).strip() else "SAVE GUARD: (no output)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
