#!/usr/bin/env python3
"""Run 22 lane A (item 2): which pixelfx shapes can be a SPECIAL's hit look? Renders each candidate at angle 0 in a weapon's ramp (1 px ink outline), prints its cell size
(the game's budget is a 128 px side), and writes proofs/r22/a/fx_pick/shapes_<weapon>.png: each candidate's frames 0, 2, 4, 6, 9 next to the hero at his hit-3 contact (3x never: 1x truth at 2x here).

  python tools/r22/a_shapes.py [--weapon ferrum|arcanum|sagitta]
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r22"))
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import a_fx_cands as C  # noqa: E402

TIER_CANDS = {
    "rage": ("status/rage", {}),
    "haste": ("status/haste", {}),
    "blessing": ("holy/blessing", {}),
    "halo": ("holy/halo", {}),
    "rune-circle": ("arcane/rune-circle", {}),
    "spell-charge": ("arcane/spell-charge", {}),
    "power-star": ("pickups/power-star", {}),
    "collect-burst": ("pickups/collect-burst", {}),
    "summon-rise": ("spawn/summon-rise", {}),
    "holy-pillar": ("holy/holy-pillar", {}),
    "xp-orb": ("pickups/xp-orb", {}),
    "magic-circle": ("arcane/magic-circle-cast", {}),
    "soul-rise": ("spawn/soul-rise", {}),
    "blizzard": ("ice/snowflake-burst", {}),
    "sunburst": ("holy/sunburst", {}),
    "mana-burst": ("arcane/mana-burst", {}),
}
CANDS = {
    "umbra-cut": ("calamity/umbra-cut", {"radius": 14}),
    "hit-spark-up": ("impacts/hit-spark", {"height": 0}),
    "claw-swipe": ("melee/claw-swipe", {}),
    "uppercut": ("melee/uppercut", {}),
    "dagger-flurry": ("melee/dagger-flurry", {}),
    "double-slash": ("melee/double-slash", {}),
    "sigil-burst": ("calamity/sigil-burst", {"reach": 22, "seed": 9}),
    "hit-flash": ("impacts/hit-flash", {}),
    "mana-burst": ("arcane/mana-burst", {}),
    "ice-shatter": ("ice/ice-shatter", {}),
    "feather-burst": ("holy/feather-burst", {}),
    "sunburst": ("holy/sunburst", {}),
    "plasma-explosion": ("explosions/plasma-explosion", {}),
    "implosion": ("explosions/implosion", {}),
    "big-star": ("calamity/big-hit", {"shape": "star", "height": 12, "spark": 0.3}),
    "big-fan": ("calamity/big-hit", {"shape": "fan", "height": 12, "spark": 0.3}),
}


def main() -> int:
    weapon = sys.argv[sys.argv.index("--weapon") + 1] if "--weapon" in sys.argv else "ferrum"
    pal = C.RAMPS[weapon]
    tier = "--tier" in sys.argv
    cands = TIER_CANDS if tier else CANDS
    rows = []
    for name, (eff, extra) in cands.items():
        out = C.WIP / f"r22a_shape_{name}_{weapon}"
        out.mkdir(parents=True, exist_ok=True)
        cmd = ["node", "tools/game-export.mjs", eff, "--name", f"r22a_shape_{name}_{weapon}", "--out", str(out), "--opts", json.dumps({"palette": pal, **extra}), "--angles", "0",
               "--angle-opt", "aim", "--snap", f"{weapon},white", "--max", "400", "--pad", "1", "--fps", "30", "--tail-min", "12"]
        r = subprocess.run(cmd, cwd=C.PIXELFX, capture_output=True, text=True)
        png = out / f"r22a_shape_{name}_{weapon}.png"
        js = out / f"r22a_shape_{name}_{weapon}.json"
        if r.returncode != 0 or not png.exists():
            print("%-18s FAIL %s" % (name, (r.stderr or r.stdout).strip()[-120:]))
            continue
        meta = json.loads(js.read_text(encoding="utf-8"))
        C.outline(png, meta)
        fr, pv = C.frames_of(png, js, "a000")
        print("%-18s %-26s cell %3dx%3d  %2d frames" % (name, eff, fr[0].width, fr[0].height, len(fr)))
        rows.append((name, fr, pv))
    if tier:
        rws = json.load(open(ROOT / "proofs" / "r22" / "a" / "audit_v3.json", encoding="utf-8"))["rows"]
        from e_strip import tile as _tile  # noqa: E402
        t0 = Image.fromarray(_tile(rws[30])).convert("RGBA")
    else:
        t0 = C.hero_tile().convert("RGBA")
    base = Image.new("RGBA", (t0.width + 80, t0.height), (27, 31, 51, 255))
    base.paste(t0, (0, 0))
    ImageDraw.Draw(base).line((0, -C.Y0, base.width, -C.Y0), fill=(58, 63, 92, 255))
    picks = [0, 2, 4, 6, 9]
    S = 2
    cw, ch = base.size
    cols = 3
    per_row = len(picks)
    img = Image.new("RGB", (cols * (per_row * (cw * S // 2) + 8) + 4, ((len(rows) + cols - 1) // cols) * (ch * S // 2 + 14) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for i, (name, fr, pv) in enumerate(rows):
        gx, gy = i % cols, i // cols
        for k, fi in enumerate(picks):
            fi = min(fi, len(fr) - 1)
            cell = base.copy()
            at = (-C.X0 + 8 - 8, -C.Y0 - 0) if tier else (-C.X0 + 36, -C.Y0 - 28)  # a tier-up is on him: the effect's pivot on his feet
            cell.alpha_composite(fr[fi], (at[0] - pv[0], at[1] - pv[1]))
            big = cell.convert("RGB").resize((cw * S // 2 * 1, ch * S // 2 * 1), Image.NEAREST)
            x = 4 + gx * (per_row * (cw * S // 2) + 8) + k * (cw * S // 2)
            y = 4 + gy * (ch * S // 2 + 14)
            img.paste(big, (x, y + 12))
        dr.text((4 + gx * (per_row * (cw * S // 2) + 8) + 2, 4 + gy * (ch * S // 2 + 14)), f"{name}", fill=(230, 230, 230))
    p = C.OUT / f"{'tier' if tier else 'shapes'}_{weapon}.png"
    img.save(p)
    print("sheet", p.relative_to(ROOT), img.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
