"""Run 47 lane A: the boil step (the texture inside the body is redrawn by the model on every drawing). Three candidates, one guard, one table.

All three only RECOLOUR pixels that are opaque, not on the 1 px outline and not on the glow layer; alpha is never touched, so the silhouette
IoU is 1.0 and the centroid track is unchanged by construction; colours only come from the drawings' own set (0 off-palette); the glow
pixels (the halo arc) keep their colour. OpenCV only (Apache-2.0): DIS flow on a blurred luminance + silhouette distance image, integer
sampling (INTER_NEAREST, no new colours).

  a  flowlock   : the forge's flow lock: warp the already-locked previous drawing onto this one, take its colour where the flow is small and
                  the luminance is in a band  (tools/r47/flowlock_spike.py, now with the guards)
  b  modefilter : class collapse (the palette in K classes, outline and glow apart) + a flow-aligned temporal MODE over a window of
                  2*w+1 drawings (a vote per class, then the commonest colour of the winning class) + a 3x3 despeckle of isolated pixels
  c  endwarp    : the colours of BOTH pinned ends carried drawing to drawing along the flow (forward from the first, backward from the
                  last), blended by time with a fixed dither threshold per pixel (each pixel flips from the first end's texture to the last
                  end's once); holes keep the model's own colour

  python tools/r47/boil_lab.py rimefang pounce            candidates on Run 46's shipped pounce strip
  python tools/r47/boil_lab.py seg <seg folder>           candidates on a clean_desire.py segment (refs + new drawings)
  python tools/r47/boil_lab.py strip <png> <cell_w> <cell_h> [holds]
Options: --w=2 (mode window half width) --k=6 (classes) --maxf=8 --band=90 --out=<dir>
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47"))
sys.path.insert(0, str(ROOT / "tools/r46"))
import boil_local as BL  # noqa: E402

LUM = np.array([0.299, 0.587, 0.114], np.float32)
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5) / 16.0


def lum(a: np.ndarray) -> np.ndarray:
    return a[..., :3].astype(np.float32) @ LUM


def inner_mask(a: np.ndarray) -> np.ndarray:
    """Opaque pixels whose four neighbours are opaque too (not the 1 px outline)."""
    m = a[..., 3] > 0
    p = np.pad(m, 1)
    h, w = m.shape
    return m & p[0:h, 1:w + 1] & p[2:h + 2, 1:w + 1] & p[1:h + 1, 0:w] & p[1:h + 1, 2:w + 2]


def flow_image(a: np.ndarray) -> np.ndarray:
    m = a[..., 3] > 0
    g = np.where(m, lum(a), 0).astype(np.float32)
    g = cv2.GaussianBlur(g, (0, 0), 1.2)
    dt = np.minimum(cv2.distanceTransform(m.astype(np.uint8), cv2.DIST_L2, 3), 6.0) * 18.0
    return np.clip(0.7 * g + 0.3 * dt, 0, 255).astype(np.uint8)


class Flows:
    """DIS flow between drawings i -> j: for every pixel of i, where it is in j (j(x + f) ~ i(x))."""

    def __init__(self, frames: list[np.ndarray]) -> None:
        self.f = frames
        self.img = [flow_image(a) for a in frames]
        self.dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
        self.dis.setFinestScale(0)
        self.cache: dict[tuple[int, int], np.ndarray] = {}
        h, w = frames[0].shape[:2]
        gx, gy = np.meshgrid(np.arange(w), np.arange(h))
        self.gx, self.gy = gx.astype(np.float32), gy.astype(np.float32)

    def get(self, i: int, j: int) -> np.ndarray:
        k = (i, j)
        if k not in self.cache:
            self.cache[k] = self.dis.calc(self.img[i], self.img[j], None)
        return self.cache[k]

    def sample(self, src: np.ndarray, i: int, j: int) -> np.ndarray:
        """`src` (a map in drawing j's coordinates) sampled onto drawing i's pixels along the flow i -> j (nearest)."""
        f = self.get(i, j)
        return cv2.remap(src, self.gx + f[..., 0], self.gy + f[..., 1], cv2.INTER_NEAREST, borderMode=cv2.BORDER_CONSTANT, borderValue=0)

    def valid(self, i: int, j: int, maxf: float) -> np.ndarray:
        """Where the flow i -> j is small and comes back (forward-backward < 1.5 px)."""
        f = self.get(i, j)
        b = self.get(j, i)
        bx = cv2.remap(b[..., 0], self.gx + f[..., 0], self.gy + f[..., 1], cv2.INTER_NEAREST, borderValue=1e3)
        by = cv2.remap(b[..., 1], self.gx + f[..., 0], self.gy + f[..., 1], cv2.INTER_NEAREST, borderValue=1e3)
        fb = np.hypot(f[..., 0] + bx, f[..., 1] + by)
        return (np.hypot(f[..., 0], f[..., 1]) < maxf) & (fb < 1.5)


def palette_of(frames: list[np.ndarray]) -> np.ndarray:
    allc = np.concatenate([a[a[..., 3] > 0][:, :3] for a in frames]).astype(np.int32)
    return np.unique(allc, axis=0)


def index_map(a: np.ndarray, pal: np.ndarray) -> np.ndarray:
    key = (pal[:, 0] << 16) | (pal[:, 1] << 8) | pal[:, 2]
    order = np.argsort(key)
    k = (a[..., 0].astype(np.int32) << 16) | (a[..., 1].astype(np.int32) << 8) | a[..., 2].astype(np.int32)
    pos = np.searchsorted(key[order], k)
    pos = np.clip(pos, 0, len(key) - 1)
    out = order[pos].astype(np.int16)
    out[a[..., 3] == 0] = -1
    return out


def from_index(idx: np.ndarray, pal: np.ndarray, like: np.ndarray) -> np.ndarray:
    out = like.copy()
    m = idx >= 0
    out[m, :3] = pal[idx[m]]
    return out


def classes_of(pal: np.ndarray, cnt: np.ndarray, k: int) -> np.ndarray:
    """Palette -> class by weighted k-means on (L, a, b); the darkest colour (the outline) is class 0 alone."""
    lab = cv2.cvtColor(pal.astype(np.uint8).reshape(-1, 1, 3), cv2.COLOR_RGB2LAB).reshape(-1, 3).astype(np.float32)
    lum_p = pal.astype(np.float32) @ LUM
    dark = int(lum_p.argmin())
    rest = [i for i in range(len(pal)) if i != dark]
    k = max(1, min(k, len(rest)))
    cls = np.zeros(len(pal), np.int32)
    if len(rest) > k:
        data = lab[rest]
        crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 50, 0.1)
        cv2.setRNGSeed(47)
        _, labels, _ = cv2.kmeans(data, k, None, crit, 5, cv2.KMEANS_PP_CENTERS)
        for i, l in zip(rest, labels.ravel()):
            cls[i] = int(l) + 1
    else:
        for n, i in enumerate(rest):
            cls[i] = n + 1
    return cls


def protect(a: np.ndarray, glow: np.ndarray | None) -> np.ndarray:
    ok = inner_mask(a)
    if glow is not None:
        ok &= ~(glow[..., 3] > 0)
    return ok


# ---------------------------------------------------------------- a: flow lock (the forge)
def rare_colours(frames: list[np.ndarray], pal: np.ndarray, share: float) -> np.ndarray:
    cnt = np.zeros(len(pal))
    for f in frames:
        ix = index_map(f, pal)
        cnt += np.bincount(ix[ix >= 0], minlength=len(pal))
    return cnt / cnt.sum() < share


def flowlock(frames: list[np.ndarray], glows: list[np.ndarray] | None, maxf: float = 8.0, band: float = 90.0, rare: float = 0.025, fb: float = 0.0, **_: object) -> list[np.ndarray]:
    """rare: colours under this share of the clip (cracks, eyes, claw highlights) are never overwritten and never copied in; fb: a forward-backward
    consistency (px) the flow must pass (0 = off, as in the forge's spike)."""
    fl = Flows(frames)
    pal = palette_of(frames)
    is_rare = rare_colours(frames, pal, rare) if rare > 0 else np.zeros(len(pal), bool)
    out = [frames[0].copy()]
    for i in range(1, len(frames)):
        cur = frames[i]
        # the locked previous drawing is not one of the flow images: flow from the ORIGINAL i -> i-1, sampled on the locked one
        warped = fl.sample(out[-1], i, i - 1)
        f = fl.get(i, i - 1)
        ok = protect(cur, glows[i] if glows else None) & (warped[..., 3] > 0) & (np.hypot(f[..., 0], f[..., 1]) < maxf)             & (np.abs(lum(warped) - lum(cur)) <= band) & inner_mask(warped)
        if fb > 0:
            bflow = fl.get(i - 1, i)
            bx = cv2.remap(bflow[..., 0], fl.gx + f[..., 0], fl.gy + f[..., 1], cv2.INTER_NEAREST, borderValue=1e3)
            by = cv2.remap(bflow[..., 1], fl.gx + f[..., 0], fl.gy + f[..., 1], cv2.INTER_NEAREST, borderValue=1e3)
            ok &= np.hypot(f[..., 0] + bx, f[..., 1] + by) < fb
        if rare > 0:
            ci, cw = index_map(cur, pal), index_map(warped, pal)
            ok &= ~is_rare[np.clip(ci, 0, len(pal) - 1)] & ~is_rare[np.clip(cw, 0, len(pal) - 1)]
        nxt = cur.copy()
        nxt[ok] = warped[ok]
        out.append(nxt)
    return out


# ---------------------------------------------------------------- b: class collapse + temporal mode + despeckle
def despeckle(idx: np.ndarray, ok: np.ndarray, npal: int) -> np.ndarray:
    """An inner pixel none of whose 8 neighbours has its colour takes the commonest neighbour colour (needs >= 3 agreeing)."""
    h, w = idx.shape
    p = np.pad(idx, 1, constant_values=-1)
    cnt = np.zeros((npal, h, w), np.int16)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            if dy == 1 and dx == 1:
                continue
            nb = p[dy:dy + h, dx:dx + w]
            for c in np.unique(nb[nb >= 0]):
                cnt[c] += (nb == c)
    same = np.take_along_axis(cnt, np.clip(idx, 0, npal - 1)[None], 0)[0]
    best = cnt.argmax(0)
    bestn = cnt.max(0)
    fix = ok & (idx >= 0) & (same == 0) & (bestn >= 3)
    out = idx.copy()
    out[fix] = best[fix]
    return out


def modefilter(frames: list[np.ndarray], glows: list[np.ndarray] | None, w: int = 2, k: int = 6, maxf: float = 8.0, self_w: int = 2, smooth: float = 0.0, **_: object) -> list[np.ndarray]:
    pal = palette_of(frames)
    npal = len(pal)
    idxs = [index_map(a, pal) for a in frames]
    cnt = np.zeros(npal)
    for ix in idxs:
        cnt += np.bincount(ix[ix >= 0], minlength=npal)
    cls = classes_of(pal, cnt, k)
    ncls = int(cls.max()) + 1
    coat = coat_set(pal, cnt) if smooth > 0 else []
    fl = Flows(frames)
    out: list[np.ndarray] = []
    h, wd = frames[0].shape[:2]
    for t, cur in enumerate(frames):
        ok = protect(cur, glows[t] if glows else None)
        own = idxs[t]
        pvotes = np.zeros((npal, h, wd), np.int16)
        pvotes[np.clip(own, 0, npal - 1), np.arange(h)[:, None], np.arange(wd)[None, :]] += np.where(own >= 0, self_w, 0).astype(np.int16)
        for n in range(max(0, t - w), min(len(frames), t + w + 1)):
            if n == t:
                continue
            s = fl.sample(idxs[n], t, n)
            vm = fl.valid(t, n, maxf) & (s >= 0) & (fl.sample(inner_mask(frames[n]).astype(np.uint8), t, n) > 0)
            ys, xs = np.where(vm)
            np.add.at(pvotes, (s[ys, xs].astype(np.int64), ys, xs), 1)
        # class votes
        cvotes = np.zeros((ncls, h, wd), np.int16)
        for c in range(ncls):
            sel = np.where(cls == c)[0]
            if len(sel):
                cvotes[c] = pvotes[sel].sum(0)
        win = cvotes.argmax(0)
        own_cls = np.where(own >= 0, cls[np.clip(own, 0, npal - 1)], -1)
        # within the winning class, the commonest colour (ties: the pixel's own colour when it is in the class)
        pv = pvotes.astype(np.int32) * 2
        pv[np.clip(own, 0, npal - 1), np.arange(h)[:, None], np.arange(wd)[None, :]] += np.where(own >= 0, 1, 0)
        inwin = cls[:, None, None] == win[None]
        best = np.where(inwin, pv, -1).argmax(0)
        new = np.where(ok & (win != own_cls) & (cvotes.max(0) > 0), best, own)
        new = despeckle(new.astype(np.int16), ok, npal)
        new = np.where(ok, new, own)
        if smooth > 0:
            new = smooth_coat(new.astype(np.int16), ok, coat, smooth)
        out.append(from_index(new.astype(np.int16), pal, cur))
    return out


def coat_set(pal: np.ndarray, cnt: np.ndarray, de: float = 40.0, min_share: float = 0.02) -> list[int]:
    """The mass family of the palette: colours >= min_share of the pixels within `de` (Lab) of the commonest colour, darkest to lightest."""
    lab = cv2.cvtColor(pal.astype(np.uint8).reshape(-1, 1, 3), cv2.COLOR_RGB2LAB).reshape(-1, 3).astype(np.float32)
    top = int(cnt.argmax())
    tot = float(cnt.sum())
    cs = [i for i in range(len(pal)) if cnt[i] / tot >= min_share and float(np.linalg.norm(lab[i] - lab[top])) <= de]
    return sorted(cs, key=lambda i: float(pal[i].astype(np.float32) @ LUM))


def smooth_coat(idx: np.ndarray, ok: np.ndarray, coat: list[int], sigma: float) -> np.ndarray:
    """Within the coat family, the shade of every pixel becomes the rounded rank of the Gaussian-smoothed shade rank: banded, calm shading."""
    rank = np.full(idx.shape, -1, np.int16)
    for r, c in enumerate(coat):
        rank[idx == c] = r
    m = ((rank >= 0) & ok).astype(np.float32)
    v = np.where(m > 0, rank, 0).astype(np.float32)
    num = cv2.GaussianBlur(v * m, (0, 0), sigma)
    den = cv2.GaussianBlur(m, (0, 0), sigma)
    sm = np.where(den > 1e-3, num / np.maximum(den, 1e-3), 0)
    r2 = np.clip(np.rint(sm), 0, len(coat) - 1).astype(np.int32)
    out = idx.copy()
    sel = m > 0
    out[sel] = np.array(coat, np.int16)[r2[sel]]
    return out


# ---------------------------------------------------------------- c: carry both pinned ends' textures
def endwarp(frames: list[np.ndarray], glows: list[np.ndarray] | None, maxf: float = 8.0, band: float = 90.0, **_: object) -> list[np.ndarray]:
    n = len(frames)
    pal = palette_of(frames)
    npal = len(pal)
    idxs = [index_map(a, pal) for a in frames]
    fl = Flows(frames)
    # forward: texA[t] = the first drawing's colours carried to drawing t; backward: texB[t] from the last
    texA = [idxs[0].copy()] + [None] * (n - 1)  # type: ignore[list-item]
    vA = [inner_mask(frames[0])] + [None] * (n - 1)  # type: ignore[list-item]
    for t in range(1, n):
        s = fl.sample(texA[t - 1], t, t - 1)
        ok = fl.valid(t, t - 1, maxf) & (fl.sample(vA[t - 1].astype(np.uint8), t, t - 1) > 0) & (s >= 0)
        texA[t] = np.where(ok, s, -1).astype(np.int16)
        vA[t] = ok
    texB = [None] * (n - 1) + [idxs[-1].copy()]  # type: ignore[list-item]
    vB = [None] * (n - 1) + [inner_mask(frames[-1])]  # type: ignore[list-item]
    for t in range(n - 2, -1, -1):
        s = fl.sample(texB[t + 1], t, t + 1)
        ok = fl.valid(t, t + 1, maxf) & (fl.sample(vB[t + 1].astype(np.uint8), t, t + 1) > 0) & (s >= 0)
        texB[t] = np.where(ok, s, -1).astype(np.int16)
        vB[t] = ok
    h, wd = frames[0].shape[:2]
    thr = np.tile(BAYER, (h // 4 + 1, wd // 4 + 1))[:h, :wd]
    out: list[np.ndarray] = []
    for t, cur in enumerate(frames):
        tau = t / (n - 1)
        okp = protect(cur, glows[t] if glows else None)
        own = idxs[t]
        ca, cb = texA[t], texB[t]
        pick_b = (thr < tau)
        new = own.copy()
        both = (ca >= 0) & (cb >= 0)
        cand = np.where(both, np.where(pick_b, cb, ca), np.where(ca >= 0, ca, cb))
        lum_p = (pal.astype(np.float32) @ LUM)
        ok = okp & (cand >= 0) & (np.abs(lum_p[np.clip(cand, 0, npal - 1)] - lum(cur)) <= band)
        new[ok] = cand[ok]
        out.append(from_index(new, pal, cur))
    return out


def calmfur(frames: list[np.ndarray], glows: list[np.ndarray] | None, **kw: object) -> list[np.ndarray]:
    kw = dict(kw)
    kw["smooth"] = float(kw.get("smooth") or 1.3)
    return modefilter(frames, glows, **kw)  # type: ignore[arg-type]


def lockmode(frames: list[np.ndarray], glows: list[np.ndarray] | None, **kw: object) -> list[np.ndarray]:
    """e: the flow lock forward, then backward (each drawing agrees with both neighbours), then the temporal mode filter."""
    fk = {k: v for k, v in kw.items() if k in ("maxf", "band", "rare", "fb")}
    fwd = flowlock(frames, glows, **fk)  # type: ignore[arg-type]
    bwd = flowlock(fwd[::-1], glows[::-1] if glows else None, **fk)[::-1]  # type: ignore[arg-type]
    return modefilter(bwd, glows, **kw)  # type: ignore[arg-type]


def sil_img(a: np.ndarray) -> np.ndarray:
    m = (a[..., 3] > 0).astype(np.uint8)
    dt = np.minimum(cv2.distanceTransform(m, cv2.DIST_L2, 3), 10.0) * 25.0
    return np.clip(cv2.GaussianBlur(dt.astype(np.float32), (0, 0), 1.0), 0, 255).astype(np.uint8)


def copy_on_ns(frames: list[np.ndarray], glows: list[np.ndarray] | None, every: int = 2, move_px: float = 2.0, zero: float = 0.5, **_: object) -> list[np.ndarray]:
    """f (the lead's last try): the interior on 2s / 3s with EXACT copies only. The SILHOUETTE flow (alpha only) from this drawing to the last
    KEPT drawing; where it rounds to a 0 px shift, the kept drawing's pixel is copied to the same place (no remap, no blending, no filter: every
    pixel shown is one the model drew); every `every`-th drawing, and any drawing where the body moved more than move_px (the median of the
    flow over the silhouette), is the model's own, whole, and becomes the kept drawing."""
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    dis.setFinestScale(0)
    imgs = [sil_img(a) for a in frames]
    out = [frames[0].copy()]
    k = 0
    since = 0
    for t in range(1, len(frames)):
        cur = frames[t]
        f = dis.calc(imgs[t], imgs[k], None)
        m = cur[..., 3] > 0
        mag = np.hypot(f[..., 0], f[..., 1])
        moved = float(np.median(mag[m])) if m.any() else 0.0
        since += 1
        if since >= every or moved > move_px or t == len(frames) - 1:
            out.append(cur.copy())
            k = t
            since = 0
            continue
        ok = protect(cur, glows[t] if glows else None) & inner_mask(frames[k]) & (np.abs(f[..., 0]) < zero) & (np.abs(f[..., 1]) < zero)
        nxt = cur.copy()
        nxt[ok] = frames[k][ok]
        out.append(nxt)
    return out


def copy2(frames: list[np.ndarray], glows: list[np.ndarray] | None, **kw: object) -> list[np.ndarray]:
    return copy_on_ns(frames, glows, every=2, **{k: v for k, v in kw.items() if k in ("move_px", "zero")})  # type: ignore[arg-type]


def copy3(frames: list[np.ndarray], glows: list[np.ndarray] | None, **kw: object) -> list[np.ndarray]:
    return copy_on_ns(frames, glows, every=3, **{k: v for k, v in kw.items() if k in ("move_px", "zero")})  # type: ignore[arg-type]


CANDS = {"a_flowlock": flowlock, "b_modefilter": modefilter, "c_endwarp": endwarp, "e_lockmode": lockmode, "f2_copy2s": copy2, "f3_copy3s": copy3}


# ---------------------------------------------------------------- guards and numbers
def guards(orig: list[np.ndarray], new: list[np.ndarray], glows: list[np.ndarray] | None) -> dict:
    pal = {tuple(c) for c in palette_of(orig).tolist()}
    bad_alpha = sum(int((o[..., 3] != n[..., 3]).sum()) for o, n in zip(orig, new))
    off = sum(int(len({tuple(c) for c in n[n[..., 3] > 0][:, :3].tolist()} - pal)) for n in new)
    outline_changed = sum(int(((~inner_mask(o)) & (o[..., 3] > 0) & np.any(o[..., :3] != n[..., :3], -1)).sum()) for o, n in zip(orig, new))
    glow_changed = 0
    if glows:
        glow_changed = sum(int(((g[..., 3] > 0) & np.any(o[..., :3] != n[..., :3], -1)).sum()) for o, n, g in zip(orig, new, glows))
    replaced = float(np.mean([(np.any(o != n, -1)).sum() / max(1, (o[..., 3] > 0).sum()) for o, n in zip(orig, new)]))
    cen = max(float(np.abs(np.array(np.where(o[..., 3] > 0)).mean(1) - np.array(np.where(n[..., 3] > 0)).mean(1)).max()) for o, n in zip(orig, new))
    return {"alpha_changed_px": bad_alpha, "off_palette": off, "outline_changed_px": outline_changed, "glow_changed_px": glow_changed,
            "share_replaced": round(replaced, 3), "centroid_move_px": round(cen, 3), "iou": 1.0 if bad_alpha == 0 else 0.0}


def boil_mc(frames: list[np.ndarray], maxf: float = 12.0) -> tuple[float, float]:
    """M2: motion-compensated boil. The flow is made from the SILHOUETTES only (alpha is identical in the input and every candidate, so every
    candidate is measured on the same motion). Per neighbouring pair: the next drawing sampled onto this one along the flow; among interior
    pixels with a back-and-forth-consistent flow, the share whose sampled colour differs AND appears nowhere in this drawing's 3x3 around the
    pixel. Returns (median over pairs, share of interior pixels the flow could compare)."""
    img = []
    for a in frames:
        m = (a[..., 3] > 0).astype(np.uint8)
        dt = np.minimum(cv2.distanceTransform(m, cv2.DIST_L2, 3), 10.0) * 25.0
        img.append(np.clip(cv2.GaussianBlur(dt.astype(np.float32), (0, 0), 1.0), 0, 255).astype(np.uint8))
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    h, w = frames[0].shape[:2]
    gx, gy = np.meshgrid(np.arange(w), np.arange(h))
    gx, gy = gx.astype(np.float32), gy.astype(np.float32)
    vals, cover = [], []
    for t in range(len(frames) - 1):
        a, b = frames[t], frames[t + 1]
        f = dis.calc(img[t], img[t + 1], None)
        g = dis.calc(img[t + 1], img[t], None)
        mx, my = gx + f[..., 0], gy + f[..., 1]
        bx = cv2.remap(g[..., 0], mx, my, cv2.INTER_NEAREST, borderValue=1e3)
        by = cv2.remap(g[..., 1], mx, my, cv2.INTER_NEAREST, borderValue=1e3)
        ok = (np.hypot(f[..., 0], f[..., 1]) < maxf) & (np.hypot(f[..., 0] + bx, f[..., 1] + by) < 1.5)
        wb = cv2.remap(b, mx, my, cv2.INTER_NEAREST, borderValue=0)
        ib = inner_mask(a) & inner_mask(wb) & ok
        if ib.sum() < 50:
            continue
        ch = ib & np.any(wb[..., :3] != a[..., :3], -1)
        near = np.zeros(ib.shape, bool)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                near |= np.all(np.roll(np.roll(a, dy, 0), dx, 1)[..., :3] == wb[..., :3], -1)
        vals.append(float((ch & ~near).sum() / ib.sum()))
        cover.append(float(ib.sum() / max(1, inner_mask(a).sum())))
    return (float(np.median(vals)) if vals else 0.0, float(np.mean(cover)) if cover else 0.0)


def meter(name: str, frames: list[np.ndarray], holds: list[int], kind: str = "motion") -> list[dict]:
    """The Run 46 meter without its rotation scan (the same numbers, minutes faster): both tempos."""
    import fluid_meter as FM  # noqa: E402
    FM._rotated = lambda a, b: 0  # type: ignore[assignment]
    if not getattr(FM, "_memo", False):  # the diff (81 shifts) is asked for the same pair several times: remember it by identity
        raw = FM._diff
        memo: dict[tuple[int, int], float] = {}
        keep: list[np.ndarray] = []

        def _diff_memo(a: np.ndarray, b: np.ndarray) -> float:
            k = (id(a), id(b))
            if k not in memo:
                keep.extend((a, b))
                memo[k] = raw(a, b)
            return memo[k]

        FM._diff = _diff_memo  # type: ignore[assignment]
        FM._memo = True  # type: ignore[attr-defined]
    res = []
    for scale in (1.0, 0.5):
        hs = [max(1, int(round(h * scale))) for h in holds]
        r = FM.measure(name, frames, hs, {"kind": kind, "_seq": ",".join(str(i) for i in range(len(frames)))})
        res.append(r)
    return res


NOMETER = False


def table_row(label: str, frames: list[np.ndarray], holds: list[int], kind: str, base_frames: list[np.ndarray] | None, glows: list[np.ndarray] | None) -> str:
    b = BL.clip_number(frames)
    g = guards(base_frames, frames, glows) if base_frames is not None else {}
    res = meter(label, frames, holds, kind) if not NOMETER else []
    ms = " / ".join(("PASS" if not r.get("fails") else "FAIL " + ",".join(r["fails"])) + f" d/s {r['dps']:.1f} diffmin {r['diff_min']:.1f}" for r in res)
    mc, cov = boil_mc(frames)
    return f"{label:14s} local boil {b:.3f} mc boil {mc:.3f} (compared {cov:.2f}) | {ms} | " + (f"replaced {g['share_replaced']} off-pal {g['off_palette']} outline {g['outline_changed_px']} glow {g['glow_changed_px']} alpha {g['alpha_changed_px']} centroid {g['centroid_move_px']}" if g else "(input)")


def save_sheet(path: Path, sets: dict[str, list[np.ndarray]], idx: list[int], scale: int = 3, crop: tuple[int, int, int, int] | None = None) -> None:
    from PIL import ImageDraw
    rows = []
    for name, fr in sets.items():
        ims = []
        for i in idx:
            a = fr[i] if crop is None else fr[i][crop[1]:crop[3], crop[0]:crop[2]]
            ims.append(np.array(Image.fromarray(a).resize((a.shape[1] * scale, a.shape[0] * scale), Image.NEAREST)))
        rows.append((name, np.concatenate(ims, 1)))
    hh = rows[0][1].shape[0]
    sh = Image.new("RGBA", (rows[0][1].shape[1], len(rows) * (hh + 12)), (38, 46, 74, 255))
    d = ImageDraw.Draw(sh)
    for r, (name, a) in enumerate(rows):
        sh.alpha_composite(Image.fromarray(a), (0, r * (hh + 12) + 12))
        d.text((4, r * (hh + 12)), name + "  drawings " + ",".join(map(str, idx)), fill=(255, 255, 255, 255))
    path.parent.mkdir(parents=True, exist_ok=True)
    sh.convert("RGB").save(path)


def save_gif(path: Path, sets: dict[str, list[np.ndarray]], holds: list[int], scale: int = 2, bg=(38, 46, 74), crop: tuple[int, int, int, int] | None = None) -> None:
    """A moving 1x-in-time comparison: the candidates side by side, each drawing shown for its real ticks (16.7 ms each, GIF rounds to 10 ms)."""
    names = list(sets)
    n = len(sets[names[0]])
    frames = []
    durs = []
    for i in range(n):
        tiles = []
        for nm in names:
            a = sets[nm][i] if crop is None else sets[nm][i][crop[1]:crop[3], crop[0]:crop[2]]
            im = Image.new("RGBA", (a.shape[1], a.shape[0]), bg + (255,))
            im.alpha_composite(Image.fromarray(a))
            tiles.append(np.array(im.resize((im.width * scale, im.height * scale), Image.NEAREST).convert("RGB")))
        frames.append(Image.fromarray(np.concatenate(tiles, 1)))
        durs.append(max(20, int(round(holds[i] * 1000 / 60 / 10)) * 10))
    path.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=durs, loop=0, optimize=False)


# ---------------------------------------------------------------- inputs
def load_strip(png: Path, cw: int, ch: int) -> list[np.ndarray]:
    a = np.array(Image.open(png).convert("RGBA"))
    return [a[:ch, i * cw:(i + 1) * cw].copy() for i in range(a.shape[1] // cw)]


def no_harm(orig: list[np.ndarray], new: list[np.ndarray], slack: float = 0.3, rounds: int = 3) -> tuple[list[np.ndarray], int]:
    """A candidate must not make a neighbour pair LESS alike in silhouette-and-colour terms than the model's own pair (the meter's diff, in %):
    a drawing whose pair with its predecessor grew by more than `slack` points over the input's is put back to the input's drawing."""
    import fluid_meter as FM  # noqa: E402
    out = [a.copy() for a in new]
    reverted = 0
    base = [FM._diff(orig[i], orig[i + 1]) for i in range(len(orig) - 1)]
    for _ in range(rounds):
        bad = []
        for i in range(len(out) - 1):
            d = FM._diff(out[i], out[i + 1])
            if (d > base[i] + slack or (d > FM.DIFF_POP and base[i] <= FM.DIFF_POP)) and i + 1 not in (0, len(out) - 1):
                bad.append(i + 1)
        if not bad:
            break
        for i in bad:
            out[i] = orig[i].copy()
            reverted += 1
    return out, reverted


def run(label: str, frames: list[np.ndarray], holds: list[int], kind: str, glows: list[np.ndarray] | None, out: Path, opts: dict) -> dict[str, list[np.ndarray]]:
    kw = {"w": int(opts.get("w", 2)), "k": int(opts.get("k", 6)), "maxf": float(opts.get("maxf", 12)), "band": float(opts.get("band", 90)), "smooth": float(opts.get("smooth", 0))}
    sets: dict[str, list[np.ndarray]] = {"0_input": frames}
    print(table_row("0_input", frames, holds, kind, None, glows))
    only = opts.get("only", "").split(",") if opts.get("only") else None
    for name, fn in CANDS.items():
        if only and not any(name.startswith(o) for o in only):
            continue
        res = fn(frames, glows, **kw)
        rv = 0
        if "noharm" in opts:
            res, rv = no_harm(frames, res)
        if rv:
            print(f"   ({name}: {rv} drawing(s) put back by the no-harm guard)")
        sets[name] = res
        print(table_row(name, res, holds, kind, frames, glows))
    return sets


def main(argv: list[str]) -> int:
    pos = [a for a in argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    global NOMETER
    NOMETER = "nometer" in opts
    out = Path(opts.get("out", str(ROOT / "proofs/r47/a/boil")))
    if not pos:
        print(__doc__)
        return 1
    if pos[0] == "rimefang":
        clip = pos[1]
        d = ROOT / "assets/bosses/rimefang_r46"
        meta = json.loads((d / f"{clip}.json").read_text(encoding="utf-8"))
        cw, ch = meta["cell"]
        frames = load_strip(d / f"{clip}.png", cw, ch)
        holds = meta["holds"]
        kind = meta.get("kind", "motion")
        sets = run(clip, frames, holds, kind, None, out / clip, opts)
        pid = [0, len(frames) // 4, len(frames) // 2, 3 * len(frames) // 4, len(frames) - 1]
        save_sheet(out / clip / "sheet_cands.png", sets, pid, 2)
        save_gif(out / clip / "compare.gif", sets, holds, 2)
        for nm, fr in sets.items():
            Image.fromarray(np.concatenate(fr, 1)).save(out / clip / f"{nm}.png")
        return 0
    if pos[0] == "seg":
        sys.path.insert(0, str(ROOT / "tools/r47"))
        import clean_desire as CD  # noqa: E402
        seg = Path(pos[1])
        cells, glows, meta = CD.sequence_cells(seg)
        holds = meta["holds"]
        kind = meta.get("kind", "motion")
        sets = run(meta["id"], cells, holds, kind, glows, out / meta["id"], opts)
        pid = list(range(0, len(cells), max(1, len(cells) // 6)))[:7]
        save_sheet(out / meta["id"] / "sheet_cands.png", sets, pid, 2, crop=(10, 0, 160, 128))
        save_gif(out / meta["id"] / "compare.gif", sets, holds, 2, crop=(10, 0, 160, 128))
        for nm, fr in sets.items():
            Image.fromarray(np.concatenate(fr, 1)).save(out / meta["id"] / f"{nm}.png")
        return 0
    if pos[0] == "strip":
        cw, ch = int(pos[2]), int(pos[3])
        frames = load_strip(Path(pos[1]), cw, ch)
        holds = [int(h) for h in pos[4].split(",")] if len(pos) > 4 else [4] * len(frames)
        run(Path(pos[1]).stem, frames, holds, opts.get("kind", "motion"), None, out / Path(pos[1]).stem, opts)
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
