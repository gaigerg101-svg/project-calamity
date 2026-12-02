"""Lane L (Run 43): bake PixelLab animate_object clips into game sheets: assets/fx/r43/<kind>/<kind>.png (one horizontal strip, native size) + <kind>.json.
usage: python tools/r43l/bake.py <recipe.json> [--sheet] ; recipe = {"kind", "clip": "<name in pl_clips.json>" or "dir": "<frames dir>", "frames": [idx..] (default all),
 "mode": "snap" | "tiers", "palette": [hex..] (snap: nearest Lab colour of this list; tiers: a dark->light ramp by luminance rank),
 "dither": [density per tier..] (tiers only: ordered 4x4 Bayer, alpha 0/255 only), "drop_outline": bool (darkest tier removed),
 "crop": true, "anchor": "bottom-center"|"top-center"|"center", "pad": 0, "fps": 12, "loop_blend": N (dissolve the last N frames into the first N, by ordered dither),
 "reverse": bool, "edge": [0.5, 0.75] (tiers: rim dither), "fade_top": 0.45 (tiers: the top fraction of the plume fades in 4 ordered steps), "min_alpha": 128, "keep_rect": [x0,y0,x1,y1] (crop the source first), "resize": [w, h] (box-filter the union box to this size before the palette)}
Every output pixel is alpha 0/255 and a colour of the palette list. Prints the brightest pixel (CIE L*) so the head can quote it."""
import json, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0


def hex2rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def srgb2lab(rgb):
    a = np.asarray(rgb, dtype=np.float64) / 255.0
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = a @ m.T
    xyz = xyz / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], axis=-1)


def _erode(m):
    """4-neighbour erosion of a bool mask (the border of the canvas counts as empty)."""
    o = m.copy()
    o[1:, :] &= m[:-1, :]
    o[:-1, :] &= m[1:, :]
    o[:, 1:] &= m[:, :-1]
    o[:, :-1] &= m[:, 1:]
    o[0, :] = False
    o[-1, :] = False
    o[:, 0] = False
    o[:, -1] = False
    return o


def load_frames(rc):
    d = rc.get("dir")
    if d is None:
        d = os.path.join(ROOT, "proofs", "r43", "l", "gen", rc["clip"])
    names = sorted(f for f in os.listdir(d) if f.endswith(".png") and f[:-4].isdigit())
    idx = rc.get("frames") or list(range(len(names)))
    ims = [np.array(Image.open(os.path.join(d, names[i])).convert("RGBA")) for i in idx]
    if rc.get("keep_rect"):
        x0, y0, x1, y1 = rc["keep_rect"]
        ims = [im[y0:y1, x0:x1] for im in ims]
    if rc.get("resize"):  # offline area resample (never in Godot): crop to the union box of every frame, then box-filter to [w, h]
        ys, xs = [], []
        for im in ims:
            yy, xx = np.nonzero(im[..., 3] > 0)
            if len(yy):
                ys += [yy.min(), yy.max()]
                xs += [xx.min(), xx.max()]
        y0, y1, x0, x1 = min(ys), max(ys) + 1, min(xs), max(xs) + 1
        tw, th = rc["resize"]
        ims = [np.array(Image.fromarray(im[y0:y1, x0:x1], "RGBA").resize((tw, th), Image.BOX)) for im in ims]
    return ims


def main():
    rc = json.load(open(sys.argv[1], encoding="utf-8"))
    ims = load_frames(rc)
    if rc.get("reverse"):
        ims = ims[::-1]
    pal = [hex2rgb(h) for h in rc["palette"]]
    pal_lab = srgb2lab(np.array(pal))
    mode = rc.get("mode", "snap")
    min_a = rc.get("min_alpha", 128)
    out = []
    # tiers: luminance rank thresholds computed over all frames' opaque pixels (consistent between frames)
    if mode == "tiers":
        allL = np.concatenate([srgb2lab(im[..., :3][im[..., 3] >= min_a])[:, 0] for im in ims])
        k = len(pal)
        cuts = np.quantile(allL, [(i + 1) / k for i in range(k - 1)]) if k > 1 else []
        if rc.get("tier_cuts"):
            cuts = rc["tier_cuts"]
        dens = rc.get("dither", [1.0] * k)
    uy0, uy1 = 10 ** 6, -1  # the union box (rows) of every frame's opaque pixels: the fade's frame of reference
    for im in ims:
        yy = np.nonzero((im[..., 3] >= min_a).any(axis=1))[0]
        if len(yy):
            uy0, uy1 = min(uy0, int(yy.min())), max(uy1, int(yy.max()) + 1)
    for im in ims:
        h, w = im.shape[:2]
        o = np.zeros((h, w, 4), dtype=np.uint8)
        op = im[..., 3] >= min_a
        lab = srgb2lab(im[..., :3])
        if mode == "snap":
            d2 = ((lab[..., None, :] - pal_lab[None, None, :, :]) ** 2).sum(-1)
            ci = d2.argmin(-1)
        else:
            ci = np.searchsorted(np.array(cuts), lab[..., 0], side="right")
            ci = np.clip(ci, 0, len(pal) - 1)
        vis = op.copy()
        thr = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
        dd = np.array(dens, dtype=np.float32)[ci] if mode == "tiers" else np.ones((h, w), dtype=np.float32)
        if rc.get("edge"):  # ordered-dither rim: the outermost opaque ring 50 %, the next 75 % (never a hard solid edge)
            e1 = _erode(op)
            e2 = _erode(e1)
            ed = rc["edge"]
            dd = np.where(~e1, np.minimum(dd, ed[0]), np.where(~e2, np.minimum(dd, ed[1]), dd))
        if rc.get("fade_top"):  # the top `fade_top` of the plume (union box) fades out in ordered steps, inside the frame: never a flat cut
            ft = rc["fade_top"]
            rr = (np.arange(h, dtype=np.float32) - uy0) / max(1.0, float(uy1 - uy0))
            st = np.clip(np.floor(rr / ft * 4.0), 0, 4).astype(np.int32)
            mult = np.array([0.0, 0.25, 0.5, 0.75, 1.0], dtype=np.float32)[st]
            dd = dd * mult[:, None]
        dd = dd * float(rc.get("dens_scale", 1.0))
        vis = op & (thr < dd)
        if mode == "tiers" and rc.get("drop_outline"):
            vis &= ci > 0
        pa = np.array(pal, dtype=np.uint8)
        o[..., :3] = pa[ci]
        o[..., 3] = np.where(vis, 255, 0)
        o[~vis, :3] = 0
        out.append(o)
    rv = rc.get("reveal")  # {"mode": "up"|"off", "frames": N, "band": 3}: the plume grows from its foot (up) or lifts off and breaks (off) through the source frames, the moving edge in ordered-dither steps
    if rv:
        n = int(rv["frames"])
        band = int(rv.get("band", 3))
        res = []
        for i in range(n):
            src = out[i % len(out)].copy()
            h, w = src.shape[:2]
            thr = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
            ys = np.arange(h)[:, None]
            span = float(uy1 - uy0)
            if rv["mode"] == "up":
                front = uy1 - ((i + 1) / n) * span  # rows >= front are shown
                d = np.where(ys >= front, 1.0, np.where(ys >= front - band, 1.0 - (front - ys) / (band + 1.0), 0.0))
            else:
                cut = uy1 - ((i + 0.5) / n) * span  # rows < cut are shown (the foot is gone)
                d = np.where(ys < cut, 1.0, np.where(ys < cut + band, 1.0 - (ys - cut + 1.0) / (band + 1.0), 0.0))
            keep = (thr < d) & (src[..., 3] > 0)
            src[~keep] = 0
            res.append(src)
        out = res
    nb = rc.get("loop_blend", 0)
    if nb > 0:
        f = len(out)
        res = []
        h, w = out[0].shape[:2]
        thr = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
        for j in range(f - nb):
            if j < nb:
                a, b = out[f - nb + j], out[j]
                wgt = (j + 1) / (nb + 1)
                pickb = (thr < wgt)[..., None]
                res.append(np.where(pickb, b, a))
            else:
                res.append(out[j])
        out = res
    # crop to the union box of every frame
    if rc.get("crop", True):
        ys, xs = [], []
        for o in out:
            yy, xx = np.nonzero(o[..., 3])
            if len(yy):
                ys += [yy.min(), yy.max()]
                xs += [xx.min(), xx.max()]
        y0, y1, x0, x1 = min(ys), max(ys) + 1, min(xs), max(xs) + 1
        pad = rc.get("pad", 0)
        y0, x0 = max(0, y0 - pad), max(0, x0 - pad)
        y1, x1 = min(out[0].shape[0], y1 + pad), min(out[0].shape[1], x1 + pad)
        out = [o[y0:y1, x0:x1] for o in out]
    h, w = out[0].shape[:2]
    an = rc.get("anchor", "bottom-center")
    ax = w // 2
    ay = {"bottom-center": h, "top-center": 0, "center": h // 2}[an]
    kind = rc["kind"]
    od = rc.get("outdir") or os.path.join(ROOT, "assets", "fx", "r43", kind)
    if rc.get("outdir"):
        od = os.path.join(ROOT, rc["outdir"], kind)
    os.makedirs(od, exist_ok=True)
    strip = np.concatenate(out, axis=1)
    Image.fromarray(strip, "RGBA").save(os.path.join(od, kind + ".png"))
    meta = {"kind": kind, "frames": len(out), "w": w, "h": h, "fps": rc.get("fps", 12), "anchor": [ax, ay], "loop": rc.get("loop", True)}
    cnt = [int((o[..., 3] > 0).sum()) for o in out]
    med = sorted(cnt)[len(cnt) // 2]
    meta["sets"] = {"low": [i for i, c in enumerate(cnt) if c <= med], "high": [i for i, c in enumerate(cnt) if c > med]}
    json.dump(meta, open(os.path.join(od, kind + ".json"), "w"), indent=1)
    # report: brightest pixel and colours used
    L = [srgb2lab(o[..., :3][o[..., 3] > 0])[:, 0] for o in out if (o[..., 3] > 0).any()]
    mx = float(max(l.max() for l in L))
    cols = {tuple(c) for o in out for c in o[o[..., 3] > 0][:, :3]}
    print("%s: %d frames %dx%d anchor %s brightest L*=%.1f colours=%d alpha-only-0/255=%s" % (kind, len(out), w, h, meta["anchor"], mx, len(cols), set(np.unique(strip[..., 3]).tolist()) <= {0, 255}))
    if "--sheet" in sys.argv:
        sc = 4
        bg = Image.new("RGBA", (len(out) * (w * sc + 4), h * sc + 4), "#3a3550")
        for i, o in enumerate(out):
            bg.alpha_composite(Image.fromarray(o, "RGBA").resize((w * sc, h * sc), Image.NEAREST), (i * (w * sc + 4) + 2, 2))
        sp = os.path.join(ROOT, "proofs", "r43", "l", "gen", kind + "_baked.png")
        bg.convert("RGB").save(sp)
        print(sp)


if __name__ == "__main__":
    main()
