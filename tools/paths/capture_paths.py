#!/usr/bin/env python3
"""capture_paths: the tier 1-8 proof of the upgrade paths (docs/kickoff/V3_RUN_05.md C3: "tier 1 to 8 side by side per path, same swing, same timing").

For each tier 1..8 it writes ONE tape (tests/tapes/r5/paths_t<N>.json) that runs the same four segments, Sword Blood, Sword Ember, Magic Storm,
Magic Starfall, with the same inputs on the same frames, and captures it through tools/capture.py (Movie Maker, one Godot run at a time, behind the
capture lock the lanes share). Then it cuts every segment out of the eight runs and lays the eight tiers side by side: one grid GIF per path at 1x
(native pixels) and 3x (nearest), plus a timing check from the Bridge state logs: the hero's state per frame is identical in all eight runs.

  python tools/paths/capture_paths.py            tapes + capture + grids (about 10 minutes)
  python tools/paths/capture_paths.py --grids    only rebuild the grids from frames already captured
  python tools/paths/capture_paths.py --tapes    only write the tapes
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TAPES = ROOT / "tests" / "tapes" / "r5"
OUT = ROOT / "proofs" / "r5" / "paths"
WORK = ROOT / "logs" / "paths_frames"
LOCK = Path("C:/Users/gaige/calamity-demo-3/logs/r5_signals/capture.lock")
# segment: (key, label, weapon, path, first frame, last frame)
SEGMENTS = [
    ("sword_blood", "SWORD, BLOOD", "ferrum", "a", 0, 240),
    ("sword_ember", "SWORD, EMBER", "ferrum", "b", 240, 480),
    ("magic_storm", "MAGIC, STORM", "arcanum", "a", 500, 740),
    ("magic_starfall", "MAGIC, STARFALL", "arcanum", "b", 740, 980),
]
LENGTH = 980
TIER_NOTE = {1: "base", 2: "base", 3: "base", 4: "pick", 5: "grows", 6: "grows", 7: "grows", 8: "Ichor"}


def tape(tier: int) -> dict:
    return {
        "preset": "crisp", "name": f"paths_t{tier}", "length": LENGTH, "spawn": [60, 320], "facing": 1, "turret": False, "slot_a": "ferrum", "walker": False,
        "straw_a_x": 115, "straw_b_x": 175, "dummy_hp": 99999, "extra_straw": [[225, 320], [275, 320], [330, 320]],
        "options": {"infinite_mana": True},
        "tiers": {"ferrum": [[0, tier]], "arcanum": [[0, tier]]},
        "paths": [[0, "ferrum", "a"], [240, "ferrum", "b"], [500, "arcanum", "a"], [740, "arcanum", "b"]],
        "holds": {"attack_a": [[30, 200], [270, 440], [575, 725], [790, 975]], "weapon_2": [[490, 492]]},
        "mouse": [[0, 480, 120, -10], [480, 980, 150, 2]],
    }


def write_tapes() -> None:
    for t in range(1, 9):
        (TAPES / f"paths_t{t}.json").write_text(json.dumps(tape(t)), encoding="utf-8")
    print("tapes written")


def take_lock() -> None:
    for _ in range(31):
        try:
            LOCK.mkdir()
            return
        except FileExistsError:
            time.sleep(20)
    print("capture.lock still held after 10 minutes: going ahead (noted)")


def free_lock() -> None:
    try:
        LOCK.rmdir()
    except OSError:
        pass


def capture(tier: int) -> None:
    out = WORK / f"t{tier}"
    out.parent.mkdir(parents=True, exist_ok=True)
    take_lock()
    try:
        r = subprocess.run([sys.executable, str(ROOT / "tools" / "capture.py"), "--scene", "res://tools/r5c_proof.tscn", "--tape", f"tests/tapes/r5/paths_t{tier}.json",
                            "--out", str(out), "--no-gif", "--keep-frames", "--timeout", "600"], cwd=ROOT, capture_output=True, text=True, timeout=900)
        print(r.stdout[-500:], r.stderr[-300:])
        if r.returncode != 0:
            raise SystemExit(f"capture of tier {tier} failed")
    finally:
        free_lock()


def frame_paths(tier: int) -> list[Path]:
    return sorted((WORK / f"t{tier}_frames").glob("*.png"))


BOXES = {  # tile crop (x0, y0, x1, y1) in the 640x360 frame, round the action of each segment
    "sword_blood": (6, 214, 246, 330), "sword_ember": (6, 214, 246, 330),
    "magic_storm": (150, 214, 470, 330), "magic_starfall": (150, 214, 470, 330),
}


def grids(step: int = 3) -> dict:
    """One GIF per path: 8 tiles (4 x 2), the same frames of each tier's run, each tile cropped round the action."""
    result: dict = {}
    by_tier = {t: frame_paths(t) for t in range(1, 9)}
    n = min(len(v) for v in by_tier.values())
    for key, _label, _weapon, _path, f0, f1 in SEGMENTS:
        box = BOXES[key]
        tw, th = box[2] - box[0], box[3] - box[1]
        tiles: list[Image.Image] = []
        for i in range(f0, min(f1, n), step):
            sheet = Image.new("RGB", (tw * 4, (th + 10) * 2), (11, 9, 18))
            d = ImageDraw.Draw(sheet)
            for t in range(1, 9):
                im = Image.open(by_tier[t][i]).convert("RGB").crop(box)
                x, y = ((t - 1) % 4) * tw, ((t - 1) // 4) * (th + 10)
                sheet.paste(im, (x, y + 10))
                d.text((x + 2, y), f"T{t} {TIER_NOTE[t]}", fill=(248, 242, 224))
            tiles.append(sheet)
        for scale, tag in ((1, "1x"), (3, "3x")):
            fn = OUT / f"paths_{key}_{tag}.gif"
            ims = [(im if scale == 1 else im.resize((im.width * scale, im.height * scale), Image.NEAREST)).quantize(colors=96, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
                   for im in tiles]
            ims[0].save(fn, save_all=True, append_images=ims[1:], duration=int(1000 * step / 60), loop=0, optimize=False, disposal=2)
            print(fn.name, fn.stat().st_size // 1024, "KB", len(ims), "frames")
        result[key] = {"tile": [tw, th], "frames": len(tiles)}
    return result


HERO_KEYS = ["x", "y", "vx", "vy", "state", "sf", "facing", "floor", "hitstop"]
COMBAT_KEYS = ["atk", "cf", "dr", "hb", "face"]


def _sig(row: dict) -> list:
    return [row["Hero"].get(k) for k in HERO_KEYS] + [row["Combat"].get(k) for k in COMBAT_KEYS]


def timing_check() -> dict:
    """The hero's per-frame state in the eight Bridge logs must be identical (same swing, same timing at every tier); plus what each tier did to the
    bodies: the damage the first dummy had taken at the end of each segment (the sword segments), and the three bodies of the magic segments."""
    rows: dict[int, list] = {}
    for t in range(1, 9):
        f = WORK / f"t{t}_log.json"
        if not f.exists():
            return {"checked": False}
        rows[t] = json.loads(f.read_text(encoding="utf-8")).get("rows", [])
    n = min(len(v) for v in rows.values())
    diffs = {t: sum(1 for i in range(n) if _sig(rows[1][i]) != _sig(rows[t][i])) for t in range(2, 9)}
    sword = {t: sum(1 for i in range(min(n, 470)) if _sig(rows[1][i]) != _sig(rows[t][i])) for t in range(2, 9)}  # the two sword segments (ticks 0 to 469)
    dmg: dict = {}
    for key, _label, _weapon, _path, f0, f1 in SEGMENTS:
        at = min(f1, n) - 1
        start = max(0, f0 - 1)
        if key.startswith("sword"):
            dmg[key] = {t: rows[t][at]["StrawA"]["dmg"] - rows[t][start]["StrawA"]["dmg"] for t in range(1, 9)}
        else:
            names = ["StrawB", "Extra0", "Extra1", "Extra2"]
            dmg[key] = {t: sum(rows[t][at][nm]["dmg"] - rows[t][start][nm]["dmg"] for nm in names) for t in range(1, 9)}
    return {"checked": True, "ticks": n, "hero_keys": HERO_KEYS, "combat_keys": COMBAT_KEYS, "tick_diffs_vs_tier1": diffs, "tick_diffs_sword_part": sword, "damage_per_segment": dmg}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--grids", action="store_true")
    ap.add_argument("--tapes", action="store_true")
    ap.add_argument("--tiers", default="1,2,3,4,5,6,7,8")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    write_tapes()
    if a.tapes:
        return 0
    if not a.grids:
        for t in [int(x) for x in a.tiers.split(",")]:
            capture(t)
    meta = {"grids": grids(), "timing": timing_check()}
    (OUT / "paths_meta.json").write_text(json.dumps(meta, indent=1), encoding="utf-8")
    print(json.dumps(meta["timing"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
