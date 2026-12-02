#!/usr/bin/env python3
"""Run 25 lane C (C1): the props checker. Reads art/arenas/trials/<id>/props.json (written by tools/r22/c_rooms.py through tools/r25/c_props.py)
with data/trials.json and the room's pictures, and checks the placement rules:

  grounded   every standing item's lowest row is ON its surface: no gap over 1 px, sunk no more than 3 px; the surface is real (the floor away
             from a gap, or a ledge of data/trials.json whose span holds the item's foot); a hanging item's top is on its hanger
  overlap    no two items' rects meet unless one declares `on` the other (a statue on its plinth); a prop under a ledge's drawing fails here
  repeat     the same piece (a flip is the same piece) never twice within 320 px (one screen) in one layer
  density    <= 6 props on any screen (every camera position, every layer, through the plates' parallax)
  lane       no prop's pixels in the fighters' lane (the floor to 96 px above it) brighter than the calm band allows: the p90 luminance of its
             opaque lane pixels (a light's own flame box excluded: lane L lights it) <= LANE_P90

    python tools/r25/c_props_check.py [room|all] [--json] [--r24]      exit 0 = every room PASS (--r24: the Run 24 rooms, the before)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TRIALS = ROOT / "art" / "arenas" / "trials"
ROOMS = ["yard", "gallery", "cistern", "loft", "chapel", "processional"]
GAP_MAX = 1
SINK_MAX = 3
REPEAT_PX = 320
PER_SCREEN = 6
LANE_H = 96
LANE_P90 = 0.36  # the calm band's ceiling for a prop in the lane: the hero's own body p90 (0.307, assets/approved/hero_pl/idle.png) + 0.05,
# so nothing standing behind him in the lane outshines him (the calm bands themselves read p90 0.13-0.16 indoors; Run 24's altar was 0.455)


def room_data(rid: str) -> dict:
    for r in json.loads((ROOT / "data" / "trials.json").read_text(encoding="utf-8"))["rooms"]:
        if r["id"] == rid:
            return r
    raise KeyError(rid)


def lum(rgb: np.ndarray) -> np.ndarray:
    return (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0


def meets(a: list[int], b: list[int]) -> bool:
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


FREE_LEDGES = ("ledge:ledge", "ledge:slab", "ledge:beam")  # a free-standing ledge (the tribunes and balconies are corbelled into their wall)
GOLD_MIN = 6  # tools/r26/detect.py's cluster size


def gold_band_mask(a: np.ndarray) -> np.ndarray:
    """tools/r26/detect.py's gold: hue 30-60 deg, saturation >= 0.35, value >= 0.60 (an opaque pixel)."""
    rgb = a[..., :3].astype(np.float32) / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.where(mx - mn == 0, 1e-6, mx - mn)
    r_, g_, b_ = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(mx == r_, ((g_ - b_) / d) % 6, np.where(mx == g_, (b_ - r_) / d + 2, (r_ - g_) / d + 4)) * 60.0
    sat = np.where(mx == 0, 0, (mx - mn) / np.where(mx == 0, 1, mx))
    return (hue >= 30) & (hue <= 60) & (sat >= 0.35) & (mx >= 0.6) & (mx - mn > 0) & (a[..., 3] > 0)


def strict(rid: str, suffix: str, items: list, fy: int) -> list:
    """Run 26: (1) a free-standing ledge (a slab, a beam, a broken ledge) must stand on a pier ("ledge:pier" under it, reaching the floor) or
    hang from rods ("ledge:rods" over it): GG's frames, "a ledge that reads as floating rubble"; (2) a fallen column rests on rubble, not on
    blocks ("column support" pieces as stilts: the judge, "boxes or stilts"): its support must span >= 60 % of its width; (3) no gold-band
    cluster in the play picture outside the manifest's light items (the r25final Gallery's unlisted candle flames, 18 detector hits)."""
    out = []
    for e in items:  # (4) a standing piece's drawn feet on the walk line (the judge, Yard take 1: the braziers' feet ~9 px over it)
        if "src" not in e or e["surface"]["kind"] != "floor":
            continue
        im = Image.open(ROOT / e["src"]).convert("RGBA")
        if "src_rows" in e:
            im = im.crop((0, 0, im.width, int(e["src_rows"])))
        a = np.asarray(im)[..., 3] > 0
        ws = a.sum(axis=1)
        foot = int(np.nonzero(ws >= 0.4 * ws.max())[0][-1])
        fyy = e["rect"][1] + foot
        if not (fy <= fyy <= fy + 3):
            out.append(f"strict: {e['id']} ({e['piece']}) draws its feet on row {fyy}, the walk line is {fy}..{fy + 3} (it floats)")
    rw_ = int(room_data(rid)["width"])
    plates = json.loads((TRIALS / rid / f"props{suffix}.json").read_text(encoding="utf-8")).get("plates", {})

    def shift(layer: str, L: int) -> float:  # screen x of plate pixel 0, camera left edge L
        if layer == "play":
            return -L
        pw = float(plates.get(layer, rw_))
        return -L * (pw - 640.0) / max(1.0, rw_ - 640.0)

    backs = [e for e in items if e["rule"] == "bell" or (e["rule"] == "window" and not e["piece"].startswith("code:light_shaft"))]  # (a shaft is light)
    for e in items:  # (5) the Build 1 critic: a hanging rod drawn through a bell at every stop (the bells are on the plate behind it)
        if e["piece"] not in ("ledge:pier", "ledge:rods"):
            continue
        x, y, w, h = e["rect"]
        for b in backs:
            bx, byy, bw, bh = b["rect"]
            rows = min(y + h, byy + bh) - max(y, byy)
            if rows <= 0 or (b["rule"] == "window" and rows <= 16):  # a support may pass in front of a window's sill, never through a bell
                continue
            hit = [L for L in range(0, max(1, rw_ - 640) + 1, 4) if x + shift(e["layer"], L) < bx + shift(b["layer"], L) + bw and bx + shift(b["layer"], L) < x + shift(e["layer"], L) + w]
            if hit:
                out.append(f"strict: {e['id']} ({e['piece']}) crosses {b['id']} ({b['rule']}) at camera x {hit[0]}..{hit[-1]}")
                break
    piers = [e for e in items if e["piece"] in ("ledge:pier", "ledge:rods")]
    for e in items:
        if e["piece"] not in FREE_LEDGES:
            continue
        x, y, w, h = e["rect"]
        held = [p for p in piers if x <= p["rect"][0] and p["rect"][0] + p["rect"][2] <= x + w + 6]
        if not held:
            out.append(f"strict: {e['id']} ({e['piece']}) floats: no pier under it and no rods over it")
    for e in items:
        if e["piece"] == "ledge:column" and e.get("support_w", 0) < 0.6 * e["rect"][2]:
            out.append(f"strict: {e['id']} (a fallen column) rests on {e.get('support_w', 0)} px of support, < 60 % of its {e['rect'][2]} px (stilts)")
    pp = TRIALS / rid / f"play{suffix}.png"
    if not pp.exists():
        pp = TRIALS / rid / "play.png"
    a = np.asarray(Image.open(pp).convert("RGBA"))
    m = gold_band_mask(a)
    for e in items:
        if e.get("class") == "light" or "light" in e:
            x, y, w, h = e["rect"]
            m[max(0, y - 2):y + h + 2, max(0, x - 2):x + w + 2] = False
    n = int(m.sum())
    if n >= GOLD_MIN:
        ys, xs = np.nonzero(m)
        out.append(f"strict: {n} gold-band px in the play picture outside its light items (first at {int(xs[0])},{int(ys[0])}): gold means parry only")
    return out


def check(rid: str, suffix: str = "") -> dict:
    """suffix "_r24": the Run 24 pictures and their manifest (props_r24.json), the before numbers."""
    mp = TRIALS / rid / f"props{suffix}.json"
    fails: list[str] = []
    if not mp.exists():
        return {"room": rid, "pass": False, "fails": ["no props.json"], "counts": {}}
    m = json.loads(mp.read_text(encoding="utf-8"))
    r = room_data(rid)
    fy, rw = int(r["floor_y"]), int(r["width"])
    gaps = [(int(g[0]), int(g[1])) for g in r.get("gaps", [])]
    plats = [(int(p[0]), int(p[1]), int(p[2])) for p in r.get("platforms", [])]
    items = m["items"]
    byid = {e["id"]: e for e in items}
    # ---- grounded
    for e in items:
        s = e["surface"]
        x, y, w, h = e["rect"]
        k = s["kind"]
        if k in ("floor", "platform", "plinth"):
            gap = s["y"] - (y + h)
            if gap > GAP_MAX or -gap > SINK_MAX:
                fails.append(f"grounded: {e['id']} ({e['piece']}) bottom {y + h} vs surface {s['y']} (gap {gap})")
            if k == "floor":
                if e["layer"] == "play" and s["y"] != fy:
                    fails.append(f"grounded: {e['id']} says floor at {s['y']}, the floor is {fy}")
                for gx0, gx1 in gaps:
                    if e["layer"] == "play" and x < gx1 and gx0 < x + w:
                        fails.append(f"grounded: {e['id']} stands over the gap {gx0}..{gx1}")
            elif k == "platform":
                ok = any(py == s["y"] and px <= x + 2 and x + w - 2 <= px + pw for px, py, pw in plats)
                if not ok:
                    fails.append(f"grounded: {e['id']} is on no ledge of the data at y {s['y']} spanning {x}..{x + w}")
            elif k == "plinth":
                if e.get("on") not in byid:
                    fails.append(f"grounded: {e['id']} on a plinth that is not in the manifest")
        elif k == "deck":  # painted on the floor's own top face (the loft's deck strips): inside the floor band, under the walk line
            if y < fy - GAP_MAX or y + h > fy + 48:
                fails.append(f"grounded: {e['id']} is not on the deck's face ({y}..{y + h})")
        elif k in ("ceiling", "beam", "chain"):
            if abs(s["y"] - y) > GAP_MAX:
                fails.append(f"grounded: {e['id']} hangs {y - s['y']} px off its {k}")
        elif k == "wall":
            pass  # a window / bay is part of its wall plate
        else:
            fails.append(f"grounded: {e['id']} has an unknown surface {k}")
    # ---- a fallen column (a ledge that is a lying object, not a wall ledge) rests on the walk line (GG 15 Nov: they floated on the wall band)
    for e in items:
        if e["piece"] == "ledge:column" and e["rect"][1] + e["rect"][3] < fy - GAP_MAX:
            fails.append(f"grounded: {e['id']} (a fallen column) hangs {fy - (e['rect'][1] + e['rect'][3])} px over the floor")
    # ---- Run 26 (strict: the R26 ROOM POLISH takes, or --strict): the kinds GG's frames and the blind judge found that the Run 25 rules passed
    if suffix == "_r26" or "--strict" in sys.argv:
        fails += strict(rid, suffix, items, fy)
    # ---- overlap
    for i, a in enumerate(items):
        for b in items[i + 1:]:
            if a["layer"] != b["layer"] or a["class"] == "structure" and b["class"] == "structure":
                continue
            if a.get("on") == b["id"] or b.get("on") == a["id"]:
                continue
            if a["rule"] == "window" or b["rule"] == "window":
                continue  # the wall plate's own glass
            if meets(a["rect"], b["rect"]):
                fails.append(f"overlap: {a['id']} ({a['piece']}) meets {b['id']} ({b['piece']})")
    # ---- repeat
    props = [e for e in items if e["class"] in ("prop", "light")]
    for i, a in enumerate(props):
        for b in props[i + 1:]:
            if a["layer"] == b["layer"] and a["piece"] == b["piece"]:
                if a.get("pair") == b["id"] and b.get("pair") == a["id"] and a.get("mirrored", False) != b.get("mirrored", False):
                    continue  # Run 26: a declared mirrored pair flanking one thing (the Yard's gate braziers) is one idea, not a repeat
                d = abs((a["rect"][0] + a["rect"][2] / 2) - (b["rect"][0] + b["rect"][2] / 2))
                if d < REPEAT_PX:
                    fails.append(f"repeat: {a['piece']} twice {d:.0f} px apart ({a['id']}, {b['id']})")
    # ---- density (every camera left edge, every layer through its parallax)
    worst = (0, 0)
    span = max(1, rw - 640)
    for L in range(0, rw - 640 + 1, 4):
        n = 0
        for e in props:
            pw = int(m["plates"].get(e["layer"], rw)) if e["layer"] != "play" else rw
            shift = 0.0 if e["layer"] == "play" else L * (1.0 - (pw - 640) / span)
            x0 = e["rect"][0] + shift
            x1 = x0 + e["rect"][2]
            if x1 > L + 8 and x0 < L + 640 - 8:  # (an item showing under 8 px at the edge does not count)
                n += 1
        if n > worst[0]:
            worst = (n, L)
    if worst[0] > PER_SCREEN:
        fails.append(f"density: {worst[0]} props on the screen at camera x {worst[1]} (cap {PER_SCREEN})")
    # ---- lane brightness (play and mid props; the far plate is the calm band itself)
    lane: dict[str, float] = {}
    pics: dict[str, np.ndarray] = {}
    for e in props:
        lay = e["layer"]
        if lay == "far":
            continue
        if lay not in pics:
            pp = TRIALS / rid / f"{lay}{suffix}.png"
        if suffix == "_r26" and not pp.exists():  # a polished take writes only the layers it changed
            pp = TRIALS / rid / f"{lay}.png"
        pics[lay] = np.asarray(Image.open(pp).convert("RGBA")).astype(int)
        a = pics[lay]
        x, y, w, h = e["rect"]
        y0, y1 = max(y, fy - LANE_H), min(y + h, fy)
        if y1 <= y0:
            continue
        crop = a[y0:y1, max(0, x):x + w]
        op = crop[..., 3] > 0
        if "light" in e:
            bx, by, bw, bh = e["light"]["box"]
            yy, xx = np.mgrid[y0:y1, max(0, x):x + w]
            op &= ~((xx >= bx - 2) & (xx < bx + bw + 2) & (yy >= by - 2) & (yy < by + bh + 2))
        if op.sum() < 8:
            continue
        p90 = float(np.percentile(lum(crop[..., :3])[op], 90))
        lane[e["id"]] = round(p90, 3)
        if p90 > LANE_P90:
            fails.append(f"lane: {e['id']} ({e['piece']}) p90 luminance {p90:.3f} in the fighters' lane > {LANE_P90}")
    counts = {"items": len(items), "props": len(props), "lights": sum(1 for e in items if "light" in e), "worst_screen": worst[0],
              "lane_p90_max": max(lane.values()) if lane else 0.0}
    return {"room": rid, "pass": not fails, "fails": fails, "counts": counts, "lane": lane, "suffix": suffix}


def main() -> int:
    which = [a for a in sys.argv[1:] if not a.startswith("--")]
    rooms = ROOMS if not which or which[0] == "all" else which
    def suf(r: str) -> str:
        if "--r24" in sys.argv:
            return "_r24"
        if "--r26" in sys.argv and (TRIALS / r / "props_r26.json").exists():  # Run 26: the polished take where a room has one
            return "_r26"
        return ""
    res = [check(r, suf(r)) for r in rooms]
    if "--json" in sys.argv:
        print(json.dumps(res, indent=1))
    else:
        for x in res:
            print(f"{x['room']:13s} {'PASS' if x['pass'] else 'FAIL'}  {x.get('suffix', '')}  {x['counts']}")
            for f in x["fails"]:
                print("    " + f)
    n = sum(1 for x in res if x["pass"])
    print(f"props check: {n}/{len(res)} PASS")
    return 0 if n == len(res) else 1


if __name__ == "__main__":
    sys.exit(main())
