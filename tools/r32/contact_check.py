"""Run 32 lane P: the contact check (GG 18 Nov: "the tree is clearly just floating", "an invisible hitbox before or on the bridge",
"platform hitboxes just get cut off").

  python tools/r32/contact_check.py run [--rooms=home,town,...] [--out=<dir>] [--json=<file>]   dump (one Godot run) + check
  python tools/r32/contact_check.py check <dump dir> [--rooms=...] [--json=<file>]               check an existing dump
  python tools/r32/contact_check.py crop <dump dir> <room> <x0> <y0> <x1> <y1> <out.png>         a world window of a room's overlay, x2
  Exit 1 = a FAIL. One line per room: "R32 CONTACT <room>: PASS|FAIL (n fail, n warn)", then the totals line.
  Each room also gets <dir>/<room>/overlay.png (the drawn play layer + props, colliders red / one-way cyan, every FAIL boxed magenta).

The dump (tools/r32/contact_dump.tscn) launches each BEGIN room up to the Sapheart as the game does, sweeps it so every chunk streams in,
and writes every collider and every drawn thing in world px. The "drawn ground" here = what is drawn 1:1 with the world (the play layer,
the deck, props, polygons; never a parallax picture, an actor, the HUD, a light shaft, fog or an emissive layer).

The checks (FAIL each):
  prop       a prop (a world sprite narrower than 400 px) whose base (its lowest opaque row under its middle half) is > 1 px above the
             collider top under it (a "hanging" thing far above any support is skipped: > 48 px, or > 120 px for one >= 64 px tall).
  painted    a piece of the play layer that is not connected to the drawn ground (its own alpha island, >= 12 px tall, >= 60 px of area)
             whose bottom is > 1 px above the collider top under it: a painted trunk or crate standing on air (same hanging rule).
  invisible  a collider top (inside the room) with no drawn pixel within 3 px of it over a run > 6 px: you stand on nothing you can see;
             a solid block or wall inside the room whose area is < 30 % drawn: you bump into nothing you can see.
  walkline   a collider top whose drawn surface is >= 4 px above or below it over a run >= 16 px (you sink into the drawing or walk on air).
  cut        a drawn walking surface (a top edge: opaque, with air 4 px above it) that runs on > 4 px past a collider's end at the same height:
             the platform's drawing is longer than its hitbox.
Bounds are not judged (a collider reaching above y -100, the side walls outside the room, the catch floor under a pit's art).
Allowed exceptions: tools/r32/contact_allow.json {"<room>": {"<name substring>": "<reason>"}} (each one listed in the output as ALLOW).
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
ROOMS = ["home", "town", "training", "evening", "road", "awakening", "street", "cliff", "forest", "deep", "sapheart"]
ALLOW = ROOT / "tools" / "r32" / "contact_allow.json"
SKIP_WORDS = ("emit", "fog", "cloudshadow", "rain", "glow", "light", "mist", "ray", "dust", "spark", "ember", "smoke", "leaf",
              "leaves", "firefl", "mote", "wisp", "haze", "beam", "bloom", "particle")
PROP_MAX_W = 400
HANG = 48
HANG_TALL = 120
FLOAT = 1
INVIS_RUN = 6
WALK_OFF = 4
WALK_RUN = 16
CUT = 4
PAD = 40

_img_cache: dict[str, np.ndarray] = {}


def load_rgba(path: str) -> np.ndarray | None:
    if path in _img_cache:
        return _img_cache[path]
    p = Path(path)
    if path.startswith("res://"):
        p = ROOT / path[6:]
    if not p.exists():
        _img_cache[path] = None
        return None
    a = np.asarray(Image.open(p).convert("RGBA"))
    _img_cache[path] = a
    return a


def item_rgba(it: dict) -> np.ndarray | None:
    a = load_rgba(it["tex"])
    if a is None:
        return None
    sx, sy, sw, sh = [int(round(v)) for v in it["src"]]
    a = a[max(0, sy):sy + sh, max(0, sx):sx + sw]
    if it.get("flip_h"):
        a = a[:, ::-1]
    if it.get("flip_v"):
        a = a[::-1]
    x0, y0, x1, y1 = [int(v) for v in it["dst"]]
    if (x1 - x0, y1 - y0) != (a.shape[1], a.shape[0]) and a.size:
        a = np.asarray(Image.fromarray(a).resize((max(1, x1 - x0), max(1, y1 - y0)), Image.NEAREST))
    return a


def is_ground_item(it: dict) -> bool:
    if it.get("actor") or it.get("ui") or it.get("layer"):
        return False
    if float(it.get("alpha", 1.0)) < 0.5:
        return False
    z = int(it.get("z", 0))
    if z <= -12 or z >= 30:
        return False
    nm = it["name"].lower().replace("_", "")
    if any(w in nm for w in SKIP_WORDS) or re.search(r"/shaft\d+$", nm) or re.search(r"s\d+_shaft\d", str(it.get("tex", ""))):  # light shafts (a root shaft is ground)
        return False
    if "poly" in it:
        return float(it["color"][3]) >= 0.5
    return "tex" in it


class Canvas:
    def __init__(self, x0: int, y0: int, x1: int, y1: int) -> None:
        self.x0, self.y0 = x0, y0
        self.w, self.h = x1 - x0, y1 - y0
        self.mask = np.zeros((self.h, self.w), dtype=bool)
        self.rgb = np.zeros((self.h, self.w, 4), dtype=np.uint8)

    def paste(self, a: np.ndarray, X: int, Y: int, own: np.ndarray | None = None) -> None:
        h, w = a.shape[:2]
        cx0, cy0 = max(0, X - self.x0), max(0, Y - self.y0)
        cx1, cy1 = min(self.w, X - self.x0 + w), min(self.h, Y - self.y0 + h)
        if cx1 <= cx0 or cy1 <= cy0:
            return
        sub = a[cy0 - (Y - self.y0):cy1 - (Y - self.y0), cx0 - (X - self.x0):cx1 - (X - self.x0)]
        op = sub[..., 3] > 127
        self.mask[cy0:cy1, cx0:cx1] |= op
        region = self.rgb[cy0:cy1, cx0:cx1]
        region[op] = sub[op]
        if own is not None:
            own[cy0:cy1, cx0:cx1] |= op

    def poly(self, pts: list, color: list) -> np.ndarray:
        im = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(im).polygon([(x - self.x0, y - self.y0) for x, y in pts], fill=255)
        m = np.asarray(im) > 0
        self.mask |= m
        self.rgb[m] = [int(color[0] * 255), int(color[1] * 255), int(color[2] * 255), 255]
        return m

    def at(self, x: int, y: int) -> bool:
        xi, yi = x - self.x0, y - self.y0
        return 0 <= xi < self.w and 0 <= yi < self.h and bool(self.mask[yi, xi])

    def col(self, x: int, ya: int, yb: int) -> np.ndarray:
        xi = x - self.x0
        out = np.zeros(yb - ya, dtype=bool)
        if not (0 <= xi < self.w):
            return out
        a, b = max(ya - self.y0, 0), min(yb - self.y0, self.h)
        if b > a:
            out[a - (ya - self.y0):b - (ya - self.y0)] = self.mask[a:b, xi]
        return out


def rect_of(c: dict) -> tuple[int, int, int, int]:
    xs = [p[0] for p in c["pts"]]
    ys = [p[1] for p in c["pts"]]
    return int(min(xs)), int(min(ys)), int(max(xs)), int(max(ys))


def runs(flags: list[bool]) -> list[tuple[int, int]]:
    out, s = [], None
    for i, f in enumerate(flags + [False]):
        if f and s is None:
            s = i
        elif not f and s is not None:
            out.append((s, i))
            s = None
    return out


class Report:
    def __init__(self) -> None:
        self.rows: list[dict] = []

    def add(self, room: str, check: str, level: str, what: str, detail: str, box: tuple | None = None) -> None:
        self.rows.append({"room": room, "check": check, "level": level, "what": what, "detail": detail, "box": box})


def support_top(tops: list[tuple[int, int, int, bool]], xa: int, xb: int, base: int) -> int | None:
    """The highest collider top under columns xa..xb at or below base - 12 (the support a thing standing there would rest on)."""
    cands = [t for (a, b, t, _ow) in tops if a <= xb and b >= xa and t >= base - 12]
    return min(cands) if cands else None


def compose(d: Path) -> dict:
    """A room dump composed: its extent, judged colliders, the drawn canvas, plates and props (contact_check and collide_from_art snap)."""
    data = json.loads((d / "dump.json").read_text(encoding="utf-8"))
    room = data["room"]
    rid = str(room["id"])
    rx0, rx1 = int(room["x0"]), int(room["x1"])
    vx0, vx1 = rx0, rx1  # the room's own extent (the camera's), before the bound walls tighten it
    seen: set = set()
    cols = []
    for c in data["colliders"]:  # a streamed chunk comes back as new nodes: one collider per shape and place
        k = (json.dumps(c["pts"]), bool(c.get("one_way")))
        if k not in seen:
            seen.add(k)
            cols.append(c)
    seen = set()
    items = []
    for it in data["items"]:
        if not is_ground_item(it):
            continue
        k = json.dumps([it.get("tex"), it.get("src"), it.get("dst"), it.get("poly")])
        if k not in seen:
            seen.add(k)
            items.append(it)
    # the walkable extent: between the bound walls (a collider reaching above y -100, taller than wide) when the room has them
    bl = [rect_of(c) for c in cols if rect_of(c)[1] <= -100 and (rect_of(c)[3] - rect_of(c)[1]) > (rect_of(c)[2] - rect_of(c)[0])]
    lefts = [r[2] for r in bl if r[2] <= (rx0 + rx1) / 2]
    rights = [r[0] for r in bl if r[0] >= (rx0 + rx1) / 2]
    if lefts:
        rx0 = max(lefts)
    if rights:
        rx1 = min(rights)
    fy = int(room["floor_y"])
    # the judged colliders: not a bound (reaching above y -100) and not a side wall outside the room
    judged = []
    for c in cols:
        x0, y0, x1, y1 = rect_of(c)
        if y0 <= -100 or x1 <= rx0 or x0 >= rx1 or y0 >= fy + 60:
            continue  # a bound, a side wall outside the room, a catch floor deep under a pit
        judged.append((c, (x0, y0, x1, y1)))
    tops = [(max(r[0], rx0), min(r[2], rx1), r[1], bool(c.get("one_way"))) for c, r in judged]
    ys = [r[1] for _c, r in judged] + [int(it["dst"][1]) for it in items if "dst" in it]
    cy0 = int(min(ys + [0])) - PAD
    cy1 = int(max([r[1] for _c, r in judged] + [int(room["floor_y"])])) + 160
    cv = Canvas(rx0 - PAD, cy0, rx1 + PAD, cy1)
    plates: list[tuple[dict, np.ndarray]] = []
    props: list[tuple[dict, np.ndarray]] = []
    for it in sorted(items, key=lambda i: int(i.get("z", 0))):
        if "poly" in it:
            cv.poly(it["poly"], it["color"])
            continue
        a = item_rgba(it)
        if a is None or a.size == 0:
            continue
        own = np.zeros_like(cv.mask)
        if re.search(r"pit", (it["name"].rsplit("/", 1)[-1] + "/" + str(it.get("tex", "")).rsplit("/", 1)[-1]).lower()):
            cv.paste(a, int(it["dst"][0]), int(it["dst"][1]), own)
            cv.mask &= ~own  # a pit drawn over the floor (the Forest's r30_pit.png): a hole, not ground (L's note)
            continue
        cv.paste(a, int(it["dst"][0]), int(it["dst"][1]), own)
        w = int(it["dst"][2]) - int(it["dst"][0])
        (props if w < PROP_MAX_W else plates).append((it, own))

    return {"vx0": vx0, "vx1": vx1, "rid": rid, "rx0": rx0, "rx1": rx1, "fy": fy, "cols": cols, "judged": judged, "tops": tops, "cv": cv, "plates": plates, "props": props}


def edge_at(cv: Canvas, x: int, y0: int) -> bool:
    """A drawn walking surface at column x near height y0: opaque in rows y0-3..y0+2 with air 4 px above it."""
    colm = cv.col(x, y0 - 8, y0 + 4)
    for k in range(5, 11):
        if colm[k] and not colm[k - 4]:
            return True
    return False


def drawn_reach(cv: Canvas, x0: int, x1: int, y0: int, lo: int, hi: int) -> tuple[int, int]:
    """How far a drawn surface at y0 runs past a collider's ends (x0 left, x1 right), gaps <= 2 px bridged: (left px, right px)."""
    out = []
    for rng in (range(x0 - 1, max(lo - 1, x0 - 400), -1), range(x1, min(hi, x1 + 400))):
        n_over, miss = 0, 0
        for x in rng:
            if edge_at(cv, x, y0):
                n_over += 1 + miss
                miss = 0
            else:
                miss += 1
                if miss > 2:
                    break
        out.append(n_over)
    return out[0], out[1]


def check_room(d: Path, rep: Report, allow: dict) -> None:
    C = compose(d)
    rid, rx0, rx1, fy, cols, judged, tops, cv, plates, props = (C[k] for k in ("rid", "rx0", "rx1", "fy", "cols", "judged", "tops", "cv", "plates", "props"))
    al = allow.get(rid, {})

    def allowed(name: str) -> str:
        for k, why in al.items():
            if k in name:
                return why
        return ""

    def judge_base(check: str, name: str, own: np.ndarray) -> None:
        yy, xx = np.nonzero(own)
        if yy.size == 0:
            return
        bx0, bx1 = int(xx.min()), int(xx.max())
        h = int(yy.max() - yy.min() + 1)
        q0, q1 = bx0 + (bx1 - bx0) // 4, bx1 - (bx1 - bx0) // 4
        mid = own[:, q0:q1 + 1]
        rows = np.nonzero(mid.any(axis=1))[0]
        if rows.size == 0:
            return
        base = int(rows.max()) + cv.y0 + 1  # world y of the pixel edge under the lowest opaque row
        wx0, wx1 = q0 + cv.x0, q1 + cv.x0
        top = support_top(tops, wx0, wx1, base)
        box = (bx0 + cv.x0, int(yy.min()) + cv.y0, bx1 + cv.x0 + 1, base)
        if top is None:
            hang = True
            gap = 9999
        else:
            gap = top - base
            hang = gap > (HANG_TALL if h >= 64 else HANG)
        if hang:
            return
        if gap > FLOAT and check == "prop":
            by = base - cv.y0
            if 0 <= by < cv.h:
                under = cv.mask[by, q0:q1 + 1] & ~own[by, q0:q1 + 1]
                if under.mean() >= 0.5:  # it stands on something drawn (a stump, a pedestal, a step painted under it)
                    rep.add(rid, check, "PASS", name, f"on a drawn base {gap} px above the collider")
                    return
        if gap > FLOAT:
            why = allowed(name)
            if why:
                rep.add(rid, check, "ALLOW", name, f"floats {gap} px ({why})", box)
            else:
                rep.add(rid, check, "FAIL", name, f"base y {base} floats {gap} px above the collider top {top} (x {wx0}-{wx1})", box)
        else:
            rep.add(rid, check, "PASS", name, f"{gap:+d} px")

    for it, own in props:
        judge_base("prop", it["name"], own)
    # painted islands of the plates (the play layer): not connected to the island that carries the walk line
    for it, own in plates:
        lab, n = ndimage.label(own, structure=np.ones((3, 3), dtype=int))
        if n == 0:
            continue
        ground_ids: set[int] = set()
        for (a, b, t, _ow) in tops:
            ya, yb = t - cv.y0 - 2, t - cv.y0 + 4
            xa, xb = a - cv.x0, b - cv.x0
            if yb <= 0 or ya >= cv.h:
                continue
            ground_ids |= set(np.unique(lab[max(0, ya):min(cv.h, yb), max(0, xa):min(cv.w, xb + 1)]).tolist())
        ground_ids.discard(0)
        objs = ndimage.find_objects(lab)
        for i, sl in enumerate(objs, start=1):
            if sl is None or i in ground_ids:
                continue
            hh = sl[0].stop - sl[0].start
            area = int((lab[sl] == i).sum())
            if hh < 12 or area < 60:
                continue
            m = np.zeros_like(own)
            m[sl] = lab[sl] == i
            judge_base("painted", f'{it["name"]}#island@{sl[1].start + cv.x0},{sl[0].stop + cv.y0}', m)
    # Run 35 M item 5 (the class playtest: "an invisible wall on the left of the boss arena confused a player"): a BOUND wall (the room's own left / right edge: a
    # collider reaching above y -100, taller than wide) is a wall he walks into. Its face must have art over it: the 24 px strip next to the face (judged only when the face stands INSIDE the camera view, not at its limit), from 120 px above
    # the floor down to the floor, must be >= 30 % drawn (the play layer, a prop, a trunk), else you bump into open air.
    for c in cols:
        bx0, by0, bx1, by1 = rect_of(c)
        if not (by0 <= -100 and (by1 - by0) > (bx1 - bx0)):
            continue
        left_side = bx1 <= (rx0 + rx1) / 2 + 1 or bx1 <= rx0 + 2
        face = bx1 if left_side else bx0
        if (left_side and abs(face - rx0) > 3) or (not left_side and abs(face - rx1) > 3):
            continue  # not the room's own edge
        if face <= C["vx0"] + 2 or face >= C["vx1"] - 2:
            continue  # the wall stands at (or beyond) the camera's own limit: the screen edge hides it, there is nothing to bump into on screen
        sa, sb = (face, face + 24) if left_side else (face - 24, face)
        ya, yb = max(fy - 120, cv.y0), min(fy, cv.y0 + cv.h)
        sub = cv.mask[ya - cv.y0:yb - cv.y0, max(sa, cv.x0) - cv.x0:min(sb, cv.x0 + cv.w) - cv.x0]
        if sub.size:
            nm = c["name"]
            why = allowed(nm)
            if sub.mean() < 0.3:
                rep.add(rid, "invisible", "ALLOW" if why else "FAIL", nm, f"the room's {'left' if left_side else 'right'} edge wall at x {face}: only {sub.mean() * 100:.0f} % of the 24 px beside it (y {ya}-{yb}) is drawn{' (' + why + ')' if why else ''}", (sa, ya, sb, yb))
    # invisible floors / walls, the walk line, cut platforms
    for c, (x0, y0, x1, y1) in judged:
        name = c["name"]
        why = allowed(name)
        a, b = max(x0, rx0), min(x1, rx1)
        if b - a < 2:
            continue
        n_before = sum(1 for r in rep.rows if r["room"] == rid and r["level"] != "PASS")
        no_ground = [not cv.col(x, y0 - 3, y0 + 4).any() for x in range(a, b)]
        for s, e in runs(no_ground):
            if e - s > INVIS_RUN:
                lvl = "ALLOW" if why else "FAIL"
                rep.add(rid, "invisible", lvl, name, f"top y {y0}: nothing drawn over x {a + s}-{a + e} ({e - s} px){' (' + why + ')' if why else ''}", (a + s, y0 - 6, a + e, y0 + 6))
        hgt = y1 - y0
        if not c.get("one_way") and hgt >= 12 and (x1 - x0) < (rx1 - rx0) * 0.8 and x0 >= rx0 - 4 and x1 <= rx1 + 4:
            ya, yb = max(y0, cv.y0), min(y1, cv.y0 + cv.h)
            sub = cv.mask[ya - cv.y0:yb - cv.y0, a - cv.x0:b - cv.x0]
            if sub.size and hgt > (x1 - x0) * 0.5 and sub.mean() < 0.3:
                lvl = "ALLOW" if why else "FAIL"
                rep.add(rid, "invisible", lvl, name, f"a solid {x1 - x0}x{hgt} at x {x0}, y {y0}: only {sub.mean() * 100:.0f} % drawn", (x0, y0, x1, y1))
        # the drawn surface per column: the first opaque row from 16 px above the top down to 16 px below it
        off = []
        for x in range(a, b):
            colm = cv.col(x, y0 - 16, y0 + 17)
            nz = np.nonzero(colm)[0]
            if not nz.size or colm[0]:
                off.append(None)  # nothing drawn (the invisible check) or something standing there reaches 16 px up (a trunk, a wall)
                continue
            o = int(nz[0])
            off.append(o - 16 if (o >= 16 or colm[o:17].all()) else None)  # above it: only a solid band down to the top is a surface
        for sign, word in ((1, "below"), (-1, "above")):
            bad = [o is not None and sign * o >= WALK_OFF and (sign < 0 or o < 16) for o in off]
            for s, e in runs(bad):
                if e - s >= WALK_RUN:
                    seg = [abs(o) for o in off[s:e] if o is not None]
                    med = int(np.median(seg)) if seg else 0
                    lvl = "ALLOW" if why else "FAIL"
                    rep.add(rid, "walkline", lvl, name, f"top y {y0}, x {a + s}-{a + e}: the drawn surface is {med} px {word} it{' (' + why + ')' if why else ''}", (a + s, y0 - 10, a + e, y0 + 10))
        # cut: a drawn top edge at this height running on past each end
        reach = drawn_reach(cv, x0, x1, y0, rx0, rx1)
        for side, n_over in (("left", reach[0]), ("right", reach[1])):
            if n_over > CUT:
                # another collider continuing at this height is not a cut
                cont = any(t2 is not c and abs(r2[1] - y0) <= 3 and (r2[0] <= x0 - 1 <= r2[2] if side == "left" else r2[0] <= x1 + 1 <= r2[2]) for t2, r2 in judged)
                if cont:
                    continue
                lvl = "ALLOW" if why else "FAIL"
                ex = (x0 - n_over, x0) if side == "left" else (x1, x1 + n_over)
                rep.add(rid, "cut", lvl, name, f"top y {y0}: the drawing runs {n_over} px past its {side} end (x {ex[0]}-{ex[1]}){' (' + why + ')' if why else ''}", (ex[0], y0 - 8, ex[1], y0 + 8))
        if sum(1 for r in rep.rows if r["room"] == rid and r["level"] != "PASS") == n_before:
            rep.add(rid, "collider", "PASS", name, f"top y {y0}, x {a}-{b}")
    overlay(d, cv, cols, [r for r in rep.rows if r["room"] == rid and r["level"] in ("FAIL", "ALLOW")])


def overlay(d: Path, cv: Canvas, cols: list[dict], bad: list[dict]) -> None:
    im = Image.new("RGBA", (cv.w, cv.h), (40, 0, 40, 255))
    im.alpha_composite(Image.fromarray(cv.rgb))
    dr = ImageDraw.Draw(im)
    for c in cols:
        pts = [(x - cv.x0, y - cv.y0) for x, y in c["pts"]]
        if len(pts) >= 2:
            dr.line(pts + ([pts[0]] if len(pts) > 2 else []), fill=(0, 255, 255, 255) if c.get("one_way") else (255, 40, 40, 255), width=1)
    for r in bad:
        if r.get("box"):
            x0, y0, x1, y1 = r["box"]
            dr.rectangle([x0 - cv.x0 - 2, y0 - cv.y0 - 2, x1 - cv.x0 + 2, y1 - cv.y0 + 2], outline=(255, 0, 255, 255) if r["level"] == "FAIL" else (255, 200, 0, 255))
    im.convert("RGB").save(d / "overlay.png")
    (d / "overlay.json").write_text(json.dumps({"x0": cv.x0, "y0": cv.y0}), encoding="utf-8")


def allow_after(rep: Report, rid: str, al: dict) -> None:
    """Allow-list keys of the form "<check>:<x>" or "<check>:<x>@<y>" (e.g. "walkline:2440", "cut:2254@29"): a FAIL of that check whose
    x range (the "x A-B" in its detail) contains x (and whose top is y, when given) becomes ALLOW. Node names (@StaticBody2D@115) change
    every run; places do not."""
    for r in rep.rows:
        if r["room"] != rid or r["level"] != "FAIL":
            continue
        m = re.search(r"x (-?\d+)-(-?\d+)", r["detail"])
        ty = re.search(r"top y (-?\d+)", r["detail"])
        for k, why in al.items():
            km = re.fullmatch(r"(\w+):(-?\d+)(?:@(-?\d+))?", k)
            if not km or km.group(1) != r["check"] or not m:
                continue
            x = int(km.group(2))
            if int(m.group(1)) - 4 <= x <= int(m.group(2)) + 4 and (km.group(3) is None or (ty and int(ty.group(1)) == int(km.group(3)))):
                r["level"] = "ALLOW"
                r["detail"] += f" ({why})"
                break


def run_dump(out: Path, rooms: list[str]) -> int:
    env = dict(os.environ)
    env.setdefault("CALAMITY_RUN_DIR", "r32")
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "600", "--", "--headless", "--path", str(ROOT),
           "res://tools/r32/contact_dump.tscn", "--", f"--out={out.as_posix()}", f"--rooms={','.join(rooms)}"]
    r = subprocess.run(cmd, cwd=str(ROOT), env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in ln or ln.startswith("R32 DUMP")]
    for ln in errs:
        print("  " + ln)
    done = any(ln.startswith("R32 DUMP DONE") for ln in errs)
    return 0 if done else (r.returncode or 1)  # Godot's exit code after quit() is not reliable on Windows; the DONE line is


def main(argv: list[str]) -> int:
    js = next((a[7:] for a in argv if a.startswith("--json=")), "")
    rooms = next((a[8:].split(",") for a in argv if a.startswith("--rooms=")), ROOMS)
    outa = next((a[6:] for a in argv if a.startswith("--out=")), "")
    args = [a for a in argv if not a.startswith("--")]
    if not args or args[0] not in ("run", "check", "crop"):
        print(__doc__)
        return 2
    if args[0] == "run":
        out = Path(outa) if outa else ROOT / "proofs" / "r32" / "p" / "contact" / time.strftime("%H%M%S")
        out.mkdir(parents=True, exist_ok=True)
        rc = run_dump(out, rooms)
        if rc != 0:
            print(f"R32 CONTACT: the dump failed (exit {rc})")
    elif args[0] == "crop":  # crop <dump dir> <room> <x0> <y0> <x1> <y1> <png>: a world-px window of a room's overlay, x2
        dd = Path(args[1]) / args[2]
        o = json.loads((dd / "overlay.json").read_text(encoding="utf-8"))
        x0, y0, x1, y1 = [int(v) for v in args[3:7]]
        im = Image.open(dd / "overlay.png").crop((x0 - o["x0"], y0 - o["y0"], x1 - o["x0"], y1 - o["y0"]))
        im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(args[7])
        return 0
    else:
        out = Path(args[1])
    allow = json.loads(ALLOW.read_text(encoding="utf-8")) if ALLOW.exists() else {}
    rep = Report()
    for rid in rooms:
        d = out / rid
        if not (d / "dump.json").exists():
            rep.add(rid, "dump", "FAIL", rid, "no dump.json (the room did not load)")
            continue
        check_room(d, rep, allow)
        allow_after(rep, rid, allow.get(rid, {}))
    nf = 0
    for rid in rooms:
        rr = [r for r in rep.rows if r["room"] == rid]
        f = [r for r in rr if r["level"] == "FAIL"]
        for r in rr:
            if r["level"] in ("FAIL", "ALLOW"):
                print(f'  {r["level"]:5} {rid:9} {r["check"]:9} {r["what"][-60:]}: {r["detail"]}')
        n_ok = sum(1 for r in rr if r["level"] == "PASS")
        print(f'R32 CONTACT {rid}: {"FAIL" if f else "PASS"} ({len(f)} fail, {n_ok} pass, {sum(1 for r in rr if r["level"] == "ALLOW")} allowed)')
        nf += len(f)
    print(f"R32 CONTACT TOTAL: {nf} FAIL over {len(rooms)} rooms ({out})")
    if js:
        Path(js).write_text(json.dumps(rep.rows, indent=1), encoding="utf-8")
    return 1 if nf else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
