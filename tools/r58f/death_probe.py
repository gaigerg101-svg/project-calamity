#!/usr/bin/env python3
"""Run 58 F: THE DEATH-TO-CONTROL PROBE, one command (capture-free; tools/r58f/death_probe.gd does the playing: read its header).

  python tools/r58f/death_probe.py [--spots=forest_wake,snow_s1,...] [--label=before] [--timeout=560] [--f2.<row>=<on|off>] [--md=<out.md>]

Per spot (a JUMP TO id; areas and bosses, never Desire): it plays into the spot, dies twice, and prints per death the seconds from the lethal
hit to the first accepted input (as a player at 60 Hz feels it: every frame at least 16.7 ms, a reload's long frame whole), the ticks, the
reload, the ticks from the reload to control (> 60: an entrance or a hold replayed) and the worst frame. Output: proofs/r58/f/death_<label>.json
and a markdown table on stdout (and --md). Exit 0 always; a FAIL word marks a death over 2.0 s or a spot that never gave control.
Env: CALAMITY_RUN_DIR / CALAMITY_USER_TAG / CALAMITY_GODOT_SLOT as every lane run (its own user://: GG's saves untouched).
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r58")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r58f")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR58F")
from godot_slot import run_godot  # noqa: E402

BAR_S = 2.0


def table(j: dict, label: str) -> str:
    lines = [f"### Death to control: {label} (lethal hit -> first accepted input; s as played at 60 Hz)",
             "| spot | scene | first visit: control (s) | death 1 (s) | death 2 (s) | reload? | reload -> control (ticks) | entrance after the death? | worst frame (ms) | |",
             "|---|---|---|---|---|---|---|---|---|---|"]
    for r in j.get("results", []):
        ds = r.get("deaths", [])
        def cell(i: int) -> str:
            if i >= len(ds):
                return "-"
            d = ds[i]
            if d.get("ctrl_f", -1) < 0:
                return "none"
            return f"{d.get('ctrl_s_player', 0):.2f} ({d['ctrl_f']} t)"
        rel = [d for d in ds if d.get("reload_f", -1) >= 0]
        r2c = ", ".join(str(d.get("reload_to_ctrl_f", -1)) for d in rel) or "-"
        ent = []
        for d in ds:
            bits = []
            if d.get("beat_after_reload"):
                bits.append("beat " + d["beat_after_reload"])
            if d.get("reload_to_ctrl_f", -1) > 60:
                bits.append("held %d t" % d["reload_to_ctrl_f"])
            for k, v in (d.get("flags") or {}).items():
                if k in ("entrance_on",) or (k == "entrance_f_max" and v >= 0):
                    bits.append(f"{k}={v}")
            ent.append("; ".join(bits) or "no")
        worst = max([float(d.get("worst_ms", 0)) for d in ds] or [0])
        bad = [d for d in ds if d.get("ctrl_f", -1) < 0 or float(d.get("ctrl_s_player", 99)) > BAR_S] or r.get("error")
        fs = r.get("first_ctrl_f", -1)
        lines.append(f"| {r['spot']} | {Path(r.get('scene', '') or '-').name} | {fs / 60.0:.1f} | {cell(0)} | {cell(1)} | {'yes' if rel else 'no'} | {r2c} | {' / '.join(ent) if ds else '-'} | {worst:.0f} | {('FAIL ' + str(r.get('error', ''))).strip() if bad else ''} |")
    return "\n".join(lines)


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    label = args.get("label", "local")
    out = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r58") / "f" / f"death_{label}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()
    extra = [f"--out={out}"] + ([f"--spots={args['spots']}"] if args.get("spots") else []) + [a for a in sys.argv[1:] if a.startswith("--f2.")]
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60",
           "res://tools/r58f/death_probe.tscn", "--"] + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "560")))
    errs = [ln for ln in r.stdout.splitlines() if "SCRIPT ERROR" in ln or ln.startswith("ERROR")]
    for ln in r.stdout.splitlines():
        if ln.startswith("R58F_PROBE"):
            print(ln)
    print(f"godot rc {r.returncode} timed_out {getattr(r, 'timed_out', None)}; SCRIPT ERROR / ERROR lines: {len(errs)}")
    for ln in errs[:12]:
        print("  " + ln[:220])
    if not out.exists():
        print("no result file:", out)
        return 0
    text = table(json.loads(out.read_text(encoding="utf-8")), label)
    print(text)
    if args.get("md"):
        Path(args["md"]).write_text(text + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
