#!/usr/bin/env python3
"""Run 17 lane B: the true form's last DIVE and its IMPACT on the ground (C4 "the ground": the last dive, the impact), added to its sheet.

  python -I tools/r17b/true_form_r17.py        (runs Run 16's tools/r16b/true_form.py first, then appends; then a Godot import)

Sources (PixelLab, docs/pixellab_log_r17_b.md calls 19-22, raw in assets/wip/desire_r17/raw/, 160 px canvases facing left like Run 16's):
tfdive2 (head first, arms reaching down, wings swept back), tfland3 (crumpled on the ground, braced on one arm, wings up), the dive's
shudder (tw_tfdiveh_1..3, a loop on itself) and the impact chain (tw_tfland_1..7, dive -> land). Each drawing goes through Run 16's own
prepare (palette snap, no gold or amber, the ring -> the thin bone arc on the glow sheet) and keeps the place the generator gave it on its
canvas (a chain between two keys shares one canvas), so nothing is slid.

Clips added: `true_dive` (loop, 16 ticks), `true_impact` (30 ticks: the hands hit, it crumples, it settles), `true_downed` (loop: the
crumpled key breathing on its shudder-free drawings). Lane C's ground beat plays them (they are new names: nothing plays them yet).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r16b"))
import true_form as tf  # noqa: E402

RAW17 = ROOT / "assets" / "wip" / "desire_r17" / "raw"
NEW = (["tfdive2", "tw_tfdiveh_1", "tw_tfdiveh_2", "tw_tfdiveh_3"] + [f"tw_tfland_{i}" for i in range(1, 8)] + ["tfland3"]
       + [f"tw_tfbreath_{i}" for i in range(1, 8)] + [f"tw_tfreachup_{i}" for i in range(1, 8)])
NAMES = {"tfdive2": "dive_0", "tw_tfdiveh_1": "dive_1", "tw_tfdiveh_2": "dive_2", "tw_tfdiveh_3": "dive_3", "tfland3": "land_8",
         **{f"tw_tfland_{i}": f"land_{i}" for i in range(1, 8)},
         **{f"tw_tfbreath_{i}": f"breath_{i}" for i in range(1, 8)}, **{f"tw_tfreachup_{i}": f"reachup_{i}" for i in range(1, 8)}}
CLIPS: dict[str, tuple[list, bool, str]] = {
    "true_dive": ([("dive_0", 4), ("dive_1", 4), ("dive_2", 4), ("dive_3", 4)], True, "C4: its last dive, head first, the wings shuddering in the wind (loop)"),
    "true_impact": ([("land_1", 2), ("land_2", 2), ("land_3", 3), ("land_4", 3), ("land_5", 4), ("land_6", 4), ("land_7", 5), ("land_8", 7)], False,
                    "C4: the hands hit the ground, the body crumples over them, the wings settle (8 drawings, 30 ticks)"),
    # session 5 (Build 2 critic: frozen holds before the choice): the crumpled hold breathes through its own chain (call 53), 8 drawings
    "true_downed": ([("land_8", 4)] + [(f"breath_{i}", 4) for i in range(1, 8)], True, "C4: crumpled on the ground after the impact, heaving (loop, 8 drawings)"),
    # session 5 (the spare, never captured; Run 16's palms-up reach drawn but never played from the crumpled pose): it lifts its head and
    # raises both arms up to him (call 54), then the reach ends palms up (Run 16's reach_1..5). For the spare's "catch" mark.
    "true_spare_reach": ([("land_8", 3)] + [(f"reachup_{i}", 3) for i in range(1, 8)] + [("reach_1", 3), ("reach_3", 3), ("reach_4", 4), ("reach_5", 8)], False,
                         "C4 the spare: from the crumpled pose it lifts its head and reaches up to him, ending palms up (14 drawings, 42 ticks; then true_reach_hold)"),
}


def main() -> int:
    rc = tf.main()
    if rc:
        return rc
    pal = tf.b15.palette()
    meta_p = tf.OUT / "desire.json"
    meta = json.loads(meta_p.read_text())
    sheet = Image.open(tf.OUT / "desire.png").convert("RGBA")
    glow = Image.open(tf.OUT / "desire_glow.png").convert("RGBA")
    names = list(meta["frame_names"])
    import math
    raw16 = tf.RAW
    tf.RAW = RAW17
    _l, arc_land, _o = tf.prepare("tfland3", pal)
    tf.RAW = raw16
    _r, arc_reach, _o2 = tf.prepare("tf2_reach_1", pal)
    tf.RAW = RAW17

    def centre(arc: set) -> tuple[float, float]:
        xs, ys = [q[0] for q in arc], [q[1] for q in arc]
        return ((min(xs) + max(xs)) / 2, max(ys) - 1.5) if arc else (80.0, 30.0)

    c_land, c_reach = centre(arc_land), centre(arc_reach)

    def draw_arc(im: Image.Image, cx: float, cy: float, over: bool = False) -> set:
        """Final session (lead: the reach-up and breathing drawings had no halo: the generator drew no ring, so the arc blinked out): the
        same 8 x 3 bone arc prepare() draws, at the centre its neighbours' arcs have (the breath: the crumpled key's; the reach-up: moved
        from the crumpled key's to the reach's over the chain)."""
        px = im.load()
        out: set = set()
        for k in range(720):
            ang = 110 + k * (200 / 720)
            if 196 <= ang <= 203:
                continue
            x = int(round(cx + 8 * math.cos(math.radians(ang))))
            y = int(round(cy + 3 * math.sin(math.radians(ang))))
            if (x, y) in out or not (0 <= x < im.width and 0 <= y < im.height) or (px[x, y][3] and not over):
                continue
            out.add((x, y))
            px[x, y] = (tf.IVORY if y <= cy else tf.BONE) + (255,)
        return out
    cells, glows = [], []
    for src in NEW:
        if not (RAW17 / f"{src}.png").exists():
            print("missing", src)
            return 2
        im, arc, _ok = tf.prepare(src, pal)
        if src == "tfland3" or src.startswith(("tw_tfbreath_", "tw_tfreachup_")):
            # final session (pass 3): one rule for the crumpled pose, its breathing and the reach-up, so the halo never jumps: over the head (3 px
            # over the top of its lavender hair, centred on the hair's top rows), drawn in front of anything there (the head sits under a
            # wing). Whatever arc prepare() placed (at a ring the generator drew in the wing feathers, or none) is taken off first; it was drawn
            # only into empty pixels, so clearing it is exact.
            hp = im.load()
            for q in arc:
                hp[q] = (0, 0, 0, 0)
            hair = [(x, y) for y in range(im.height) for x in range(im.width) if hp[x, y][3] and hp[x, y][:3] in ((181, 180, 208), (118, 108, 152))]
            top = min(q[1] for q in hair)
            xs = [q[0] for q in hair if q[1] <= top + 5]
            arc = draw_arc(im, sum(xs) / len(xs), top - 3, True)
        cell = Image.new("RGBA", tf.CELL, (0, 0, 0, 0))
        cell.paste(im, tf.PASTE, im)
        g = Image.new("RGBA", tf.CELL, (0, 0, 0, 0))
        gp, cp = g.load(), cell.load()
        for (x, y) in arc:
            gp[x + tf.PASTE[0], y + tf.PASTE[1]] = cp[x + tf.PASTE[0], y + tf.PASTE[1]]
        cells.append(cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
        glows.append(g.transpose(Image.Transpose.FLIP_LEFT_RIGHT))
    total = len(names) + len(cells)
    rows = (total + tf.COLS - 1) // tf.COLS
    big = Image.new("RGBA", (tf.COLS * tf.CELL[0], rows * tf.CELL[1]), (0, 0, 0, 0))
    bigg = Image.new("RGBA", big.size, (0, 0, 0, 0))
    big.paste(sheet, (0, 0))
    bigg.paste(glow, (0, 0))
    base_sock = meta["sockets"][names[0]]
    for k, (src, c, g) in enumerate(zip(NEW, cells, glows)):
        i = len(names)
        x, y = (i % tf.COLS) * tf.CELL[0], (i // tf.COLS) * tf.CELL[1]
        big.paste(c, (x, y))
        bigg.paste(g, (x, y))
        n = NAMES[src]
        names.append(n)
        meta["frames"].append({"filename": n, "frame": {"x": x, "y": y, "w": tf.CELL[0], "h": tf.CELL[1]}})
        cb = c.getbbox()
        gb = g.getbbox()
        halo = [(gb[0] + gb[2]) // 2, (gb[1] + gb[3]) // 2] if gb else [(cb[0] + cb[2]) // 2, cb[1] + 6]
        sock = dict(base_sock)
        sock.update({"halo": halo, "head": [halo[0], halo[1] + 8]})
        meta["sockets"][n] = sock
    idx = {n: i for i, n in enumerate(names)}
    for clip, (seq, loop, note) in CLIPS.items():
        t2f = [idx[d] for d, t in seq for _k in range(t)]
        meta["animations"][clip] = {"first": t2f[0], "count": len(set(t2f)), "tick_to_frame": t2f, "loop": loop, "ticks": len(t2f),
                                    "source": "R17 B true form (tools/r17b/true_form_r17.py): " + note}
    meta["frame_names"] = names
    meta["sheet"] = list(big.size)
    big.save(tf.OUT / "desire.png")
    bigg.save(tf.OUT / "desire_glow.png")
    meta_p.write_text(json.dumps(meta, indent=1))
    print("true form:", len(names), "drawings;", {c: len(s[0]) for c, s in CLIPS.items()})
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
