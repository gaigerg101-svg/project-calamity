"""Run 63 H (the critic's H2): does any of the Headmaster's moves NEED a move the hex can seal? The person bot's fights with each seal held the WHOLE
fight beside the same fights with none (row OFF: his own hexes never cast; the same seeds), at real damage, level 7, 7 HP.

    python tools/r63h/hex.py [--fights=6] [--seed=1]

RED when a seal raises one move's hits by more than 2 over the none case (a move whose only dodge was the sealed thing). The sword's person bot never
presses the special, never hooks and never double-jumps, so a seal that changes nothing for it is GREEN by construction: the claims do not measure the hex
(said in docs/goal63/MOMENTS_headmaster.md); this only proves the fight is dodgeable on the floor with each seal on.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def run(force: str, fights: int, seed: int) -> dict:
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r63")
    env.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r63h")
    env.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR63BH")
    user = [f"--fights={fights}", f"--seed={seed}", "--hp=7", "--xp=135", "--rows_off=r63_boss_wh"]
    if force:
        user.append(f"--hex_force={force}")
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", str(120 + fights * 200), "--", "--headless", "--audio-driver", "Dummy",
           "--fixed-fps", "60", "--path", str(ROOT), "res://tools/r60b/boss_balance.tscn", "--"] + user
    p = subprocess.run(cmd, env=env, cwd=str(ROOT), capture_output=True, text=True, errors="replace")
    m = re.search(r"hits_by_move=(\{[^}]*\})", p.stdout)
    w = re.search(r"wins=(\d+)/(\d+)", p.stdout)
    return {"hits": json.loads(m.group(1)) if m else {}, "wins": w.group(0) if w else "?", "errors": p.stdout.count("SCRIPT ERROR")}


def main() -> int:
    fights, seed = 6, 1
    for a in sys.argv[1:]:
        if a.startswith("--fights="):
            fights = int(a.split("=", 1)[1])
        elif a.startswith("--seed="):
            seed = int(a.split("=", 1)[1])
    base = run("", fights, seed)
    print(f"R63H HEX none: {base['wins']} hits={base['hits']} errors={base['errors']}")
    code = 0
    for k in ("double_jump", "grapple", "special"):
        r = run(k, fights, seed)
        worse = {mv: n for mv, n in r["hits"].items() if n > int(base["hits"].get(mv, 0)) + 2}
        verdict = "RED" if worse else "GREEN"
        code = code or (1 if worse else 0)
        print(f"R63H HEX {k}: {verdict} {r['wins']} hits={r['hits']} worse={worse} errors={r['errors']}")
    return code


if __name__ == "__main__":
    sys.exit(main())
