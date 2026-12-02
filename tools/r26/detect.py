"""Run 26 (the lead): the defect detectors, run on one GG frames set (tools/r26/gg_frames.py). Each was seen red on a real Run 25 defect
(the build GG played, 15 Nov 15:18) and green on v3-r25-final / main; see proofs/r26/lead/detectors_red_green.md.

  python tools/r26/detect.py <frames dir> [--manifests=<repo root>] [--json=<out.json>]

Detectors (a hit = something GG would screenshot; 0 hits before any head):
  floating  a prop whose manifest rect bottom is above the floor (floor_y) and is not a hanging or wall-mounted piece (window, banner, bell,
            chandelier, lantern, lamp, a ledge piece built to stand off the wall); read from art/arenas/trials/<room>/props.json, not pixels,
            reported on every frame where the piece is on screen.
  box       a hard-edged box in the sky band: a straight vertical edge >= 14 px with a flat tone on both sides (a picture edge, not a drawn
            tower: a tower's side has texture or an outline) that turns a corner into a straight horizontal edge >= 14 px which ends inside the
            frame (the sky's gradient bands run edge to edge and are legal).
  gold      a cluster (>= 6 px) of gold-hued pixels (hue 30-60 deg, saturation >= 0.35, value >= 0.60: the palette's gold #ffc934 / #fff08a, the
            tan-gold #b08d57 / #cf9d68 GG saw on the Fall's tower window, the cream-gold between; ember peach < 30 deg is not gold) outside the whitelist: the HUD, the room-name bar, the reward card band during a moment, and the painted
            light sources in the manifest (a flame on its own candle, lantern or lamp). Gold means parry only.
  unchanged (with --ref=<GG's last frames> --claimed=<rooms>) a room we say was improved whose four stops changed < 8 % of their pixels.
The judge owns dotted light and orbs (a pixel test flags legal dither and Ichor).
"""
from __future__ import annotations

import argparse
import colorsys
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
STOP_NAMES = ("left", "middle", "right", "door")
SKY_ROOMS = {"yard", "processional", "street", "cliff"}  # the rooms with a sky band (indoor walls are brick boxes by design); Run 27: the street, the cliff (a still's manifest says "sky": true)
BRONZE_RULES = {"bell"}  # a bronze bell's warm rim is its metal, listed (the Loft, 15 Nov: 22 px on bell 2)
HANG_RULES = {"window", "banner", "bell", "chandelier", "lantern", "lamp", "rods", "wall"}  # wall: a piece hung on a wall (a portrait, a sword on a peg; Run 28 O)  # rods: the Loft beams' iron hangers (Run 26 C)
WALL_LEDGE_PIECES = {"ledge:ledge", "ledge:balcony", "ledge:tribune", "ledge:beam", "ledge:slab"}
LIGHT_RULES = {"lantern", "lamp", "candle_stand", "niche", "altar", "chandelier", "desk", "shrine", "brazier", "reward_altar"}
HUD_RECTS = [(0, 0, 170, 56), (170, 0, 640, 30)]  # the HUD box, the room-name bar
CARD_RECT = (100, 30, 540, 60)  # the reward / weapon card under the bar during a moment


def load_manifest(root: Path, room: str, polish: bool = False) -> dict | None:
    """The room's props manifest; frames taken with F2 WORLD > R26 ROOM POLISH on read props_r26.json (lane C's takes) when it exists."""
    d = root / "art" / "arenas" / "trials" / room
    if not d.exists():  # Run 27: the story spaces (art/arenas/home|street|cliff) and the stills (art/stills/<id>), same manifest format
        for alt in (root / "art" / "arenas" / room, root / "art" / "stills" / room):
            if alt.exists():
                d = alt
                break
    p = d / "props_r26.json" if polish and (d / "props_r26.json").exists() else d / "props.json"
    return json.loads(p.read_text()) if p.exists() else None


def plate_offset(m: dict, layer: str, cam_left: int) -> float:
    """Screen x of plate pixel 0 for the layer (play = 1:1 with the room)."""
    if layer == "play":
        return -cam_left
    pw = float(m.get("plates", {}).get(layer, m["room_w"]))
    rw = float(m["room_w"])
    if rw <= 640:
        return 0.0
    return -cam_left * (pw - 640.0) / (rw - 640.0)


def screen_rect(m: dict, it: dict, f: dict) -> tuple[int, int, int, int]:
    x, y, w, h = it["rect"]
    ox = plate_offset(m, it.get("layer", "play"), f["cam_left"])
    return (int(round(x + ox)), int(y - f["cam_top"]), int(w), int(h))


def on_screen(r: tuple[int, int, int, int]) -> bool:
    x, y, w, h = r
    return x + w > 0 and x < 640 and y + h > 0 and y < 360


# ---- floating -------------------------------------------------------------------------------------------------------------------------
def floating(m: dict, f: dict) -> list[dict]:
    hits = []
    fy = int(m["floor_y"])
    for it in m.get("items", []):
        rule = it.get("rule", "")
        piece = it.get("piece", "")
        if rule in HANG_RULES or piece in WALL_LEDGE_PIECES:
            continue
        x, y, w, h = it["rect"]
        # Run 28 (W's town): a piece that stands on the floor band's BACK edge (a house front) measures to the manifest's back_y (+-1)
        base = int(m["back_y"]) if it.get("stands") == "back" and "back_y" in m else fy
        gap = base - (y + h)
        if abs(gap) > 1 if it.get("stands") == "back" else gap > 1:
            r = screen_rect(m, it, f)
            if on_screen(r):
                hits.append({"kind": "floating", "id": it["id"], "piece": piece, "gap_px": gap, "screen_rect": list(r)})
    return hits


# ---- box --------------------------------------------------------------------------------------------------------------------------------
def lum(a: np.ndarray) -> np.ndarray:
    return (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]).astype(np.float32)


def box(img: np.ndarray, sky_bottom: int, min_len: int = 24, step_min: float = 3.0, step_max: float = 60.0, flat: float = 1.0) -> list[dict]:
    L = lum(img[:sky_bottom, :, :3].astype(np.float32))
    H, W = L.shape
    hits = []
    if H < min_len + 4:
        return hits
    dx = L[:, 1:] - L[:, :-1]  # dx[y, x] = L[y, x+1] - L[y, x]
    for x in range(8, W - 9):  # the frame's own edge is not a box
        col = dx[:, x]
        y = 0
        while y < H:
            s = np.sign(col[y]) if step_min <= abs(col[y]) <= step_max else 0
            if s == 0:
                y += 1
                continue
            y2 = y
            while y2 < H and np.sign(col[y2]) == s and step_min <= abs(col[y2]) <= step_max:
                y2 += 1
            n = y2 - y
            if n >= min_len:
                # flat along each row on both sides (a picture edge between two sky tones; a drawn tower's side has an outline or texture)
                left = L[y:y2, x - 2:x + 1].std(axis=1).mean()
                right = L[y:y2, x + 1:x + 4].std(axis=1).mean()
                if left <= flat and right <= flat:
                    corner = _corner(L, x, y, y2, s, 6, step_min, step_max, 99.0)
                    hits.append({"kind": "box", "edge_x": x + 1, "y0": y, "y1": y2, "corner": corner})
            y = y2
    # one hit per box (merge edges within 4 px)
    merged: list[dict] = []
    for h in hits:
        if not any(abs(h["edge_x"] - g["edge_x"]) <= 4 and abs(h["y0"] - g["y0"]) <= 6 for g in merged):
            merged.append(h)
    return merged


def _corner(L: np.ndarray, x: int, y0: int, y1: int, s: float, min_len: int, step_min: float, step_max: float, flat: float) -> dict | None:
    """A straight horizontal edge leaving the vertical edge's top or bottom end, on the same side as the brighter/darker region, ending
    inside the frame."""
    H, W = L.shape
    dy = L[1:, :] - L[:-1, :]
    for yy in (y0 - 1, y1 - 1):
        if yy < 1 or yy >= H - 2:
            continue
        for direction in (-1, 1):
            xs = range(x, -1, -1) if direction < 0 else range(x + 1, W)
            run = 0
            end_inside = False
            for xx in xs:
                v = dy[yy, xx]
                if step_min <= abs(v) <= step_max:
                    run += 1
                else:
                    end_inside = True
                    break
            if run >= min_len and end_inside:
                a = L[max(0, yy - 2):yy + 1, (x - run if direction < 0 else x + 1):(x + 1 if direction < 0 else x + 1 + run)]
                b = L[yy + 1:yy + 4, (x - run if direction < 0 else x + 1):(x + 1 if direction < 0 else x + 1 + run)]
                if a.size and b.size and a.std() <= flat and b.std() <= flat:
                    return {"y": yy + 1, "dir": direction, "len": run}
    return None


# ---- gold -------------------------------------------------------------------------------------------------------------------------------
def flat_block(img: np.ndarray, min_w: int = 40, min_h: int = 30, fill: float = 0.9, dark: int = 30) -> list[dict]:
    """Run 27: a hard-edged flat dark block anywhere outside the HUD (a picture's black backing, the Processional's sky rectangle Run 26's
    box rule missed): one connected near-black region (r+g+b < dark) of one exact tone that fills >= 90 % of its >= 40x30 bounding box."""
    from scipy import ndimage
    L = img.astype(int).sum(axis=2)
    m = L < dark
    for x0, y0, x1, y1 in HUD_RECTS:
        m[y0:y1, x0:x1] = False
    lab, _n = ndimage.label(m)
    hits: list[dict] = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        if sl is None:
            continue
        ys, xs = sl
        h, w = ys.stop - ys.start, xs.stop - xs.start
        if w < min_w or h < min_h:
            continue
        reg = lab[sl] == i + 1
        if reg.mean() >= fill and float(L[sl][reg].std()) <= 1.0:
            hits.append({"kind": "box", "rule": "flat_block", "rect": [int(xs.start), int(ys.start), int(w), int(h)]})
    return hits


def gold_mask(img: np.ndarray) -> np.ndarray:
    a = img[..., :3].astype(np.float32) / 255.0
    mx = a.max(axis=2)
    mn = a.min(axis=2)
    d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hue = np.zeros_like(mx)
    m = d > 1e-6
    rm = m & (mx == r)
    gm = m & (mx == g) & ~rm
    bm = m & ~rm & ~gm
    hue[rm] = ((g[rm] - b[rm]) / d[rm]) % 6
    hue[gm] = (b[gm] - r[gm]) / d[gm] + 2
    hue[bm] = (r[bm] - g[bm]) / d[bm] + 4
    hue = hue * 60.0
    return (hue >= 30.0) & (hue <= 60.0) & (s >= 0.35) & (mx >= 0.60)


def gold(img: np.ndarray, white: list[tuple[int, int, int, int]], min_px: int = 6) -> list[dict]:
    g = gold_mask(img)
    for (x, y, w, h) in white:
        g[max(0, y):max(0, y + h), max(0, x):max(0, x + w)] = False
    hits = []
    seen = np.zeros_like(g)
    ys, xs = np.nonzero(g)
    for y, x in zip(ys, xs):
        if seen[y, x]:
            continue
        stack = [(y, x)]
        seen[y, x] = True
        pts = []
        while stack:
            cy, cx = stack.pop()
            pts.append((cy, cx))
            for ny in range(cy - 2, cy + 3):
                for nx in range(cx - 2, cx + 3):
                    if 0 <= ny < g.shape[0] and 0 <= nx < g.shape[1] and g[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        if len(pts) >= min_px:
            py = [p[0] for p in pts]
            px = [p[1] for p in pts]
            hits.append({"kind": "gold", "px": len(pts), "bbox": [int(min(px)), int(min(py)), int(max(px) - min(px) + 1), int(max(py) - min(py) + 1)]})
    return hits


def gold_whitelist(m: dict | None, f: dict) -> list[tuple[int, int, int, int]]:
    wl = list(HUD_RECTS)
    hx, hy = f.get("hero_screen", [-999, -999])
    wl.append((hx - 18, hy - 52, 36, 54))  # the hero's own drawing (his cream and amber are not world gold)
    if f["stop"] not in ("left", "middle", "right", "door"):
        wl.append(CARD_RECT)
        hx, hy = f.get("hero_screen", [320, 300])
        wl.append((hx - 60, hy - 110, 120, 120))  # the moment's item and rays over his raised hand
    for r in f.get("brass_ok_rects", []):  # Run 29: GG decision 1 (17 Nov): Desire's trim, halo and eyes are drawn in antique brass #9c6a42/#b08d57 by his word; the frame names Desire's drawn rect (x, y, w, h); the true reserve #ffc934/#fff08a is still checked by tools/r29/checks.py everywhere
        wl.append(tuple(int(v) for v in r))
    if m is not None:
        for it in m.get("items", []):
            if it.get("rule", "") in LIGHT_RULES or it.get("rule", "") in BRONZE_RULES or it.get("class", "") == "light":
                x, y, w, h = screen_rect(m, it, f)
                wl.append((x - 2, y - 2, w + 4, h + 4))
    return wl


# ---- unchanged ----------------------------------------------------------------------------------------------------------------------
def unchanged(frames_dir: Path, ref_dir: Path, claimed: list[str], min_change: float = 0.08) -> list[dict]:
    """GG's complaint 7: a room we said was improved that looks the same as the build he saw. Per claimed room, the share of pixels that
    changed (> 10 luminance) over its four stops, the HUD masked; < 8 % is a hit (the Yard GG called unchanged: 4.6 % vs Run 24; the Chapel he saw as cleaner: 11.3 %)."""
    hits = []
    for room in claimed:
        tot = 0
        ch = 0
        for st in STOP_NAMES:
            a, b = frames_dir / f"{room}_{st}.png", ref_dir / f"{room}_{st}.png"
            if not (a.exists() and b.exists()):
                continue
            la = lum(np.asarray(Image.open(a).convert("RGB")).astype(np.float32))
            lb = lum(np.asarray(Image.open(b).convert("RGB")).astype(np.float32))
            mask = np.ones(la.shape, bool)
            for (x, y, w, h) in HUD_RECTS:
                mask[y:y + h, x:x + w] = False
            d = (np.abs(la - lb) > 10.0) & mask
            tot += int(mask.sum())
            ch += int(d.sum())
        if tot:
            share = ch / tot
            if share < min_change:
                hits.append({"kind": "unchanged", "room": room, "changed_share": round(share, 4), "ref": str(ref_dir)})
            else:
                print(f"  unchanged-check {room}: {share * 100:.1f} % of pixels changed vs {ref_dir.name}")
    return hits


def run(frames_dir: Path, root: Path) -> dict:
    fj = json.loads((frames_dir / "frames.json").read_text())
    idx = fj["frames"]
    polish = any(str(r).lower() in ("r26c_room_polish=true", "r26c_room_polish=1") for r in fj.get("f2", []))
    out = {"dir": str(frames_dir), "frames": {}, "totals": {"floating": 0, "box": 0, "gold": 0, "unchanged": 0}}
    mans: dict[str, dict | None] = {}
    for f in idx:
        room = f["room"]
        if room not in mans:
            mans[room] = load_manifest(root, room, polish)
        m = mans[room]
        img = np.asarray(Image.open(frames_dir / f["file"]).convert("RGB"))
        floor_screen = int(f["floor_y"]) - int(f["cam_top"])
        sky_bottom = max(40, floor_screen - 96)  # the sky and far band: above the wall band behind the fighters
        hits: list[dict] = []
        if m is not None:
            hits += floating(m, f)
        if (room in SKY_ROOMS or (m is not None and m.get("sky", False))) and f["stop"] in STOP_NAMES:  # a moment's rays are straight by design
            hits += box(img, sky_bottom)
            hits += flat_block(img)
        hits += gold(img, gold_whitelist(m, f))
        out["frames"][f["file"]] = hits
        for h in hits:
            out["totals"][h["kind"]] += 1
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("frames_dir")
    ap.add_argument("--manifests", default=str(ROOT), help="repo root whose art/arenas/trials/*/props.json describe the frames")
    ap.add_argument("--json", default="")
    ap.add_argument("--ref", default="", help="the frames GG last saw (unchanged detector)")
    ap.add_argument("--claimed", default="", help="rooms we say were improved, e.g. yard,loft,chapel")
    a = ap.parse_args()
    d = Path(a.frames_dir)
    res = run(d, Path(a.manifests))
    if a.ref and a.claimed:
        uh = unchanged(d, Path(a.ref), [r for r in a.claimed.split(",") if r])
        res["frames"]["(rooms)"] = uh
        res["totals"]["unchanged"] = len(uh)
    js = Path(a.json) if a.json else d / "detect.json"
    js.write_text(json.dumps(res, indent=1))
    t = res["totals"]
    for fn, hits in res["frames"].items():
        for h in hits:
            print(f"  HIT {fn}: {json.dumps(h)}")
    total = sum(t.values())
    print(f"DETECT {'RED' if total else 'GREEN'} floating={t['floating']} box={t['box']} gold={t['gold']} unchanged={t['unchanged']} ({len(res['frames'])} frames) -> {js}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
