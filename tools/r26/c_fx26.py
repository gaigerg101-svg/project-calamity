#!/usr/bin/env python3
"""Run 26 lane C (item 1): the three effects the Run 25 critic named, redrawn, three takes each.
  the Acolyte: its ward ring circled the whole body (the bubble rule)  -> a ward that shuts ON ITS HAND (shards, lashes, a diamond seal)
  the Moth:    its wings were a few white flecks at 1x                  -> solid 9-13 px flapping wing drawings
  the Ox:      its +4 frame kept a cream-gold arc and a floor flash     -> a dark split in the floor, stone chunks, no bright bar, no white
Sources: tools/pixelfx/src/fx/calamity/en26-<enemy>.js (v 0..2). Exported with the game's exporter (palette snap, alpha 0/255) straight into
assets/enemies/fx/en26_<enemy>_<v>/ so the judge sees every take IN GAME (tools/r26/c_fx_still26.gd --take=v); the game plays them only with
F2 WORLD > R26 ENEMY FX on (data/enemies/<id>.json "attack_fx_r26" names the take; docs/goal26/picks_c.json lists them for the lead).

    python tools/r26/c_fx26.py render [enemy ...]     export the takes, print alpha / gold-band / white counts
    python tools/r26/c_fx26.py sheet [enemy ...]      proofs/r26/c/fx_pick_<enemy>.png: the enemy's attack drawing with each take behind it (2x),
                                                      the Run 25 effect on top
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r25"))
sys.path.insert(0, str(ROOT / "tools" / "arcs"))
import build_arcs  # noqa: E402
import c_fx  # noqa: E402  (Run 25's chain: gold_band, frames, enemy_frame)

OUT = ROOT / "assets" / "enemies" / "fx"
PROOF = ROOT / "proofs" / "r26" / "c"
PALETTE = ROOT / "tools" / "r22" / "c_fx_palette.json"
# enemy -> snap set (no "white" added: the Ox's white chips read as a flash), ramp
SNAP = {
    "acolyte": ("soul_ink", "soul_ink"),
    "moth": ("steel", "steel"),
    "ox": ("stone26,ember_wine26", "stone26"),
}
WHITE = (0xF8, 0xF2, 0xE0)
TAKES = {"ox": 4}  # the Ox's retake 2 (take D, v 3: the rubble wave; the judge on take A: "barely reads ... almost gone by +14")


def gid(e: str, v: int) -> str:
    return f"en26_{e}_{v}"


def render(enemies: list[str]) -> list[str]:
    bad: list[str] = []
    for e in enemies:
        snap, ramp = SNAP[e]
        for v in range(TAKES.get(e, 3)):
            out = OUT / gid(e, v)
            out.mkdir(parents=True, exist_ok=True)
            cmd = [shutil.which("node"), str(build_arcs.EXPORTER), f"calamity/en26-{e}", "--name", gid(e, v), "--out", str(out), "--opts",
                   json.dumps({"v": v}), "--angles", "0", "--pad", "1", "--fps", "30", "--palette", str(PALETTE), "--snap", snap,
                   "--ramp", ramp, "--max", "200", "--tail-min", "3"]
            res = subprocess.run(cmd, cwd=ROOT / "tools" / "pixelfx", capture_output=True, text=True)
            if res.returncode != 0:
                print("FAILED", gid(e, v), (res.stdout + res.stderr)[:400])
                bad.append(gid(e, v))
                continue
            js = json.loads((out / f"{gid(e, v)}.json").read_text(encoding="utf-8"))
            js.setdefault("meta", {}).setdefault("pixelfx", {})["source"] = f"calamity/en26-{e} v{v} (Run 26 C, tools/r26/c_fx26.py)"
            (out / f"{gid(e, v)}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
            im = Image.open(out / f"{gid(e, v)}.png").convert("RGBA")
            data = list(im.get_flattened_data())
            px = [p for p in data if p[3] > 0]
            alphas = sorted({p[3] for p in data})
            band = sum(1 for p in px if c_fx.gold_band(p))
            white = sum(1 for p in px if p[:3] == WHITE)
            print(gid(e, v), im.size, "frames", len(js["frames"]), "alpha", alphas, "gold-band px", band, "white px", white)
            if band > 0 or alphas not in ([0, 255], [255]) or (e == "ox" and white > 0):
                bad.append(gid(e, v))
    print("BAD:", bad if bad else "none")
    return bad


def sheet(enemies: list[str]) -> None:
    sc, W, H = 2, 150, 104
    PROOF.mkdir(parents=True, exist_ok=True)
    for e in enemies:
        body, anc = c_fx.enemy_frame(e)
        at = c_fx.ENEMIES[e][5]
        rows: list[tuple[str, list[Image.Image], list[int]]] = []
        old = OUT / f"en25_{e}"
        if old.exists():
            fr, pv = c_fx.frames(old, f"en25_{e}")
            rows.append((f"Run 25: en25_{e} (what the game plays now)", fr, pv))
        for v in range(3):
            d = OUT / gid(e, v)
            if (d / f"{gid(e, v)}.png").exists():
                fr, pv = c_fx.frames(d, gid(e, v))
                rows.append((f"take {'ABC'[v]} ({gid(e, v)})", fr, pv))
        n = 8
        S = Image.new("RGB", ((W * n + 8 * n) * sc, (H + 14) * len(rows) * sc + 20), (16, 14, 24))
        dr = ImageDraw.Draw(S)
        dr.text((4, 4), f"{e}: the enemy's attack drawing with each effect BEHIND it, frames 0-7 of the effect (30 fps), 2x", fill=(255, 255, 255))
        for r, (label, fr, pv) in enumerate(rows):
            y0 = 20 + r * (H + 14) * sc
            dr.text((4, y0), f"{label}  ({len(fr)} frames)", fill=(255, 230, 120) if r == 0 else (180, 255, 160))
            for j in range(n):
                f = fr[min(len(fr) - 1, j * 2)]
                cell = Image.new("RGBA", (W, H), (26, 22, 38, 255))
                cd = ImageDraw.Draw(cell)
                cd.rectangle((0, 92, W, H), fill=(41, 38, 54, 255))
                fx_x, fx_y = 46 + at[0], 92 + at[1]
                cell.alpha_composite(f, (fx_x - pv[0], fx_y - pv[1]))
                cell.alpha_composite(body, (46 - anc[0], 92 - anc[1]))
                S.paste(cell.resize((W * sc, H * sc), Image.NEAREST), (j * (W + 8) * sc, y0 + 12))
        p = PROOF / f"fx_pick_{e}.png"
        S.save(p)
        print("wrote", p, S.size)


def ingame(enemies: list[str]) -> None:
    """proofs/r26/c/fx_ingame_<enemy>.png: the in-game crops (tools/r26/c_fx_still26.gd, proofs/r26/c/fx_ingame/take_<k>/) at 2x, one row per take
    (Run 25 first), one column per tick after the strike (+2, +4, +8, +14)."""
    names = {"acolyte": "hollow_acolyte", "moth": "mote_moth", "ox": "ox_carrier"}
    ticks = [2, 4, 8, 14]
    for e in enemies:
        rows = [("Run 25 (now)", "r25")] + [(f"take {'ABC'[v]} (en26_{e}_{v})", str(v)) for v in range(3)]
        S = Image.new("RGB", (len(ticks) * 328, len(rows) * 214 + 4), (12, 10, 18))
        dr = ImageDraw.Draw(S)
        for r, (label, k) in enumerate(rows):
            for j, t in enumerate(ticks):
                p = PROOF / "fx_ingame" / f"take_{k}" / f"{names[e]}_{t}.png"
                if not p.exists():
                    continue
                im = Image.open(p).convert("RGB")
                S.paste(im.resize((im.width * 2, im.height * 2), Image.NEAREST), (j * 328, r * 214 + 14))
                dr.text((j * 328 + 2, r * 214 + 2), f"{label} +{t}", fill=(255, 255, 160))
        out = PROOF / f"fx_ingame_{e}.png"
        S.save(out)
        print("wrote", out)


def judge(enemies: list[str]) -> None:
    """Two sheets per enemy for the blind judge, the same crops and layout: proofs/r26/c/judge_fx/<enemy>_r25.png (Run 25's effect) and
    <enemy>_pick.png (the default take in docs/goal26/picks_c.json): the in-game crops +2/+4/+8/+14 ticks after the strike, 2x, in a 2x2 grid,
    no labels (the judge sees only A and B)."""
    names = {"acolyte": "hollow_acolyte", "moth": "mote_moth", "ox": "ox_carrier"}
    picks = json.loads((ROOT / "docs" / "goal26" / "picks_c.json").read_text(encoding="utf-8"))
    default = {p_["enemy"]: p_["candidates"][p_["default"]]["fx"] for p_ in picks["picks"]}
    out_dir = PROOF / "judge_fx"
    out_dir.mkdir(parents=True, exist_ok=True)
    for e in enemies:
        take = default[names[e]].rsplit("_", 1)[1]
        for tag, k in (("r25", "r25"), ("pick", take)):
            S = Image.new("RGB", (2 * 320 + 4, 2 * 200 + 4), (0, 0, 0))
            for j, t in enumerate([2, 4, 8, 14]):
                im = Image.open(PROOF / "fx_ingame" / f"take_{k}" / f"{names[e]}_{t}.png").convert("RGB")
                S.paste(im.resize((im.width * 2, im.height * 2), Image.NEAREST), ((j % 2) * 324, (j // 2) * 204))
            S.save(out_dir / f"{e}_{tag}.png")
        print("wrote", out_dir / f"{e}_r25.png", "and", f"{e}_pick.png (take {take})")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "render"
    args = sys.argv[2:] or list(SNAP)
    if cmd == "render":
        sys.exit(1 if render(args) else 0)
    elif cmd == "sheet":
        sheet(args)
    elif cmd == "ingame":
        ingame(args)
    elif cmd == "judge":
        judge(args)
