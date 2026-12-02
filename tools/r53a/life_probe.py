#!/usr/bin/env python3
"""Run 53 lane A: R53 WORLD ANIM per tick, ON beside OFF (the lead's eye gate). Runs tools/r53a/life_probe.tscn twice (windowed, --fixed-fps 60,
the same scripted input), then writes 3x contact strips: for each tick range, the ON row above the OFF row, a crop around the hero's feet.

  python tools/r53a/life_probe.py [--beat=snow_s4] [--from=30] [--to=330] [--out=<abs dir>] [--timeout=200]

Out: <out>/on/NNNN.png, <out>/off/NNNN.png (frames, not committed), <out>/strip_<a>_<b>.png (committed), <out>/summary.json.
"""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

CW, CH, SCALE, WRAP = 120, 72, 3, 10


def run(row: str, out: Path, a: dict) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    for f in out.glob("*.png"):
        f.unlink()
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--fixed-fps", "60", "res://tools/r53a/life_probe.tscn", "--",
           f"--out={out}", f"--beat={a.get('beat', 'snow_s4')}", f"--from={a.get('from', '30')}", f"--to={a.get('to', '330')}",
           f"--f2.r53_world_anim={row}", f"--f2.r53_audio={a.get('audio', 'off')}"] + (["--pole"] if a.get("pole") == "1" else []) + (["--perch"] if a.get("perch") == "1" else []) + (["--ring"] if a.get("ring") == "1" else []) + [f"--f2.{x}=on" for x in a.get("also", "").split(",") if x]
    r = run_godot(cmd, timeout_s=int(a.get("timeout", "200")))
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    rows = json.loads((out / "ticks.json").read_text(encoding="utf-8")) if (out / "ticks.json").exists() else []
    return {"exit": r.returncode, "errors": errs[:5], "rows": rows}


def crop(path: Path, x: int, y: int) -> Image.Image:
    im = Image.open(path).convert("RGB")
    box = (x - CW // 2, y - CH + 14, x + CW // 2, y + 14)
    return im.crop(box).resize((CW * SCALE, CH * SCALE), Image.NEAREST)


def main() -> int:
    a = dict(x[2:].split("=", 1) for x in sys.argv[1:] if x.startswith("--") and "=" in x)
    os.environ.setdefault("CALAMITY_RUN_DIR", "r53")
    os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r53a")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR53A")
    out = Path(a.get("out", str(ROOT / "proofs" / "r53" / "a" / "life")))
    res = {row: run(row, out / row, a) for row in ((a["only"],) if a.get("only") else ("on", "off"))}
    if a.get("only"):
        print("errors:", res[a["only"]]["errors"])
        print(json.dumps(res[a["only"]]["rows"][-1]))
        return 0
    on_rows = {r["t"]: r for r in res["on"]["rows"]}
    off_rows = {r["t"]: r for r in res["off"]["rows"]}
    ticks = sorted(set(on_rows) & set(off_rows))
    puff_t = [t for t in ticks if on_rows[t]["grains"] > 0]
    swing_t = [t for t in ticks if on_rows[t].get("dx", 0) != 0 or (t - 1 in on_rows and on_rows[t - 1].get("dx", 0) != 0)]
    strips = []
    def sheet(name: str, sel: list[int], centre) -> None:
        cw, chh, sc = 72, 48, 4
        rows_n = (len(sel) + WRAP - 1) // WRAP
        cell_h = chh * sc + 14
        im = Image.new("RGB", (WRAP * (cw * sc + 4), rows_n * 3 * cell_h), (40, 44, 58))
        d = ImageDraw.Draw(im)
        for k, t in enumerate(sel):
            cx, ry = (k % WRAP) * (cw * sc + 4), (k // WRAP) * 3 * cell_h
            x, y = centre(t)
            box = (x - cw // 2, y - chh // 2, x + cw // 2, y + chh // 2)
            a_ = Image.open(out / "on" / f"{t:04d}.png").convert("RGB").crop(box)
            b_ = Image.open(out / "off" / f"{t:04d}.png").convert("RGB").crop(box)
            diff = a_.copy()
            pa, pb, pd = a_.load(), b_.load(), diff.load()
            nd = 0
            for yy in range(chh):
                for xx in range(cw):
                    if pa[xx, yy] != pb[xx, yy]:
                        pd[xx, yy] = (255, 0, 255)
                        nd += 1
            for j, (img, lab) in enumerate(((a_, "ON"), (b_, "OFF"), (diff, f"DIFF {nd}px"))):
                im.paste(img.resize((cw * sc, chh * sc), Image.NEAREST), (cx, ry + j * cell_h + 12))
                d.text((cx + 2, ry + j * cell_h), f"t{t} {lab}", fill=(230, 230, 230))
        im.save(out / name)
        strips.append(name)
    for i in range(0, len(puff_t), 30):
        ch = puff_t[i:i + 30]
        sheet(f"puffs_{ch[0]:04d}_{ch[-1]:04d}.png", ch, lambda t: (on_rows[t]["x"] - 10, on_rows[t]["y"] - 10))
    if swing_t:
        s0 = swing_t[0]
        sel = [t for t in ticks if s0 - 2 <= t <= s0 + 44]
        sheet(f"lantern_{sel[0]:04d}_{sel[-1]:04d}.png", sel, lambda t: (on_rows[t]["lx"], on_rows[t]["ly"] - 24))
    lift_t = [t for t in ticks if t - 1 in on_rows and on_rows[t].get("lifts", 0) != on_rows[t - 1].get("lifts", 0)]
    shake_t = [t for t in ticks if t - 1 in on_rows and on_rows[t].get("shakes", 0) != on_rows[t - 1].get("shakes", 0)]
    if shake_t:
        s0 = shake_t[0]
        sel = [t for t in ticks if s0 - 2 <= t <= s0 + 21]
        sheet(f"snag_{sel[0]:04d}_{sel[-1]:04d}.png", sel, lambda t: (on_rows[t]["x"] + 30, on_rows[t]["y"] - 95))
    shiv_t = [t for t in ticks if t - 1 in on_rows and on_rows[t].get("shivers", 0) != on_rows[t - 1].get("shivers", 0)]
    if shiv_t:
        v0 = shiv_t[0]
        sel = [t for t in ticks if v0 - 2 <= t <= v0 + 27]
        rx, ry = on_rows[v0]["x"] + 26, on_rows[v0]["y"] - 40
        sheet(f"rings_{sel[0]:04d}_{sel[-1]:04d}.png", sel, lambda t: (rx, ry))
    if lift_t:
        l0 = lift_t[0]
        sel = [t for t in ticks if l0 - 4 <= t <= l0 + 29]
        sheet(f"flag_{sel[0]:04d}_{sel[-1]:04d}.png", sel, lambda t: (on_rows[t]["x"], on_rows[t]["y"] - 30))
    busy = puff_t + swing_t + lift_t
    last_on = res["on"]["rows"][-1] if res["on"]["rows"] else {}
    summ = {"on_exit": res["on"]["exit"], "off_exit": res["off"]["exit"], "errors": res["on"]["errors"] + res["off"]["errors"],
            "ticks": len(ticks), "busy_ticks": len(busy), "puffs": last_on.get("puffs"), "swings": last_on.get("swings"),
            "max_grains": max((r["grains"] for r in res["on"]["rows"]), default=0), "off_max_grains": max((r["grains"] for r in res["off"]["rows"]), default=0),
            "lantern_x": last_on.get("lantern_x"), "lifts": last_on.get("lifts"), "shakes": last_on.get("shakes"), "shivers": last_on.get("shivers"), "hero_x_end": last_on.get("hx"), "strips": strips}
    (out / "summary.json").write_text(json.dumps(summ, indent=1), encoding="utf-8")
    print(json.dumps(summ, indent=1))
    return 0 if not summ["errors"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
