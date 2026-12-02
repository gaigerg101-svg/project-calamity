"""Run 47 lead: merge one builder head into main and check it (tools/r46/merge.py with the Run 47 Desire guard).

  python tools/r47/merge.py <sha> "<message>" [--no-import]

1. git merge --no-ff <sha>; if untracked files main's own import made (.uid / .import) block it, move them to _to_delete/r47/ and retry once;
2. the Run 47 Desire guard: CLOSED paths unchanged vs v3-r37-final; in the other game/bosses/desire*.gd and rooms/finale/finale.gd every
   changed hunk lies inside '# R47 begin' / '# R47 end'; desire_visual.gd and desire_air_visual.gd are open (lane F);
3. import (own Godot slot), grep SCRIPT ERROR / Parse Error;
4. the save guard.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CLOSED = ["assets/bosses/desire_r15", "assets/bosses/desire_true", "game/story/ending_shot.gd", "game/story/cinema_shot.gd"]
OPEN = {"game/bosses/desire_visual.gd", "game/bosses/desire_air_visual.gd"}
HUNKED = ["game/bosses/desire*", "rooms/finale/finale.gd"]


def git(*a: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, text=True)


def guard_problems() -> list[str]:
    bad: list[str] = []
    g = git("diff", "--stat", "v3-r37-final", "--", *CLOSED).stdout.strip()
    if g:
        bad.append("closed paths changed:\n" + g)
    for n in git("diff", "--name-only", "v3-r37-final", "--", *HUNKED).stdout.split():
        if n in OPEN or n.endswith(".uid"):
            continue
        p = ROOT / n
        cur = p.read_text(encoding="utf-8").splitlines() if p.exists() else []
        inside = [False] * (len(cur) + 2)
        on = False
        for i, ln in enumerate(cur, 1):
            if "# R47 begin" in ln:
                on = True
            inside[i] = on
            if "# R47 end" in ln:
                on = False
        for ln in git("diff", "-U0", "v3-r37-final", "--", n).stdout.splitlines():
            m = re.match(r"@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", ln)
            if not m:
                continue
            start, cnt = int(m.group(1)), int(m.group(2) or "1")
            rows = range(start, start + cnt) if cnt else range(start, start + 2)  # a pure removal sits between start and start + 1
            if not any(inside[min(max(k, 0), len(cur) + 1)] for k in rows) or (cnt and not all(inside[min(k, len(cur) + 1)] for k in rows)):
                bad.append("%s: a change outside '# R47 begin/end' at new line %d" % (n, start))
    return bad


def main() -> int:
    sha, msg = sys.argv[1], sys.argv[2]
    do_import = "--no-import" not in sys.argv
    full = msg + "\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
    r = git("merge", "--no-ff", sha, "-m", full)
    if r.returncode != 0:
        blocked = re.findall(r"^\s+(\S+\.(?:uid|import))$", r.stderr + r.stdout, re.M)
        if blocked:
            dest = ROOT / "_to_delete" / "r47" / "merge_blockers"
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
    bad = guard_problems()
    print("DESIRE GUARD (R47): " + ("OK" if not bad else "FAIL\n" + "\n".join(bad)))
    if bad:
        return 3
    if do_import:
        env = dict(os.environ, CALAMITY_RUN_DIR="r47", CALAMITY_GODOT_SLOT="Local\\CalamityGodotR47Import")
        imp = subprocess.run([sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path",
                              str(ROOT), "--import"], capture_output=True, text=True, env=env, cwd=str(ROOT))
        errs = [ln for ln in (imp.stdout + imp.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        print("IMPORT exit %d, %d script errors" % (imp.returncode, len(errs)))
        for e in errs[:10]:
            print("  " + e)
    sg = subprocess.run([sys.executable, str(ROOT / "tools" / "gg_save_guard.py")], capture_output=True, text=True, cwd=str(ROOT))
    out = (sg.stdout + sg.stderr).strip()
    print("SAVE GUARD: " + (out.splitlines()[-1] if out else "(no output)"))
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--guard":
        b = guard_problems()
        print("DESIRE GUARD (R47): " + ("OK" if not b else "FAIL\n" + "\n".join(b)))
        sys.exit(1 if b else 0)
    sys.exit(main())
