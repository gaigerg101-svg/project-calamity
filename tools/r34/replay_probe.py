#!/usr/bin/env python3
"""Run 34 T item 4: does a beat replay the same? Jump to a beat, play the same 30 s tape (data/test/routes/probe_30s.json) N times under
Movie Maker's rules (--fixed-fps 60, windowed, no vsync), print the hero's x, y, health, the enemies and the purse at the end of each run,
and compare. Same = every run's x and y within 1 px.
  CALAMITY_RUN_DIR=r34 CALAMITY_GODOT_SLOT='Local\CalamityGodotR34T' python tools/r34/replay_probe.py [beat] [runs] [ticks] [route] [--seed]
(--seed: the jump seeds the global RNG; see game/test/jump_to.gd `seed_rng`)."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

beat = sys.argv[1] if len(sys.argv) > 1 else "forest_shrine"
import json  # noqa: E402

if any(b["id"] == beat and b.get("no_capture") for b in json.loads((ROOT / "data/test/jumps.json").read_text(encoding="utf-8"))["beats"]):
    sys.exit(f"REFUSED: {beat} is past the Hall's gate: probes stop there (GG)")
runs = int(sys.argv[2]) if len(sys.argv) > 2 else 3
ticks = int(sys.argv[3]) if len(sys.argv) > 3 else 1800
route = sys.argv[4] if len(sys.argv) > 4 else "probe_30s"
extra = [a for a in sys.argv[1:] if a == "--seed"]
rows = []
for i in range(runs):
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--disable-vsync", "--fixed-fps", "60",
           "--quit-after", str(ticks + 1500), "res://rooms/showcase/title.tscn", "--", f"--jump={beat}", f"--probe={ticks}", f"--route={route}"] + extra
    r = run_godot(cmd, timeout_s=240)
    m = re.findall(r"PROBE x=\S+ y=\S+ hp=\S+ enemies=\d+ esum=\S+ ichor=\d+ tick=\d+", r.stdout)
    err = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln or ln.startswith("ERROR")]
    rows.append(m[-1] if m else f"NO PROBE LINE (exit {r.returncode}) {r.stdout[-300:]}")
    print(f"run {i + 1}: {rows[-1]}" + (f"  [{len(err)} error lines]" if err else ""), flush=True)
xs = []
for row in rows:
    m = re.search(r"x=(\S+) y=(\S+)", row)
    if m:
        xs.append((float(m.group(1)), float(m.group(2))))
if len(xs) == runs:
    dx = max(x for x, _ in xs) - min(x for x, _ in xs)
    dy = max(y for _, y in xs) - min(y for _, y in xs)
    same = dx <= 1.0 and dy <= 1.0
    print(f"RESULT {'REPLAYS THE SAME' if same else 'DIFFERENT'}: dx={dx:.4f} px, dy={dy:.4f} px over {runs} runs of {ticks} ticks from {beat}")
    sys.exit(0 if same else 1)
print("RESULT NO DATA")
sys.exit(2)
