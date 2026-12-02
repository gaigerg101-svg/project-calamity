"""Run 25 lane L (L3): the emissive masks of the Trials rooms, by script, never a blur.

    python tools/r25/l_emissive.py [room ...]        (default: every room with a props manifest)

For every light source in a room's props manifest (art/arenas/trials/<id>/props.json, lane C: "layer", "rect" in that layer's px, "light"),
the pixels of the source's own picture (its rect on its layer) that sit in that rect's BRIGHTEST ramp (the top EMIT_STEPS distinct values of
the rect's light-coloured pixels: a flame's core, a lamp's glass, a window's lit panes) go into <layer>_emit.png (same size as the layer,
alpha 0/255, the pixels' own colours). The game draws it over the layer with a gain above 1.0, so only those pixels reach the true glow
(PostGrade). Stone highlights never glow: only pixels inside a source's rect, and only light-coloured ones (saturation or warmth, see `lit`).
With ROOM PROPS off (Run 24 pictures) the same is done from props_r24.json into <layer>_r24_emit.png.
Run it whenever a room's pictures or manifest change (lane C's re-compose): the mask always matches the picture.
"""
from __future__ import annotations

import colorsys
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art" / "arenas" / "trials"
EMIT_STEPS = 2  # the brightest two values of a source's light pixels
KINDS_MIN_V = {"window": 0.30}  # stained glass is darker than a flame: its brightest panes still glow
MIN_V = 0.45
WINDOW_LIFT = 1.35
WINDOW_TOP = 255.0 * 0.8  # x the game's EMIT_GAIN 1.15 stays under 1.0


def lit(rgb: tuple[int, int, int], kind: str) -> bool:
    h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0)
    if v < KINDS_MIN_V.get(kind, MIN_V):
        return False
    if kind == "window":
        return s >= 0.30
    return s >= 0.22 or v >= 0.80  # a flame: warm and saturated, or near white


OWN_SHARE = 0.7
_counts: dict[int, dict] = {}


def own_share(im: Image.Image, boxes: list, rgb: tuple[int, int, int]) -> float:
    """The share of this colour's pixels in the layer that lie inside ANY source box of the layer (two copies of one candelabrum share)."""
    key = id(im)
    if key not in _counts:
        cnt: dict = {}
        inside: dict = {}
        px = im.load()
        seen: set = set()
        for (x, y, w, h) in boxes:
            for yy in range(max(0, y), min(im.height, y + h)):
                for xx in range(max(0, x), min(im.width, x + w)):
                    if (xx, yy) in seen:
                        continue
                    seen.add((xx, yy))
                    c = px[xx, yy]
                    if c[3] == 255:
                        inside[c[:3]] = inside.get(c[:3], 0) + 1
        for yy in range(im.height):
            for xx in range(im.width):
                c = px[xx, yy]
                if c[3] == 255:
                    cnt[c[:3]] = cnt.get(c[:3], 0) + 1
        _counts[key] = (cnt, inside)
    cnt, inside = _counts[key]
    return inside.get(rgb, 0) / max(1, cnt.get(rgb, 1))


def layer_png(rid: str, layer: str, r24: bool, r26: bool = False) -> Path:
    if r26 and (ART / rid / f"{layer}_r26.png").exists():
        return ART / rid / f"{layer}_r26.png"
    if r24 and (ART / rid / f"{layer}_r24.png").exists():
        return ART / rid / f"{layer}_r24.png"
    return ART / rid / f"{layer}.png"


def build(rid: str, r24: bool = False, r26: bool = False) -> dict:
    """r26: Run 26's polished take (lane C's WORLD > R26 ROOM POLISH): props_r26.json over <layer>_r26.png -> <layer>_r26_emit.png, only for
    the layers that have an _r26 picture (an untouched layer keeps its Run 25 mask)."""
    man = ART / rid / ("props_r26.json" if r26 else ("props_r24.json" if r24 else "props.json"))
    if not man.exists():
        return {}
    doc = json.loads(man.read_text(encoding="utf-8"))
    props = doc.get("items", doc.get("props", []))
    out: dict[str, Image.Image] = {}
    _counts.clear()
    boxes: dict[str, list] = {}
    for p in props:
        li = p.get("light")
        if isinstance(li, dict) and str(li.get("kind", "")) not in ("door", "shaft"):
            boxes.setdefault(str(p.get("layer", "play")), []).append(tuple(int(v) for v in li.get("box", p.get("rect", [0, 0, 0, 0]))))
    images: dict[str, Image.Image] = {}
    counts: dict[str, int] = {}
    for p in props:
        li = p.get("light")
        if not isinstance(li, dict):
            continue
        layer = str(p.get("layer", "play"))
        kind = str(li.get("kind", "candle"))
        if kind in ("door", "shaft"):
            continue  # light with no painted bright pixels of its own (the door's spill is drawn by the door)
        src = layer_png(rid, layer, r24, r26)
        if not src.exists() or (r26 and not src.name.endswith("_r26.png")):
            continue
        if layer not in images:
            images[layer] = Image.open(src).convert("RGBA")
        im = images[layer]
        if layer not in out:
            out[layer] = Image.new("RGBA", im.size, (0, 0, 0, 0))
            counts[layer] = 0
        x, y, w, h = (int(v) for v in li.get("box", p.get("rect", [0, 0, 0, 0])))  # the source's flame / glass pixels (lane C's box)
        px = im.load()
        cand: list[tuple[int, int, tuple[int, int, int]]] = []
        for yy in range(max(0, y), min(im.height, y + h)):
            for xx in range(max(0, x), min(im.width, x + w)):
                c = px[xx, yy]
                if c[3] == 255 and lit(c[:3], kind):
                    cand.append((xx, yy, c[:3]))
        if not cand:
            continue
        # a colour that is mostly painted OUTSIDE the source (a dithered moonbeam that starts at the glass, the wall's own highlight) is
        # not the source's light: only colours with >= OWN_SHARE of their layer pixels inside this box glow
        # a dithered moonbeam that starts at the glass is a checker of lone pixels, never a pane or a flame: a pixel glows only when enough
        # of its 4 neighbours are lit too (a window's pane: 2, a flame's 2-3 px core: 1)
        lit_at = {(xx, yy) for xx, yy, _ in cand}
        need = 2 if kind == "window" else 1
        cand = [t for t in cand if sum((t[0] + dx, t[1] + dy) in lit_at for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= need]
        if not cand:
            continue
        vals = sorted({max(c) for _, _, c in cand}, reverse=True)[:EMIT_STEPS]
        dst = out[layer].load()
        for xx, yy, c in cand:
            if max(c) in vals:
                # stored at full value with its own hue and saturation (c / max(c)): the game's small gain (EMIT_GAIN 1.15) lifts only the
                # top channel over 1.0, so the glow keeps the flame's hue (a big gain clipped two channels: a rose-amber flame read yellow-gold)
                # a window's panes only brighten (x WINDOW_LIFT, kept under 1.0 after the gain: no bloom): lifted to full value its dark
                # glass read as a sparkle of cyan stars (the 11:00 stills); a flame goes to full value and blooms
                m = max(c)
                k = min(WINDOW_LIFT, WINDOW_TOP / m) if kind == "window" else 255.0 / m
                dst[xx, yy] = (min(255, round(c[0] * k)), min(255, round(c[1] * k)), min(255, round(c[2] * k)), 255)
                counts[layer] += 1
    suffix = "_r26_emit.png" if r26 else ("_r24_emit.png" if r24 else "_emit.png")
    for layer, im in out.items():
        dst = ART / rid / f"{layer}{suffix}"
        if counts.get(layer, 0) > 0:
            im.save(dst)
            record(dst, f"tools/r25/l_emissive.py {rid}", [f"derived: {layer_png(rid, layer, r24, r26).name} (its own pixels in the manifest's light boxes)"])
        elif dst.exists():
            dst.unlink()  # no glowing pixel on this layer: no mask (and no stale one)
            imp = dst.with_name(dst.name + ".import")
            if imp.exists():
                imp.unlink()
    return counts


def record(path: Path, script: str, pieces: list) -> None:
    """art/kit/provenance.json (tools/r18/art_checks.py provenance): the same writer as tools/r18/kit.py record()."""
    pf = ROOT / "art/kit/provenance.json"
    prov = json.loads(pf.read_text(encoding="utf-8")) if pf.exists() else {}
    prov[path.relative_to(ROOT).as_posix()] = {"script": script, "pieces": pieces, "mockup": None}
    with open(pf, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(prov, indent=1, sort_keys=True))


def main() -> None:
    rooms = sys.argv[1:] or sorted(d.name for d in ART.iterdir() if d.is_dir())
    for rid in rooms:
        for r24 in (False, True):
            c = build(rid, r24)
            if c:
                print(f"R25L EMIT {rid} {'r24' if r24 else 'r25'} {c}")
        if (ART / rid / "props_r26.json").exists():
            c = build(rid, False, True)
            print(f"R26L EMIT {rid} r26 {c}")


if __name__ == "__main__":
    main()
