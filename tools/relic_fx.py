#!/usr/bin/env python3
"""Renders and imports the relic effects of night 01 block E1 (builder 2) into data/fx_catalog_relics.json.

  python tools/relic_fx.py            # render every effect below, crop, import (fx_import.py --catalog), build SpriteFrames
  python tools/relic_fx.py ram_flash  # one effect

Every effect except the ring is a pixelfx effect exported with tools/pixelfx/tools/game-export.mjs in the Ichor gold ramp
(or the steel ramp for stone debris), snapped to master-palette colours, then cropped to its first N frames (the library's
effects run 1 to 4 s; a relic flash must be short). The Bottled Sigh ring is a custom puff drawn here with the same
rules (native pixels, alpha 0/255, ordered dither fade, master colours only). Output sheets go to assets/wip/fx/relic_<id>/
and are imported to assets/approved/fx/relic_<id>/ by tools/fx_import.py (alpha, scale, palette, size and lint checks).
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
WIP = ROOT / "assets" / "wip" / "fx"
EXPORTER = ROOT / "tools" / "pixelfx" / "tools" / "game-export.mjs"
CATALOG = "data/fx_catalog_relics.json"
LF = chr(10)

GOLD_OPTS = {
    "palette": ["#3b1e0a", "#8a4410", "#b8650f", "#e08a14", "#f5ac1c", "#ffc934", "#fff08a", "#ffffff"],
    "sparks": ["#fff08a", "#ffc934", "#e08a14", "#8a4410"],
}

# id -> pixelfx effect, extra options, frames kept (None = all), size class, fps, snap, max cell side
SPECS: dict[str, dict] = {
    # scifi/force-field: the hex dome, but only its first 6 frames at a small radius: a flash at the dash start, not a bubble
    "ram_flash": {"effect": "scifi/force-field", "opts": {**GOLD_OPTS, "radius": 22}, "keep": 6, "kind": "charged", "snap": "ichor,white", "max": 128},
    # impacts/bullet-impact, first 4 frames, pivot on the impact point: a hot gold fan of rays and a dim arc, the spark of a shot
    # stopped on the shield (41 x 34 px). It is a spark burst, NOT a dome, so it cannot be mistaken for the ram flash above.
    # Authored with the wall on the right (sparks go left); the Rampart mirrors it so the sparks spray back at the shooter.
    "shield_block": {"effect": "impacts/bullet-impact", "opts": {**GOLD_OPTS, "height": 12}, "keep": 4, "pivot": "0,-12", "kind": "impact", "snap": "ichor,white", "max": 48},
    # pickups/collect-burst: a flash and a ring snapping out. Only the first 4 frames (0.13 s) so the ring stops at 46 px (the full
    # 10 frames were 55 x 66); pivot on the centre of the burst (the library origin is on the floor, 30 px below it).
    "ram_shock": {"effect": "pickups/collect-burst", "opts": GOLD_OPTS, "keep": 4, "pivot": "0,-30", "kind": "impact", "snap": "ichor,white", "max": 48},
    # explosions/small-explosion with stone chunks in the steel ramp: the cracked wall's debris
    "wall_debris": {"effect": "explosions/small-explosion", "opts": {**GOLD_OPTS, "palette": ["#2e2742", "#4a4166", "#766c98", "#b5b4d0", "#e08a14", "#ffc934", "#fff08a", "#ffffff"], "stone": "#766c98", "size": 0.5}, "keep": 20, "kind": "charged", "snap": "steel,ichor,white", "max": 128},
    # impacts/bullet-impact at a low height, first 4 frames, pivot on the contact point: a tiny gold spark where the Leviathan hook bites
    # (impacts/hit-spark has a fixed 35 px ray and does not fit the 24-48 px impact budget at this size)
    "hook_latch": {"effect": "impacts/bullet-impact", "opts": {**GOLD_OPTS, "height": 5}, "keep": 4, "pivot": "0,-5", "kind": "impact", "snap": "ichor,white", "max": 40},
    # holy/sunburst: gold rays out of a white core, first 24 frames: the unlock's gold-crack burst
    "unlock_burst": {"effect": "holy/sunburst", "opts": {"palette": GOLD_OPTS["palette"]}, "keep": 24, "kind": "charged", "snap": "ichor,white", "max": 128},
}

RING_RAMP = ["#fff08a", "#ffc934", "#e08a14", "#8a4410"]
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def run(cmd: list[str]) -> None:
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    sys.stdout.write(r.stdout)
    if r.returncode != 0:
        sys.stderr.write(r.stderr)
        raise SystemExit(f"command failed: {' '.join(cmd)}")


def crop_sheet(png: Path, js: Path, keep: int) -> None:
    """Keep the first `keep` frames (columns) of a one-angle sheet, re-fit the cell to what those frames use, fix the json."""
    data = json.loads(js.read_text(encoding="utf-8"))
    px = data["meta"]["pixelfx"]
    n = int(px["frames"])
    keep = min(keep, n)
    cw, ch = px["frameSize"]
    pv = px["pivot"]
    im = Image.open(png).convert("RGBA")
    cells = [im.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(keep)]
    x0, y0, x1, y1 = pv[0], pv[1], pv[0], pv[1]
    for c in cells:
        bb = c.getchannel("A").getbbox()
        if bb:
            x0, y0, x1, y1 = min(x0, bb[0]), min(y0, bb[1]), max(x1, bb[2] - 1), max(y1, bb[3] - 1)
    x0, y0, x1, y1 = x0 - 1, y0 - 1, x1 + 1, y1 + 1
    ncw, nch = x1 - x0 + 1, y1 - y0 + 1
    if ncw % 2:
        ncw += 1
        x1 += 1
    if nch % 2:
        nch += 1
        y1 += 1
    sheet = Image.new("RGBA", (keep * ncw, nch), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        piece = Image.new("RGBA", (ncw, nch), (0, 0, 0, 0))
        piece.paste(c.crop((x0, y0, x0 + ncw, y0 + nch)), (0, 0))
        sheet.paste(piece, (i * ncw, 0))
    sheet.save(png)
    name = data["meta"]["image"].rsplit(".", 1)[0]
    fps = int(px["fps"])
    data["frames"] = [{"filename": f"{name} a000 {i}", "frame": {"x": i * ncw, "y": 0, "w": ncw, "h": nch}, "rotated": False, "trimmed": False,
                       "spriteSourceSize": {"x": 0, "y": 0, "w": ncw, "h": nch}, "sourceSize": {"w": ncw, "h": nch}, "duration": round(1000 / fps)}
                      for i in range(keep)]
    data["meta"]["size"] = {"w": keep * ncw, "h": nch}
    data["meta"]["frameTags"] = [{"name": "a000", "from": 0, "to": keep - 1, "direction": "forward"}]
    px["frames"] = keep
    px["columns"] = keep
    px["frameSize"] = [ncw, nch]
    px["pivot"] = [pv[0] - x0, pv[1] - y0]
    px.pop("act", None)  # the cropped effect is not the act any more
    px["loop"] = False  # a relic effect is a one-shot: force-field and sunburst are loops in the library, a cropped flash is not
    js.write_text(json.dumps(data, indent=1), encoding="utf-8", newline=LF)
    print(f"  cropped {name}: {n} -> {keep} frames, cell {cw}x{ch} -> {ncw}x{nch}")


def render_pixelfx(key: str, spec: dict) -> tuple[Path, Path]:
    out = WIP / f"relic_{key}"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    cmd = ["node", str(EXPORTER), spec["effect"], "--name", f"relic_{key}", "--out", str(out), "--opts", json.dumps(spec["opts"]),
           "--angles", "0", "--snap", spec["snap"], "--ramp", "ichor", "--fps", "30"]
    if spec.get("pivot"):
        cmd += ["--pivot", spec["pivot"]]
    run(cmd)
    png, js = out / f"relic_{key}.png", out / f"relic_{key}.json"
    if spec.get("keep"):
        crop_sheet(png, js, int(spec["keep"]))
    return png, js


def hex_rgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def render_sigh_ring() -> tuple[Path, Path]:
    """A flat gold ring that opens under the feet: 10 frames, 48 x 16, pivot at the centre of the ellipse."""
    key = "sigh_ring"
    out = WIP / f"relic_{key}"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    n, cw, ch, fps = 10, 48, 16, 30
    cx, cy = cw // 2, ch // 2
    sheet = Image.new("RGBA", (n * cw, ch), (0, 0, 0, 0))
    ramp = [hex_rgb(c) for c in RING_RAMP]
    for f in range(n):
        t = f / (n - 1)
        rx = 5.0 + t * 18.0
        ry = 1.5 + t * 5.0
        fade = max(0.0, (t - 0.45) / 0.55)
        shade = ramp[min(3, int(t * 4.0))]
        for rho, c_idx in ((1.0, None), (0.62, 1)):
            if rho < 1.0 and f < 2:
                continue
            for y in range(ch):
                for x in range(cw):
                    d = ((x + 0.5 - cx) / (rx * rho)) ** 2 + ((y + 0.5 - cy) / (ry * rho)) ** 2
                    band = 0.30 if rho == 1.0 else 0.38
                    if abs(d - 1.0) > band:
                        continue
                    # ordered-dither fade: a pixel survives when its Bayer threshold is above the fade amount
                    if (BAYER[((y & 3) << 2) | (x & 3)] + 0.5) / 16.0 <= fade:
                        continue
                    col = shade if c_idx is None else ramp[min(3, int(t * 4.0) + 1)]
                    top_light = y < cy and rho == 1.0 and t < 0.6
                    if top_light:
                        col = ramp[0]
                    sheet.putpixel((f * cw + x, y), (*col, 255))
        # a few upward sparks (single pixels) lifting off the ring in the middle of the burst
        if 2 <= f <= 7:
            for k, dx in enumerate((-0.8, -0.3, 0.4, 0.9)):
                sy = cy - 2 - int((f - 2) * (1.0 + 0.4 * k))
                sx = cx + int(dx * rx)
                if 0 <= sx < cw and 0 <= sy < ch and (f + k) % 2 == 0:
                    sheet.putpixel((f * cw + sx, sy), (*ramp[0], 255))
    png = out / f"relic_{key}.png"
    sheet.save(png)
    frames = [{"filename": f"relic_{key} a000 {i}", "frame": {"x": i * cw, "y": 0, "w": cw, "h": ch}, "rotated": False, "trimmed": False,
               "spriteSourceSize": {"x": 0, "y": 0, "w": cw, "h": ch}, "sourceSize": {"w": cw, "h": ch}, "duration": round(1000 / fps)} for i in range(n)]
    data = {"frames": frames, "meta": {
        "app": "tools/relic_fx.py (Calamity custom puff)", "version": "1", "image": f"relic_{key}.png", "format": "RGBA8888",
        "size": {"w": n * cw, "h": ch}, "scale": "1", "frameTags": [{"name": "a000", "from": 0, "to": n - 1, "direction": "forward"}],
        "pixelfx": {"id": "custom/sigh-ring", "name": "Bottled Sigh ring", "fps": fps, "loop": False, "frames": n, "frameSize": [cw, ch],
                    "pivot": [cx, cy], "columns": n, "angles": [0], "angleOption": "angle", "ramp": "ichor", "snap": "ichor", "options": {}}}}
    js = out / f"relic_{key}.json"
    js.write_text(json.dumps(data, indent=1), encoding="utf-8", newline="\n")
    return png, js


BG = (26, 21, 38, 255)  # master palette night 1a1526


def sheet_info(gid: str) -> tuple[Image.Image, int, int, int, tuple[int, int]]:
    """Open an imported relic sheet: image, cell w, cell h, frames, content (w, h) = union of every frame's opaque pixels."""
    entry = json.loads((ROOT / CATALOG).read_text(encoding="utf-8"))[gid]
    im = Image.open(ROOT / entry["sheet"].replace("res://", "")).convert("RGBA")
    cw, ch = entry["size"]
    n = int(entry["frames"])
    x0 = y0 = 10**6
    x1 = y1 = -1
    for i in range(n):
        bb = im.crop((i * cw, 0, (i + 1) * cw, ch)).getchannel("A").getbbox()
        if bb:
            x0, y0, x1, y1 = min(x0, bb[0]), min(y0, bb[1]), max(x1, bb[2]), max(y1, bb[3])
    return im, cw, ch, n, (x1 - x0, y1 - y0)


def contact_sheet(ids: list[str], scale: int, out: Path, max_cols: int) -> None:
    """A proof picture of effects at native pixels x`scale` on the palette night colour: one row per effect, up to `max_cols`
    frames per row picked evenly, a label with the cell and content size (image labels only, never in the game)."""
    from PIL import ImageDraw
    rows = [(gid, *sheet_info(gid)) for gid in ids]
    pitch = max(r[2] for r in rows) * scale + 12
    label_w = 190
    heights = [max(r[3] * scale + 16, 84) for r in rows]
    sheet = Image.new("RGBA", (label_w + pitch * max_cols, sum(heights)), BG)
    d = ImageDraw.Draw(sheet)
    y = 0
    for (gid, im, cw, ch, n, (w, h)), rh in zip(rows, heights):
        d.text((6, y + 6), gid, fill=(240, 235, 220, 255))
        d.text((6, y + 20), f"cell {cw}x{ch}  {n} frames", fill=(150, 150, 170, 255))
        d.text((6, y + 34), f"content {w}x{h} px", fill=(255, 201, 52, 255))
        cols = min(max_cols, n)
        picks = [round(i * (n - 1) / max(1, cols - 1)) for i in range(cols)] if cols > 1 else [0]
        for c, f in enumerate(picks):
            cell = im.crop((f * cw, 0, (f + 1) * cw, ch)).resize((cw * scale, ch * scale), Image.NEAREST)
            sheet.alpha_composite(cell, (label_w + c * pitch, y + 8))
            d.text((label_w + c * pitch, y + rh - 12), f"f{f}", fill=(110, 110, 135, 255))
        y += rh
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"wrote {out} {sheet.size}")


# ---- the Leviathan hook head: 16 pre-rendered angles, 11 x 11 px each, steel with a gold tip, drawn here (no pixelfx effect fits) ----
HOOK_CELL = 11
HOOK_OUT = "assets/approved/fx/relic_hook/relic_hook.png"
HOOK_COLORS = {"line": (26, 21, 38), "lo": (74, 65, 102), "mid": (118, 108, 152), "hi": (181, 180, 208), "tip": (255, 201, 52), "tip_hi": (255, 240, 138)}


def hook_shape(x: float, y: float) -> str | None:
    """Local coordinates, +x = the way the hook points, origin = the cell centre. A spear head with two barbs and a short shaft."""
    ax = abs(y)
    if -4.2 <= x <= -1.0 and ax <= 0.55:
        return "shaft"
    if -1.0 < x <= 4.6 and ax <= (4.6 - x) * 0.46:  # the spear head: a triangle that narrows to the tip
        return "tip" if x > 3.0 else "head"
    if -2.8 <= x <= -0.4 and abs(ax - (-0.4 - x) * 0.6 - 1.9) <= 0.55:  # two short barbs sweeping back and out
        return "barb"
    return None


def render_hook_heads() -> Path:
    """16 angles (index 0 = right, clockwise on screen, 22.5 degrees apart) x 11 x 11 px, alpha 0/255, master palette only."""
    import math
    n, c = 16, HOOK_CELL
    sheet = Image.new("RGBA", (n * c, c), (0, 0, 0, 0))
    for i in range(n):
        a = i * (2.0 * math.pi / n)
        ca, sa = math.cos(a), math.sin(a)
        kind: dict[tuple[int, int], str] = {}
        for py in range(c):
            for px in range(c):
                dx, dy = px - 5.0, py - 5.0  # pixel centre relative to the cell centre (pixel 5,5 is the centre)
                lx, ly = dx * ca + dy * sa, -dx * sa + dy * ca  # rotate into the hook's frame
                k = hook_shape(lx, ly)
                if k:
                    kind[(px, py)] = k
        for (px, py), k in kind.items():
            dx, dy = px - 5.0, py - 5.0
            lx, ly = dx * ca + dy * sa, -dx * sa + dy * ca
            if k == "tip":
                col = HOOK_COLORS["tip_hi"] if lx > 3.8 else HOOK_COLORS["tip"]
            elif k == "shaft":
                col = HOOK_COLORS["mid"] if ly <= 0 else HOOK_COLORS["lo"]
            else:
                # light from the top left (pixelfx LIGHT): the upper edge of the head is the highlight
                lit = (-0.55 * dx + -0.72 * dy)
                col = HOOK_COLORS["hi"] if lit > 1.2 else (HOOK_COLORS["mid"] if lit > -1.2 else HOOK_COLORS["lo"])
            sheet.putpixel((i * c + px, py), (*col, 255))
        for (px, py) in list(kind):  # 1 px dark outline on the 4-neighbours that are empty
            for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                qx, qy = px + ox, py + oy
                if 0 <= qx < c and 0 <= qy < c and (qx, qy) not in kind and sheet.getpixel((i * c + qx, qy))[3] == 0:
                    sheet.putpixel((i * c + qx, qy), (*HOOK_COLORS["line"], 255))
    out = ROOT / HOOK_OUT
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    meta = {"_about": "Leviathan hook head, 16 pre-rendered angles (night 01 E2). index 0 = pointing right, clockwise on screen, 22.5 degrees apart. Cell 11x11, tip about 4 px from the cell centre.",
            "cell": [c, c], "angles": n, "step_deg": 360 / n, "colors": {k: "#%02x%02x%02x" % v for k, v in HOOK_COLORS.items()}}
    (out.with_suffix(".json")).write_bytes((json.dumps(meta, indent=1) + LF).encode("utf-8"))
    # a proof picture: the 16 drawings at x8 on the night colour
    from PIL import ImageDraw
    scale, pad = 8, 6
    big = Image.new("RGBA", (8 * (c * scale + pad) + pad, 2 * (c * scale + pad) + pad), BG)
    for i in range(n):
        cell = sheet.crop((i * c, 0, (i + 1) * c, c)).resize((c * scale, c * scale), Image.NEAREST)
        big.alpha_composite(cell, (pad + (i % 8) * (c * scale + pad), pad + (i // 8) * (c * scale + pad)))
    proof = ROOT / "proofs/n1/relic_grapple"
    proof.mkdir(parents=True, exist_ok=True)
    big.save(proof / "hook_heads_x8.png")
    return out


def main() -> int:
    if sys.argv[1:2] == ["hook"]:
        print(render_hook_heads())
        return 0
    if sys.argv[1:2] == ["sheet"]:
        # python tools/relic_fx.py sheet  -> the proof pictures of the six relic effects and of the shield block
        ids = [f"relic_{k}" for k in ("ram_flash", "shield_block", "ram_shock", "wall_debris", "unlock_burst", "sigh_ring")]
        contact_sheet(ids, 3, ROOT / "proofs/n1/relic_sigh/relic_effects_sheet_x3.png", 6)
        contact_sheet(["relic_shield_block"], 6, ROOT / "proofs/n1/relic_rampart/shield_block_sheet_x6.png", 4)
        return 0
    want = sys.argv[1:] or [*SPECS.keys(), "sigh_ring"]
    for key in want:
        print(f"== {key}")
        if key == "sigh_ring":
            png, js = render_sigh_ring()
            kind = "impact"
        else:
            spec = SPECS[key]
            png, js = render_pixelfx(key, spec)
            kind = spec["kind"]
        run([sys.executable, "tools/fx_import.py", str(png), str(js), "--id", f"relic_{key}", "--kind", kind, "--ramp", "ichor", "--catalog", CATALOG])
    run([sys.executable, "tools/fx_import.py", "--check", "--catalog", CATALOG])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
