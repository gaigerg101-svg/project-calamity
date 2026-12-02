"""Run 16 lane D: the EYE socket on every hero drawing (GG: "a glow trail coming off his eye").

  python tools/r16d/eye_sockets.py            # adds "eye": [x, y] to every drawing in data/anim/hero_pl/sockets/*_sockets.json
  python tools/r16d/eye_sockets.py --sheet    # also writes proofs/r16/d/eye/eye_sockets.png (4x, eye red, head yellow)

Through the existing socket chain (tools/paperdoll/sockets_masks.py wrote head / back / hand / feet per drawing; PaperDoll.socket_local reads
them): no new body drawings, no change to the masks. The eye is found on the drawing itself: the face is the patch of skin (the region mask's
skin colour) nearest the head socket; his eye is one pixel off that patch toward the crown (the dark band over his cheek). The fall clips, where
the head socket is not his head (it is the top of the drawing), are placed by hand (HAND). A drawing with no face in view (his back, a tumble) takes the eye of the nearest drawing of the same
strip that has one, moved by how far its head socket moved; a strip with none at all takes head + (2, 4), the idle key's offset.
Cell px, facing right, like every socket.
"""
from __future__ import annotations

import glob
import json
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SOCK = os.path.join(ROOT, "data", "anim", "hero_pl", "sockets")
STRIPS = os.path.join(ROOT, "assets", "approved", "hero_pl")
SKIN = (0xEF, 0xB8, 0x93)
NEAR = 11  # px: a face is within this of the head socket
IDLE_OFF = (2, 4)


def clusters(pts: set) -> list[list]:
    seen: set = set()
    out = []
    for p in pts:
        if p in seen:
            continue
        stack, cl = [p], []
        seen.add(p)
        while stack:
            q = stack.pop()
            cl.append(q)
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    n = (q[0] + dx, q[1] + dy)
                    if n in pts and n not in seen:
                        seen.add(n)
                        stack.append(n)
        out.append(cl)
    return out


# Drawings where his head is not the top of the drawing (the head socket is the topmost point: a raised hand, a boot): placed by eye on a 5x
# grid sheet (lane D, Run 16). fall_idle: every drawing is the same pose. fall_tumble: the curled body turns 45 degrees a drawing; the eye rides
# 15 px from its middle.
HAND = {
    # Session 3 (the lead: "his eye stays in shadow"): these sat on the front edge of his cheek (light skin: a white core did not show there).
    # Each is one pixel up and one back now: IN the dark band over his cheek, where his eye is.
    "fall_idle": {i: [52, 33] for i in range(8)},
    "fall_drift": {0: [52, 33], 1: [52, 33], 2: [52, 38]},
    "fall_dive": {0: [51, 40], 1: [42, 50], 2: [36, 53]},
    "fall_dive_hold": {i: [35, 53] for i in range(4)},
    "fall_flare": {0: [48, 21], 1: [36, 15], 2: [36, 16], 3: [36, 16]},
    "fall_reel": {0: [48, 23], 1: [43, 19], 2: [38, 17]},
    "fall_tumble": {0: [29, 17], 1: [41, 18], 2: [47, 26], 3: [47, 39], 4: [39, 49], 5: [26, 48], 6: [20, 37], 7: [20, 25]},
    "double_jump": {1: [27, 29], 2: [22, 33], 3: [26, 41], 4: [36, 37], 5: [38, 27]},  # Run 18 B: 4 and 5 are Run 17's 180-degree turns of 1 and 2 (the eye turns with the body)
}


def eye_of(mask: Image.Image, cell: Image.Image, head: list) -> list | None:
    w, h = mask.size
    mp = mask.load()
    cp = cell.load()
    hx, hy = head
    pts = {(x, y) for y in range(max(0, hy - 3), min(h, hy + NEAR + 3)) for x in range(max(0, hx - NEAR), min(w, hx + NEAR + 1))
           if mp[x, y][3] == 255 and mp[x, y][:3] == SKIN}
    best = None
    for cl in clusters(pts):
        if len(cl) < 3:
            continue
        cx = sum(p[0] for p in cl) / len(cl)
        cy = sum(p[1] for p in cl) / len(cl)
        d = ((cx - hx) ** 2 + (cy - hy) ** 2) ** 0.5
        if d <= NEAR and (best is None or d < best[0]):
            best = (d, cl, cx, cy)
    if best is None:
        return None
    _, cl, cx, cy = best
    # one pixel off the face patch toward the head socket (the crown): on an upright head that is the dark band just above the cheek
    vx, vy = hx - cx, hy - cy
    n = max(1e-6, (vx * vx + vy * vy) ** 0.5)
    vx, vy = vx / n, vy / n
    top = max(cl, key=lambda p: (p[0] - cx) * vx + (p[1] - cy) * vy)  # the patch's pixel nearest the crown
    row = [p for p in cl if abs(((p[0] - top[0]) * vx + (p[1] - top[1]) * vy)) < 0.6]
    front = max(row, key=lambda p: p[0] * abs(vy) - p[1] * vx)  # the front end of that edge (facing right on an upright head)
    ex, ey = int(round(front[0] + vx * 1.0)), int(round(front[1] + vy * 1.0))
    ex, ey = min(max(ex, 0), w - 1), min(max(ey, 0), h - 1)
    if cp[ex, ey][3] == 0:  # off the drawing: stay on the patch's edge
        ex, ey = front
    return [ex, ey]


def on_drawing(strip: Image.Image, x0: int, cw: int, ch: int, e: list) -> list:
    """The nearest opaque pixel of the drawing (the eye is always ON him)."""
    if strip.getpixel((x0 + e[0], e[1]))[3] == 255:
        return e
    best = None
    for r in range(1, 9):
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                x, y = e[0] + dx, e[1] + dy
                if 0 <= x < cw and 0 <= y < ch and strip.getpixel((x0 + x, y))[3] == 255:
                    d = dx * dx + dy * dy
                    if best is None or d < best[0]:
                        best = (d, [x, y])
        if best is not None:
            return best[1]
    return e


def main() -> int:
    sheet = "--sheet" in sys.argv
    stats = {"drawings": 0, "found": 0, "borrowed": 0, "fallback": 0, "no_head": 0}
    sheet_rows = []
    for path in sorted(glob.glob(os.path.join(SOCK, "*_sockets.json"))):
        d = json.load(open(path, encoding="utf-8"))
        changed = False
        for key, s in d.get("strips", {}).items():
            mpath = os.path.join(STRIPS, s.get("mask", ""))
            spath = os.path.join(STRIPS, s.get("mask", "").replace("masks/", "", 1))
            if not os.path.exists(mpath) or not os.path.exists(spath):
                continue
            cw, ch = s.get("cell", d.get("cell_size", [64, 64]))
            mask = Image.open(mpath).convert("RGBA")
            strip = Image.open(spath).convert("RGBA")
            drs = s.get("drawings", [])
            eyes: list = []
            for dr in drs:
                stats["drawings"] += 1
                i = int(dr["i"])
                if "head" not in dr:
                    stats["no_head"] += 1
                    eyes.append(None)
                    dr.pop("eye", None)
                    continue
                box = (i * cw, 0, (i + 1) * cw, ch)
                hand = HAND.get(key, {})
                if not hand and len(drs) == 1:
                    hand = HAND.get(d.get("clip", ""), {})
                eyes.append(list(hand[i]) if i in hand else eye_of(mask.crop(box), strip.crop(box), dr["head"]))
            # one offset from the head socket for the whole strip (the median of what was found): the eye rides the head, it never jitters by itself
            hand_i = set(HAND.get(key, {}).keys())
            offs = [(eyes[k][0] - drs[k]["head"][0], eyes[k][1] - drs[k]["head"][1]) for k in range(len(drs)) if eyes[k] is not None and int(drs[k]["i"]) not in hand_i]
            if offs:
                mx = sorted(o[0] for o in offs)[len(offs) // 2]
                my = sorted(o[1] for o in offs)[len(offs) // 2]
                for k in range(len(drs)):
                    if "head" in drs[k] and int(drs[k]["i"]) not in hand_i:
                        eyes[k] = [drs[k]["head"][0] + mx, drs[k]["head"][1] + my]
            have = [k for k, e in enumerate(eyes) if e is not None]
            for k, dr in enumerate(drs):
                if "head" not in dr:
                    continue
                if eyes[k] is not None:
                    stats["found"] += 1
                    e = eyes[k]
                elif have:
                    j = min(have, key=lambda q: abs(q - k))
                    e = [eyes[j][0] + dr["head"][0] - drs[j]["head"][0], eyes[j][1] + dr["head"][1] - drs[j]["head"][1]]
                    stats["borrowed"] += 1
                else:
                    e = [dr["head"][0] + IDLE_OFF[0], dr["head"][1] + IDLE_OFF[1]]
                    stats["fallback"] += 1
                e = [min(max(int(e[0]), 0), cw - 1), min(max(int(e[1]), 0), ch - 1)]
                e = on_drawing(strip, int(dr["i"]) * cw, cw, ch, e)
                if dr.get("eye") != e:
                    dr["eye"] = e
                    changed = True
            if sheet:
                sheet_rows.append((key, strip, drs, cw, ch))
        if changed:
            with open(path, "w", encoding="utf-8") as f:
                json.dump(d, f, indent=1)
    print(stats)
    if sheet:
        want = [a for a in sys.argv[1:] if not a.startswith("--")] or ["idle", "run", "dash", "dash_air", "jump_rise", "jump_fall", "fall_idle", "fall_dive",
                                                                      "fall_tumble", "fall_drift", "fall_flare", "fall_reel", "hurt", "double_jump", "float"]
        rows = [r for r in sheet_rows if r[0] in want]
        sc = 4
        W = max(min(len(r[2]), 12) * r[3] for r in rows) * sc
        H = sum(r[4] for r in rows) * sc
        out = Image.new("RGBA", (W, H), (58, 58, 78, 255))
        y = 0
        for key, strip, drs, cw, ch in rows:
            for k, dr in enumerate(drs[:12]):
                i = int(dr["i"])
                c = strip.crop((i * cw, 0, (i + 1) * cw, ch)).resize((cw * sc, ch * sc), Image.NEAREST)
                out.paste(c, (k * cw * sc, y), c)
                for name, col in (("head", (255, 230, 0, 255)), ("eye", (255, 40, 40, 255))):
                    if name in dr:
                        px, py = dr[name]
                        for a in range(1, sc - 1):
                            for b in range(1, sc - 1):
                                out.putpixel((k * cw * sc + px * sc + a, y + py * sc + b), col)
            y += ch * sc
        os.makedirs(os.path.join(ROOT, "proofs", "r16", "d", "eye"), exist_ok=True)
        out.save(os.path.join(ROOT, "proofs", "r16", "d", "eye", "eye_sockets.png"))
        print("sheet rows:", [r[0] for r in rows])
    return 0


if __name__ == "__main__":
    sys.exit(main())
