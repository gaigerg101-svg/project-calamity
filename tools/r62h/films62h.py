#!/usr/bin/env python3
"""Run 62 lane H: the three other route bosses filmed IN GAME per tick, one process a move, in sequence through the slot (silent, windowed 640x360,
--fixed-fps 60), with the tools their own lanes built: Rimefang through the r51q audit recorder (log.jsonl + t*.png; tools/r51q/audit_check.py reads
hold / pop / floor / stall), the Rot Serpent through tools/r58b/serpent_film.gd, the Iron Procession through tools/r57w/grey_film.gd.
python tools/r62h/films62h.py <boss> <out dir> [move ...]      boss = rime | serpent | machine; no move = the boss's list below
Prints one line per run: the boss, the move, the exit code, the PNG count, the SCRIPT ERROR count."""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r62")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r62h")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR62X")
from godot_slot import run_godot  # noqa: E402

BASE = ["--fixed-fps", "60", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--path", str(ROOT)]
LISTS = {
    "rime": ["line_pounce", "flame_pounce", "claw_string", "tail_sweep", "charge_rake", "ground_slam", "ice_lances", "back_leap"],
    "serpent": ["erupt", "lunge", "arch", "burst", "spears", "root_lance", "seed_spray"],
    "machine": ["sweep", "bolt", "mortar", "ram", "stomp", "belly_drop", "vent_burst", "leg_sweep", "leap_slam", "charge_stomp", "vent_fan"],
}


def args_for(boss: str, move: str, out: Path) -> list[str]:
    if boss == "rime":
        d = out / move
        d.mkdir(parents=True, exist_ok=True)
        if move.startswith("state_"):
            spec = [f"--q_state={move[6:]}", "--q_state_at=70", "--max_s=10"]
        elif move == "entrance":
            spec = ["--jump=1", "--max_s=6", "--audit_from=0"]
        else:
            spec = [f"--force={move}", "--max_s=5"]
        return BASE + ["res://tools/r51q/audit.tscn", "--", "--arena=49", "--fights=1", "--bot=none"] + spec + \
            ["--f2.r50_telegraphs=on", "--f2.r50_frames=on", "--f2.r50_new_attacks=on", f"--audit_dir={d.as_posix()}"]
    if boss == "serpent":
        if move == "death":
            return BASE + ["res://tools/r58b/serpent_film.tscn", "--", f"--out={out.as_posix()}", "--kill=1", "--on=1", "--ticks=200"]
        return BASE + ["res://tools/r58b/serpent_film.tscn", "--", f"--out={out.as_posix()}", f"--move={move}", "--on=1", "--ticks=260"]
    if boss == "machine":
        if move in ("break", "death"):
            return BASE + ["res://tools/r57w/grey_film.tscn", "--", f"--out={out.as_posix()}", f"--seg={move}"]
        return BASE + ["res://tools/r57w/grey_film.tscn", "--", f"--out={out.as_posix()}", "--seg=stomp", f"--move={move}"]
    raise SystemExit("boss?")


def main() -> int:
    boss, out = sys.argv[1], Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    moves = sys.argv[3:] or LISTS[boss]
    for m in moves:
        r = run_godot(args_for(boss, m, out), timeout_s=240)
        txt = (getattr(r, "stdout", "") or "") + (getattr(r, "stderr", "") or "")
        (out / f"{m}.log").write_text(txt, encoding="utf-8", errors="replace")
        pngs = sum(1 for _ in out.rglob(f"*{m}*/*.png")) if boss != "rime" else sum(1 for _ in (out / m).glob("*.png"))
        print(f"{boss} {m} exit {r.returncode} pngs {pngs} script_errors {txt.count('SCRIPT ERROR')}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
