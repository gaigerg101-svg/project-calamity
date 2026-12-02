"""Run 44 A (item 2): the Wasteland's GROUND from a drawn material instead of Run 31/41's procedural cobble mosaic.
The earth body (below the ash cap and its soil run, inside the lit/shadowed rims) takes its pattern from a PixelLab texture (create_image_pro 128 x 128, style = our own kept
art/arenas/wasteland/props/ground.png; the pick in art/arenas/wasteland/r44a/ground/<name>.png): the texture's LIGHTNESS picks a step of the place's own warm umber ramp
(wl_paint.WARM), darker with depth exactly as paint_earth does, ordered (Bayer) steps between tones; the texture's rust-coloured scraps keep a rust seam tone. The ash cap, the soil run,
the rims, every prop, plank, pipe and outline stay as painted. Whole pixels, alpha untouched, colours only from wl_paint's ramps.

API (D's tools/r44d/wl_build44.py may call it after paint_earth, before the props):  retexture(img_rgba, solid, tex=None, x_off=0) -> img_rgba (in place too)
CLI (place41):  python tools/r44a/wl_ground.py p41 [--tex earth_2] [--out art/arenas/wasteland/r44a/p41]
CLI (place44):  python tools/r44a/wl_ground.py p44   (twins of D's art/arenas/wasteland/r44/play_NN.png into art/arenas/wasteland/r44a/p44/)
   repaints every place41 chunk picture in use (r42/play_NN.png when it exists, else r41/play_NN.png) from the chunks' own ground polygons, world-wide (no seam at chunk cuts).
CLI (a candidate strip):  python tools/r44a/wl_ground.py cand <tex.png> <out.png> [--x0 X --x1 X]  (a world slice of place41 for the 1x pick)"""
from __future__ import annotations

import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "r41b"))
sys.path.insert(0, os.path.join(ROOT, "tools", "r43l"))
import wl_paint  # noqa: E402
from bake import srgb2lab  # noqa: E402

TEX_DIR = os.path.join(ROOT, "art", "arenas", "wasteland", "r44a", "ground")
DEFAULT_TEX = "earth_2"
BAY = wl_paint.BAY
WARM = wl_paint.WARM
BODY_COLS = {tuple(int(v) for v in c) for c in list(WARM) + list(wl_paint.COOL) + [wl_paint.SEAM, wl_paint.STAIN]} | {tuple(int(v) for v in c) for c in wl_paint.E[:6]}
RUST_TONE = wl_paint.RUST[1]  # #6b4230: a scrap in the earth
RUST_DEEP = wl_paint.SEAM


def load_tex(name: str = DEFAULT_TEX) -> np.ndarray:
    p = name if os.path.isabs(name) or name.endswith(".png") else os.path.join(TEX_DIR, name + ".png")
    return np.array(Image.open(p).convert("RGB"))


def _tex_fields(tex: np.ndarray):
    """The texture's lightness (0..1) and its rust mask, made TILEABLE: the 2 px border is dropped (a dark frame line), then the tile is blended with itself shifted by
    half a tile, weighted by the distance to the nearest edge (the classic offset blend), so no seam line shows every tile."""
    tex = tex[2:-2, 2:-2]
    lab = srgb2lab(tex)
    L = lab[..., 0]
    lo, hi = np.percentile(L, 4), np.percentile(L, 97)
    t = np.clip((L - lo) / max(1e-3, hi - lo), 0.0, 1.0)
    rust = (lab[..., 1] > 9.0) & (lab[..., 2] > 12.0) & (L > 22.0)
    h, w = t.shape
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)).astype(np.float32)
    wgt = np.clip(edge / (min(h, w) * 0.25), 0.0, 1.0)
    t2 = np.roll(np.roll(t, h // 2, axis=0), w // 2, axis=1)
    r2 = np.roll(np.roll(rust, h // 2, axis=0), w // 2, axis=1)
    tb = wgt * t + (1.0 - wgt) * t2
    rb = np.where(wgt >= 0.5, rust, r2)
    return tb.astype(np.float32), rb


def retexture(img: np.ndarray, solid: np.ndarray, tex: np.ndarray | None = None, x_off: int = 0) -> np.ndarray:
    if tex is None:
        tex = load_tex()
    t, rust = _tex_fields(tex)
    th, tw = t.shape
    h, w = solid.shape
    dt, dl, dr = wl_paint.run_lengths(solid)
    ys, xs = np.mgrid[0:h, 0:w]
    wx = xs + x_off
    # two tilings of the same drawing (B mirrored and offset 53 / 41 px, the grids shifted per tile row so no column of seams lines up), mixed by a slow noise:
    # the eye finds no repeat period (one tiling alone repeated every 124 px at 1x)
    tx = np.mod(wx + (ys // th) * 61, tw)
    ty = np.mod(ys, th)
    tbx = np.mod(-(wx + 53) - (ys // th) * 37, tw)
    tby = np.mod(ys + 41, th)
    m = np.clip((wl_paint.snoise(wx, ys, 173, 97, 44) - 0.5) * 3.0 + 0.5, 0.0, 1.0).astype(np.float32)
    tv = t[ty, tx] * (1.0 - m) + t[tby, tbx] * m
    tr = np.where(m < 0.5, rust[ty, tx], rust[tby, tbx])
    cols = img[..., :3]
    in_body = np.zeros((h, w), bool)
    flat = cols.reshape(-1, 3)
    key = (flat[:, 0].astype(np.int32) << 16) | (flat[:, 1].astype(np.int32) << 8) | flat[:, 2].astype(np.int32)
    allowed = np.array([(a << 16) | (b << 8) | c for a, b, c in BODY_COLS], np.int32)
    in_body = np.isin(key, allowed).reshape(h, w)
    body = solid & in_body & (dt > 14) & (dl > 4) & (dr > 4) & (img[..., 3] > 0)
    deep = np.clip(dt.astype(np.float32) / 150.0, 0.0, 1.0) * 1.6 + np.clip((ys - 300) / 200.0, 0.0, 1.0) * 1.1
    tone = 1.2 + tv * 3.9 - deep
    # the lit lip (the lead, 04:10): the first ~20-30 px under the ash cap one umber step lighter, fading out by 36 px, so a big face's top still reads as a shape
    tone = tone + 1.15 * np.clip((36.0 - dt.astype(np.float32)) / 16.0, 0.0, 1.0)
    # the lit left / shadowed right faces a few px in (as paint_earth)
    tone = tone + np.where(dl <= 8, (9 - dl) * 0.12, 0.0) - np.where(dr <= 8, (9 - dr) * 0.14, 0.0)
    bay = BAY[ys % 4, (wx) % 4]
    idx = np.clip(np.floor(tone + bay * 0.999), 0, 5).astype(np.int32)
    new = WARM[idx]
    rmask = body & tr
    new = np.where(rmask[..., None], np.where((deep > 1.4)[..., None], RUST_DEEP, RUST_TONE), new)
    img[..., :3] = np.where(body[..., None], new, cols)
    return img


# ------------------------------------------------------------------ place41
_GROUND_RE = re.compile(r"^ground = Array\[PackedVector2Array\]\(\[(.*)\]\)\s*$", re.M)
_PVA_RE = re.compile(r"PackedVector2Array\(([^)]*)\)")
_TEX_RE = re.compile(r'path="(res://art/arenas/wasteland/[^"]*play_\d+\.png)"')


def chunk_polys(tscn: str):
    s = open(tscn, encoding="utf-8").read()
    m = _GROUND_RE.search(s)
    polys = []
    if m:
        for pm in _PVA_RE.finditer(m.group(1)):
            v = [float(a) for a in pm.group(1).split(",") if a.strip()]
            polys.append([(v[i], v[i + 1]) for i in range(0, len(v), 2)])
    tm = _TEX_RE.search(s)
    return polys, (tm.group(1) if tm else None)


SRC_ROOT = ROOT  ## --root: read the place's json, chunks and pictures from another tree (D's frozen sha, git-archived); twins are written under ROOT


def place41_world(place: str = "place41"):
    """<place> (place41 or place44) world-wide: the Run 41 pictures (exact wl_paint colours), the solid mask from the chunks' ground polygons, and per chunk the picture the game shows (r42 when it exists)."""
    import json
    d = json.load(open(os.path.join(SRC_ROOT, "rooms", "wasteland", place + ".json"), encoding="utf-8"))
    W = int(d["room_w"])
    H = wl_paint.BASE
    solid_im = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(solid_im)
    img = np.zeros((H, W, 4), np.uint8)
    srcs = []
    for c in d["chunks"]:
        p = os.path.join(SRC_ROOT, c["path"].replace("res://", ""))
        polys, tex = chunk_polys(p)
        x0 = int(c["x0"])
        for poly in polys:
            dr.polygon([(x + x0, y) for x, y in poly], fill=255)
        if tex is None:
            continue
        pic = np.array(Image.open(os.path.join(SRC_ROOT, tex.replace("res://", ""))).convert("RGBA"))
        hh, ww = pic.shape[:2]
        img[:min(hh, H), x0:x0 + min(ww, W - x0)] = pic[:min(hh, H), :min(ww, W - x0)]
        alt = tex.replace("/r41/", "/r42/")
        shown = alt if os.path.exists(os.path.join(SRC_ROOT, alt.replace("res://", ""))) else tex
        srcs.append((c["id"], x0, tex, shown))
    return img, np.array(solid_im) > 0, srcs


def _night_map(old41: np.ndarray, pic42: np.ndarray, mask: np.ndarray):
    """Run 42's approach dress darkened the body (r41 colour -> r42 colour, one per colour): learn it from the pixel pairs under `mask`."""
    a = old41[mask][:, :3].astype(np.int32)
    b = pic42[mask][:, :3].astype(np.int32)
    ka = (a[:, 0] << 16) | (a[:, 1] << 8) | a[:, 2]
    kb = (b[:, 0] << 16) | (b[:, 1] << 8) | b[:, 2]
    m = {}
    for k in np.unique(ka):
        vals, cnt = np.unique(kb[ka == k], return_counts=True)
        m[int(k)] = int(vals[np.argmax(cnt)])
    ratio = np.array([1.0, 1.0, 1.0])
    if len(m):
        r = []
        for k, v in m.items():
            ca = np.array([(k >> 16) & 255, (k >> 8) & 255, k & 255], np.float64)
            cb = np.array([(v >> 16) & 255, (v >> 8) & 255, v & 255], np.float64)
            if ca.min() > 10:
                r.append(cb / ca)
        if r:
            ratio = np.median(np.array(r), axis=0)
    return m, ratio


def main() -> None:
    a = sys.argv[1:]
    mode = a[0] if a else "p41"
    opt = {a[i][2:]: a[i + 1] for i in range(1, len(a) - 1) if a[i].startswith("--")}
    global SRC_ROOT
    if "root" in opt:
        SRC_ROOT = opt["root"]
    tex = load_tex(opt.get("tex", DEFAULT_TEX))
    place = "place44" if mode == "p44" else "place41"
    out_dir = os.path.join(ROOT, opt.get("out", "art/arenas/wasteland/r44a/" + mode))
    os.makedirs(out_dir, exist_ok=True)
    img, solid, srcs = place41_world(place)
    old = img.copy()
    retexture(img, solid, tex, 0)
    n = 0
    for cid, x0, tex41, shown in srcs:
        new41 = img[:, x0:x0 + 640]
        o41 = old[:, x0:x0 + 640]
        changed = np.any(new41 != o41, axis=-1)
        if not changed.any():
            continue
        pic = np.array(Image.open(os.path.join(SRC_ROOT, shown.replace("res://", ""))).convert("RGBA"))
        hh, ww = min(pic.shape[0], new41.shape[0]), min(pic.shape[1], new41.shape[1])
        out = pic.copy()
        if shown == tex41:
            out[:hh, :ww] = new41[:hh, :ww]
        else:
            ch = changed[:hh, :ww]
            m, ratio = _night_map(o41[:hh, :ww], pic[:hh, :ww], ch)
            # only where the shown picture is still the r41 pixel under the night map (Run 42's own drawings over it stay)
            ko = o41[:hh, :ww, :3].astype(np.int32)
            keyo = (ko[..., 0] << 16) | (ko[..., 1] << 8) | ko[..., 2]
            kp = pic[:hh, :ww, :3].astype(np.int32)
            keyp = (kp[..., 0] << 16) | (kp[..., 1] << 8) | kp[..., 2]
            mapped_old = np.vectorize(lambda k: m.get(int(k), -1), otypes=[np.int64])(keyo)
            ok = ch & (mapped_old == keyp)
            kn = new41[:hh, :ww, :3].astype(np.int32)
            keyn = (kn[..., 0] << 16) | (kn[..., 1] << 8) | kn[..., 2]
            uniq = np.unique(keyn[ok])
            lut = {}
            for k in uniq:
                k = int(k)
                if k in m:
                    lut[k] = m[k]
                else:
                    c = np.array([(k >> 16) & 255, (k >> 8) & 255, k & 255], np.float64)
                    cc = np.clip(np.round(c * ratio), 0, 255).astype(int)
                    lut[k] = (int(cc[0]) << 16) | (int(cc[1]) << 8) | int(cc[2])
            ys, xs = np.nonzero(ok)
            for y, x in zip(ys, xs):
                v = lut[int(keyn[y, x])]
                out[y, x, 0], out[y, x, 1], out[y, x, 2] = (v >> 16) & 255, (v >> 8) & 255, v & 255
        Image.fromarray(out, "RGBA").save(os.path.join(out_dir, os.path.basename(shown)))
        n += 1
    print(mode + ": repainted", n, "chunk pictures into", out_dir)


if __name__ == "__main__":
    main()
