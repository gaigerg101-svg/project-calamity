#!/usr/bin/env python3
"""Run 25 lane C (C2): a distinct attack effect for every enemy type. Each is a NEW pixelfx effect drawn for its attack's shape
(tools/pixelfx/src/fx/calamity/en25-<enemy>.js, three takes v 0..2 per file: drafted, rendered, looked at and refined with the pixelfx loop),
exported with the game's exporter (tools/arcs/build_arcs: palette snap to the enemy's family ramp, alpha 0/255) into assets/wip/fx/en25_<e>_<v>/
(the game never reads wip), laid out on one pick page beside the enemy's own attack drawing next to the Run 24 effect, picked by eye, and
approved into assets/enemies/fx/en25_<e>/ (EnemyFx reads it; data/enemies/<id>.json "attack_fx_r25"; F2 WORLD > R25 ENEMY FX).

    python tools/r25/c_fx.py render [enemy ...]          export the three takes of each enemy (all by default)
    python tools/r25/c_fx.py sheet [enemy ...]           the pick page(s): proofs/r25/c/fx_pick_<enemy>.png (2x, the Run 24 row on top)
    python tools/r25/c_fx.py approve enemy=v [...]       copy the picked take to assets/enemies/fx/en25_<enemy>/
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402

WIP = ROOT / "assets" / "wip" / "fx"
PROOF = ROOT / "proofs" / "r25" / "c"
PALETTE = ROOT / "tools" / "r22" / "c_fx_palette.json"  # art/palette.json + the amalgam ramp (the game's palette file untouched)

# enemy -> (game id, its attack clip and the frame of the blow, the snap set (family ramp first), Run 24's effect, where it plays from its feet)
ENEMIES = {
    "thrall": ("ichor_thrall", "swing", 6, "ember,desire_wine", "en22_thrall", [0, 0]),
    "hound": ("bloat_hound", "run", 2, "steel", "en22_hound", [0, 0]),
    "moth": ("mote_moth", "idle", 1, "steel", "en22_moth", [0, -8]),
    "acolyte": ("hollow_acolyte", "swing", 6, "soul_ink,steel", "en22_acolyte", [0, 0]),
    "pilgrim": ("warded_pilgrim", "shove", 5, "enemy,steel", "en22_pilgrim", [0, 0]),
    "duelist": ("gilt_duelist", "thrust", 5, "steel", "en22_duelist", [0, 0]),
    "miner": ("gullet_miner", "spit", 5, "amalgam", "en22_miner", [0, 0]),
    "warden": ("lens_warden", "aim", 6, "enemy,steel", "en22_warden", [0, 0]),
    "ox": ("ox_carrier", "rear", 9, "steel,ember", "en22_ox", [28, 0]),
}
GOLD = [(0xff, 0xc9, 0x34), (0xe0, 0x8a, 0x14), (0xff, 0xf0, 0x8a), (0x8a, 0x44, 0x10), (0xb0, 0x8d, 0x57)]


def gold_band(p: tuple) -> bool:
    """Run 25 (the critic: the Ox's crack read pale gold at 3x): a pixel that reads gold by eye, not only palette gold: hue 30-60 deg, saturation
    >= 0.15, value >= 0.6 (pale cream-gold and tan included; bone white, s < 0.15, and the ember peach, hue < 30, excluded)."""
    import colorsys
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255.0, p[1] / 255.0, p[2] / 255.0)
    return 30.0 / 360.0 <= h <= 60.0 / 360.0 and s >= 0.15 and v >= 0.6


def gid(e: str, v: int) -> str:
    return f"en25_{e}_{v}"


def render(enemies: list[str]) -> None:
    for e in enemies:
        snap = ENEMIES[e][3]
        for v in range(3):
            out = WIP / gid(e, v)
            out.mkdir(parents=True, exist_ok=True)
            cmd = [shutil.which("node"), str(build_arcs.EXPORTER), f"calamity/en25-{e}", "--name", gid(e, v), "--out", str(out), "--opts",
                   json.dumps({"v": v}), "--angles", "0", "--pad", "1", "--fps", "30", "--palette", str(PALETTE), "--snap", snap + ",white",
                   "--ramp", snap.split(",")[0], "--max", "200", "--tail-min", "3"]
            res = subprocess.run(cmd, cwd=ROOT / "tools" / "pixelfx", capture_output=True, text=True)
            if res.returncode != 0:
                print("FAILED", gid(e, v), (res.stdout + res.stderr)[:400])
                continue
            im = Image.open(out / f"{gid(e, v)}.png").convert("RGBA")
            px = [p for p in im.get_flattened_data() if p[3] > 0]
            alphas = sorted({p[3] for p in im.get_flattened_data()})
            gold = sum(1 for p in px if any(abs(p[0] - g[0]) + abs(p[1] - g[1]) + abs(p[2] - g[2]) < 40 for g in GOLD))
            band = sum(1 for p in px if gold_band(p))
            print(gid(e, v), im.size, "alpha", alphas, "gold px", gold, "gold-band px", band)


def frames(d: Path, name: str) -> tuple[list[Image.Image], list[int]]:
    js = json.loads((d / f"{name}.json").read_text(encoding="utf-8"))
    im = Image.open(d / f"{name}.png").convert("RGBA")
    out = [im.crop((f["frame"]["x"], f["frame"]["y"], f["frame"]["x"] + f["frame"]["w"], f["frame"]["y"] + f["frame"]["h"])) for f in js["frames"]]
    pv = js["meta"].get("pixelfx", {}).get("pivot", [0, 0])
    return out, [int(pv[0]), int(pv[1])]


def enemy_frame(e: str) -> tuple[Image.Image, list[int]]:
    name, clip, fi = ENEMIES[e][0], ENEMIES[e][1], ENEMIES[e][2]
    m = json.loads((ROOT / "assets" / "enemies" / name / f"{name}.json").read_text(encoding="utf-8"))
    cw, ch = m["cell"]
    c = m["clips"][clip]
    im = Image.open(ROOT / "assets" / "enemies" / name / f"{name}.png").convert("RGBA")
    f = min(fi, c["frames"] - 1)
    return im.crop((f * cw, c["row"] * ch, f * cw + cw, c["row"] * ch + ch)), list(m["anchor"])


def sheet(enemies: list[str]) -> None:
    sc, W, H = 2, 150, 104  # one cell: 150 x 104 game px around the enemy's feet (the floor at y 92)
    PROOF.mkdir(parents=True, exist_ok=True)
    for e in enemies:
        body, anc = enemy_frame(e)
        at = ENEMIES[e][5]
        rows: list[tuple[str, list[Image.Image], list[int]]] = []
        old = ROOT / "assets" / "enemies" / "fx" / ENEMIES[e][4]
        if old.exists():
            fr, pv = frames(old, ENEMIES[e][4])
            rows.append(("Run 24: " + ENEMIES[e][4] + " (shared look)", fr, pv))
        for v in range(3):
            d = WIP / gid(e, v)
            if (d / f"{gid(e, v)}.png").exists():
                fr, pv = frames(d, gid(e, v))
                rows.append((f"take {'ABC'[v]} (v{v})", fr, pv))
        n = 7
        S = Image.new("RGB", ((W * n + 8 * n) * sc, (H + 14) * len(rows) * sc + 20), (16, 14, 24))
        d = ImageDraw.Draw(S)
        d.text((4, 4), f"{e}: the enemy's attack drawing ({ENEMIES[e][1]} frame {ENEMIES[e][2]}) with each effect BEHIND it, as the game draws it", fill=(255, 255, 255))
        for r, (label, fr, pv) in enumerate(rows):
            y0 = 20 + r * (H + 14) * sc
            d.text((4, y0), f"{label}  ({len(fr)} frames at 30 fps)", fill=(255, 230, 120) if r == 0 else (180, 255, 160))
            picks = [fr[min(len(fr) - 1, int(j * (len(fr) - 1) / (n - 1) * 0.8))] for j in range(n)]
            for j, f in enumerate(picks):
                cell = Image.new("RGBA", (W, H), (26, 22, 38, 255))
                cd = ImageDraw.Draw(cell)
                cd.rectangle((0, 92, W, H), fill=(41, 38, 54, 255))
                fx_x, fx_y = 46 + at[0], 92 + at[1]
                if e == "miner":
                    fx_x = 112  # the glob lands away from the Miner
                cell.alpha_composite(f, (fx_x - pv[0], fx_y - pv[1]))
                cell.alpha_composite(body, (46 - anc[0], 92 - anc[1]))
                S.paste(cell.resize((W * sc, H * sc), Image.NEAREST), (j * (W + 8) * sc, y0 + 12))
        p = PROOF / f"fx_pick_{e}.png"
        S.save(p)
        print("wrote", p, S.size)


def approve(pairs: list[str]) -> None:
    for pr in pairs:
        e, v = pr.split("=")
        src = WIP / gid(e, int(v))
        dst = ROOT / "assets" / "enemies" / "fx" / f"en25_{e}"
        dst.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src / f"{gid(e, int(v))}.png", dst / f"en25_{e}.png")
        js = json.loads((src / f"{gid(e, int(v))}.json").read_text(encoding="utf-8"))
        js.setdefault("meta", {})["image"] = f"en25_{e}.png"
        js["meta"].setdefault("pixelfx", {})["source"] = f"calamity/en25-{e} v{v} (Run 25 C2, picked by eye on proofs/r25/c/fx_pick_{e}.png)"
        (dst / f"en25_{e}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
        print("approved", src.name, "->", dst)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "render"
    args = sys.argv[2:]
    if cmd == "render":
        render(args or list(ENEMIES))
    elif cmd == "sheet":
        sheet(args or list(ENEMIES))
    elif cmd == "approve":
        approve(args)
