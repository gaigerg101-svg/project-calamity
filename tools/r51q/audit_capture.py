"""Run 51 lane Q: the audit's in-game per-tick captures (windowed, --fixed-fps 60, each <= 5 min wall), through the lane's Godot slot.
  python tools/r51q/audit_capture.py <name> [<name> ...] [--rows=on|off] [--out=<dir>] [--png=0] [--extra="--f2.r51_fixes=on ..."]
  python tools/r51q/audit_capture.py --list
Each capture runs tools/r51q/audit.tscn (the lead's runner + tools/r51q/audit_rec.gd) and writes <out>/<name>_<rows>/ (log.jsonl, t*.png),
then prints tools/r51q/audit_check.py's line for it. --rows=on: the R50 rows ON as shipped (R51 rows at their defaults); off: the R50 rows OFF.
Needs CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT / CALAMITY_USER_TAG (the lane's own slot)."""
from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
DEF_OUT = Path("C:/Users/gaige/calamity-captures/r51q")

MOVES = ["claw_string", "line_pounce", "wall_launch", "tumble_roll", "ice_lances", "ground_slam", "chain_dive", "back_leap", "flame_pounce",
         "bounce_ball", "tail_sweep", "tail_sweep_teach", "charge_rake", "wall_swipe"]
STATES = {"stagger": 6, "ride": 8, "plea": 8, "death": 16, "break2": 9, "break3": 9}
SPECS: dict[str, list[str]] = {}
for m in MOVES:
    SPECS[m] = [f"--force={m}", "--max_s=5"]
for s, secs in STATES.items():
    SPECS[s] = [f"--force_state={s}", f"--max_s={secs}"]
SPECS["entrance"] = ["--jump=1", "--max_s=6", "--audit_from=0"]
for s, secs in STATES.items():  # the same states handed over once he stands in PLAN (tools/r51q/audit_rec.gd --q_state): never mid-bound
    SPECS[s + "_g"] = [f"--q_state={s}", "--q_state_at=70", f"--max_s={secs + 2}"]
SPECS["entrance_g"] = ["--q_state=entrance", "--q_state_at=70", "--max_s=6"]
SPECS["wall_launch_w"] = ["--force=wall_launch", "--max_s=6", "--hero_at=120,1000"]
SPECS["wall_swipe_w"] = ["--force=wall_swipe", "--max_s=6", "--hero_at=120,1000"]
SPECS["wall_launch_e"] = ["--force=wall_launch", "--max_s=6", "--hero_at=1800,1000"]
SPECS["wall_swipe_p"] = ["--force=wall_swipe", "--max_s=6", "--hero_at=420,1000"]  # the pillar's east face (x 208) near the hero
SPECS["p2person"] = ["--jump=1", "--bot=person", "--max_s=22", "--boss_pct=60"]
SPECS["p1person40"] = ["--jump=1", "--bot=person", "--max_s=40"]  # the lane check's three logs, per tick: full health
SPECS["p2person40"] = ["--jump=1", "--bot=person", "--max_s=40", "--boss_pct=60"]
SPECS["p3person40"] = ["--jump=1", "--bot=person", "--max_s=40", "--boss_pct=30"]  # lane T's P2 log (t1124: two bounds back to back), every R50 + R51 row ON via --extra
SPECS["free"] = ["--max_s=10"]  # idle, walk, gallop between his own picks (he stands still: --bot=none)
SPECS["far"] = ["--max_s=8", "--hero_at=300,1000"]  # the hero far: the gait (gallop) toward him
SPECS["p2free"] = ["--max_s=10", "--boss_pct=60"]
SPECS["p3free"] = ["--max_s=10", "--boss_pct=30"]

ON = ["--f2.r50_telegraphs=on", "--f2.r50_frames=on", "--f2.r50_new_attacks=on"]
OFF = ["--f2.r50_telegraphs=off", "--f2.r50_frames=off", "--f2.r50_new_attacks=off"]


def main() -> int:
    if "--list" in sys.argv:
        for k, v in SPECS.items():
            print(k, " ".join(v))
        return 0
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {a.split("=", 1)[0][2:]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    rows = opt.get("rows", "on")
    out = Path(opt.get("out", str(DEF_OUT)))
    extra = opt.get("extra", "").split()
    if any("*" in e for e in extra):  # no wildcards: "--f2.r51_*=on" left R51 TRANSITIONS off in pass 3 (02:50, its ROWS line); name every row
        print("audit_capture: no wildcards in --extra (name each row: --f2.r51_transitions=on ...)")
        return 2
    tag = opt.get("tag", rows)
    from godot_slot import run_godot  # noqa: E402
    for n in names:
        if n not in SPECS:
            print("unknown capture", n)
            continue
        d = out / f"{n}_{tag}"
        if d.exists():
            shutil.rmtree(d)
        d.mkdir(parents=True, exist_ok=True)
        args = ([] if opt.get("realtime") == "1" else ["--fixed-fps", "60"]) + ["--path", str(ROOT), "res://tools/r51q/audit.tscn", "--", "--arena=49", "--fights=1"] + ([] if any(a.startswith("--bot=") for a in SPECS[n]) else ["--bot=none"]) + SPECS[n] + \
            (ON if rows == "on" else OFF) + extra + [f"--audit_dir={d.as_posix()}"] + (["--audit_png=0"] if opt.get("png") == "0" else []) + (["--audit_ft=1"] if opt.get("realtime") == "1" else [])
        rr = run_godot(args, timeout_s=int(opt.get("timeout", "280")))
        (d / "godot.txt").write_text(rr.stdout or "", encoding="utf-8", newline="\n")
        bad = [ln for ln in (rr.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln][:5]
        keep = [ln for ln in (rr.stdout or "").splitlines() if ln.startswith("R46F ROWS") or ln.startswith("R46F FORCE") or ln.startswith("R46F FIGHT") or ln.startswith("R51Q")]
        print(f"## {n} ({rows}) exit {rr.returncode} pngs {len(list(d.glob('t*.png')))}")
        for ln in keep:
            print("   ", ln[:400])
        for ln in bad:
            print("   ERR", ln[:300])
        subprocess.run([sys.executable, str(ROOT / "tools/r51q/audit_check.py"), str(d)], check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
