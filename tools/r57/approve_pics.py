#!/usr/bin/env python3
"""Run 57 lead: the APPROVE page's pictures (docs/goal57/APPROVE_SPEC.md, "Pictures"), built from films and stills the lead has looked at.
  python tools/r57/approve_pics.py [--begin=<a BEGIN walk's folder with stills/>] [--boss=<a boss walk's folder>]
Every picture is an integer scale or a plain crop (no smoothing), at most 1920 px wide. A missing source is reported and skipped, never faked."""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "proofs" / "r57" / "baseline"
OUT = ROOT / "docs" / "goal57" / "approve_pics"
CI2 = Path("C:/Users/gaige/calamity-demo-3-ci2/proofs/r57")
CI3 = Path("C:/Users/gaige/calamity-demo-3-ci3/proofs/r57")
BG = (18, 18, 26)
INK = (230, 230, 160)


def up(im: Image.Image, k: int) -> Image.Image:
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def row(tiles: list[Image.Image], labels: list[str], gap: int = 4) -> Image.Image:
    """Tiles side by side with a 14 px label strip above each."""
    h = max(t.height for t in tiles) + 14
    w = sum(t.width for t in tiles) + gap * (len(tiles) - 1)
    sheet = Image.new("RGB", (w, h), BG)
    dr = ImageDraw.Draw(sheet)
    x = 0
    for t, lab in zip(tiles, labels):
        sheet.paste(t, (x, 14))
        dr.text((x + 3, 1), lab, fill=INK)
        x += t.width + gap
    return sheet


def stack(rows: list[Image.Image], gap: int = 6) -> Image.Image:
    w = max(r.width for r in rows)
    sheet = Image.new("RGB", (w, sum(r.height for r in rows) + gap * (len(rows) - 1)), BG)
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height + gap
    return sheet


def save(im: Image.Image, name: str) -> None:
    assert im.width <= 1920, (name, im.size)
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / name)
    print(f"  {name}: {im.size[0]}x{im.size[1]}")


def latest(root: Path, pattern: str) -> Path | None:
    hits = sorted(root.glob(pattern), key=lambda p: p.stat().st_mtime)
    return hits[-1] if hits else None


def still(folder: Path | None, second: int) -> Image.Image | None:
    if folder is None:
        return None
    hits = sorted((folder / "stills").glob("%04d_*.jpg" % second))
    return Image.open(hits[0]).convert("RGB") if hits else None


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    begin = Path(args["begin"]) if "begin" in args else latest(CI2, "walk_b1on_*")
    boss = Path(args["boss"]) if "boss" in args else latest(CI3, "walk_d5boss_*")
    missing: list[str] = []

    # 1. the fight in game (lossless: W's own frame on main's code), 2x
    p = BASE / "moon" / "moon_turret_wreck_1x.png"
    if p.exists():
        save(up(Image.open(p).convert("RGB"), 2), "boss_arena_2x.png")
    else:
        missing.append(str(p))

    # 2. the Eye in its own arena beside the new fight (both in game, 1x each, stacked at 2x)
    eye = CI3 / "walk_r57eyex1_0502154e" / "stills" / "000700_wasteland_eye42_eye.jpg"
    new = still(boss, 32)
    if eye.exists() and new is not None:
        save(stack([row([up(Image.open(eye).convert("RGB"), 2)], ["BEFORE: the Warden's Eye (a lamp on a mast; it never moves)"]),
                    row([up(new, 2)], ["NOW: the new boss in its own arena (phase 2: the armour worn, the ram's blade down)"])]), "boss_vs_eye.png")
    else:
        missing.append("the Eye still or the boss walk's still at 32 s")

    # 3. the gold beat: four tiles of D's ram sheet (460 x 256 tiles at pitch 462 / 312, first tile at 2, 14)
    p = BASE / "vs_eye" / "c_ram.png"
    if p.exists():
        ram = Image.open(p).convert("RGB")

        def rt(r: int, c: int) -> Image.Image:
            return ram.crop((2 + 462 * c, 14 + 312 * r, 2 + 462 * c + 460, 14 + 312 * r + 256))
        save(row([rt(0, 2), rt(1, 0), rt(2, 0), rt(2, 2)], ["1 the blade comes down, crimson", "2 a line on the floor shows where it stops", "3 it charges", "4 the last moment turns GOLD: parry (F)"]), "boss_ram_gold.png")
    else:
        missing.append(str(p))

    # 4. the death: three tiles of D's death sheet (480 x 256 tiles at pitch 482 / 312, first tile at 2, 14)
    p = BASE / "vs_eye" / "c_death_a.png"
    if p.exists():
        dth = Image.open(p).convert("RGB")

        def dt(r: int, c: int) -> Image.Image:
            return dth.crop((2 + 482 * c, 14 + 312 * r, 2 + 482 * c + 480, 14 + 312 * r + 256))
        save(row([dt(0, 1), dt(1, 0), dt(3, 0)], ["1 at one blow left it kneels: ATTACK kills, HOLD INTERACT spares", "2 the kill: it comes down", "3 the burnt wreck stays"]), "boss_death.png")
    else:
        missing.append(str(p))

    # 5. the bar: the new one full and with the turret broken, the Eye's below (the plea's row is re-shot: D changed it)
    p = BASE / "vs_eye" / "10_bar_2x.png"
    if p.exists():
        bar = Image.open(p).convert("RGB")
        rows = [bar.crop((0, 5, 1400, 139)), bar.crop((0, 161, 1400, 294))]
        plea = BASE / "d5" / "10b_bar_plea.png"  # D's film of the plea's bar on head 5's code (rows of 44 px: t0 the plea, t40 after the kill)
        if plea.exists():
            pl = Image.open(plea).convert("RGB")
            for y, cap in ((0, "NEW: one blow left (the plea): the bar empty, one sliver blinks at its left end, the name dims"), (352, "NEW: after the kill: empty")):
                strip = Image.new("RGB", (1400, 92), (28, 28, 38))
                strip.paste(up(pl.crop((0, y, 360, y + 44)), 2), (8, 2))
                ImageDraw.Draw(strip).text((744, 38), cap, fill=INK)
                rows.append(strip)
        else:
            missing.append(str(plea))
        save(stack(rows + [bar.crop((0, 630, 1400, 763))], gap=2), "boss_bar_2x.png")
    else:
        missing.append(str(p))

    # 6. the no-fall chain from the BEGIN walk with the row ON
    a, b, c, d = still(begin, 212), still(begin, 264), still(begin, 268), still(begin, 272)
    if a is not None:
        save(up(a, 2), "nofall_spar_waking.png")
    else:
        missing.append("the BEGIN walk's still at 212 s (the waking)")
    if b is not None and c is not None:
        save(row([b, c], ["the bridge holds", "plank steps lead down the gorge"]), "nofall_road_bridge.png")
    else:
        missing.append("the BEGIN walk's stills at 264 / 268 s (the bridge)")
    if d is not None:
        save(up(d, 2), "nofall_forest_arrival.png")
    else:
        missing.append("the BEGIN walk's still at 272 s (the Forest)")

    # 7. the moonshot: W's per-tick film (rows of 4 tiles at pitch 401 / 244) and the lead's own walk
    p = BASE / "moon" / "c_moon_left.png"
    if p.exists():
        moon = Image.open(p).convert("RGB")

        def mr(r: int) -> Image.Image:
            return moon.crop((0, 244 * r + (0 if r == 0 else -10), 1604, 244 * r + 204))
        save(stack([mr(1), mr(4), mr(5)], gap=4), "moon_off_on.png")
    else:
        missing.append(str(p))
    p = BASE / "moon" / "walk_moon_shed_kill_3x.png"
    if p.exists():
        save(Image.open(p).convert("RGB").crop((0, 0, 1920, 540)), "moon_in_game.png")
    else:
        missing.append(str(p))

    # 8. the Mawroot's drawn death (a pick, not shipped)
    p = ROOT / "proofs" / "r57" / "pick" / "d_mawroot_death_3x.png"
    if p.exists():
        save(Image.open(p).convert("RGB"), "mawroot_death_pick.png")
    else:
        missing.append(str(p))

    print("MISSING: " + ("; ".join(missing) if missing else "none"))
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
