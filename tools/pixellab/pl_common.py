"""Shared helpers for the PixelLab hero pipeline (Run 05, lane A): palette, OKLab snap, blobs, frame IO.

Nothing here runs in the game. Frames are numpy uint8 RGBA arrays (h, w, 4).
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
IDLE_KEY = ROOT / "assets" / "wip" / "hero_pixellab" / "src" / "hero_idle_64.png"
CANVAS_W, CANVAS_H = 128, 96
BASELINE_Y = 91   # feet row on the 128x96 attack canvas (4 px margin below)
PIVOT_X = 48      # hero centre line on the attack canvas (room for a long blade in front)
ALPHA_CUT = 128


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def load_master() -> np.ndarray:
    """The 48 master colours of art/palette.json as (48, 3) uint8."""
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    return np.array([hex_to_rgb(m["hex"]) for m in pal["master"]], dtype=np.uint8)


HERO_EXTRA = ("#efb893", "#c07a62", "#f4eee0", "#b8a58a")  # skin light/mid, highlight white, bone tan: face, hands, blade, bandage


def hero_palette(min_share: float = 0.003) -> np.ndarray:
    """The hero's own colours inside the 48-colour master: what the idle key (and the long-sword state) snap to, plus a few
    highlights. Snapping a take onto THIS subset (not all 48) keeps it from drifting (PixelLab skeleton takes drift to wine red)."""
    master = load_master()
    keep: set[int] = set()
    for p in (IDLE_KEY, IDLE_KEY.parent.parent / "base" / "east_longsword.png"):
        if not p.exists():
            continue
        f = np.array(Image.open(p).convert("RGBA"))
        idx = snap_index(f, master)
        c = np.bincount(idx[idx >= 0], minlength=len(master)).astype(float)
        keep |= {int(i) for i in np.where(c / max(c.sum(), 1) >= min_share)[0]}
    for h in HERO_EXTRA:
        rgb = hex_to_rgb(h)
        keep.add(int(np.argmin(np.abs(master.astype(int) - np.array(rgb)).sum(axis=1))))
    return master[sorted(keep)]


def srgb_to_oklab(rgb: np.ndarray) -> np.ndarray:
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    r, g, b = lin[..., 0], lin[..., 1], lin[..., 2]
    l = np.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    m = np.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = np.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return np.stack([0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                     1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                     0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s], axis=-1)


def oklab_to_srgb(lab: np.ndarray) -> np.ndarray:
    L, a, b = lab[..., 0], lab[..., 1], lab[..., 2]
    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    lin = np.clip(np.stack([r, g, bl], axis=-1), 0, 1)
    c = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(lin, 1 / 2.4) - 0.055)
    return np.clip(np.round(c * 255), 0, 255).astype(np.uint8)


BLADE_L = 0.75  # OKLab lightness above which a pixel is blade / highlight and is left alone by the colour match


def colour_stats(frames: list[np.ndarray]) -> tuple[np.ndarray, np.ndarray]:
    labs = []
    for f in frames:
        op = f[..., 3] >= ALPHA_CUT
        lab = srgb_to_oklab(f[..., :3])[op]
        labs.append(lab[lab[:, 0] < BLADE_L])
    lab = np.concatenate(labs)
    return lab.mean(axis=0), lab.std(axis=0) + 1e-6


def colour_match(frames: list[np.ndarray], ref: list[np.ndarray], strength: float = 1.0) -> list[np.ndarray]:
    """Reinhard colour transfer in OKLab, ONE transform for the whole clip (so frames stay consistent with each other):
    the clip's body colours (blade and highlights excluded) get the mean and spread of the reference's body colours.
    PixelLab clips come back a little lighter or redder than the key they started from; this undoes it before the snap."""
    mu_s, sd_s = colour_stats(frames)
    mu_r, sd_r = colour_stats(ref)
    out = []
    for f in frames:
        lab = srgb_to_oklab(f[..., :3])
        body = (f[..., 3] >= ALPHA_CUT) & (lab[..., 0] < BLADE_L)
        new = (lab - mu_s) / sd_s * sd_r + mu_r
        lab2 = np.where(body[..., None], lab + strength * (new - lab), lab)
        g = f.copy()
        rgb = oklab_to_srgb(lab2)
        g[..., :3] = np.where(body[..., None], rgb, f[..., :3])
        out.append(g)
    return out


def cloth_level_match(frames: list[np.ndarray], ref: list[np.ndarray], strength: float = 1.0, quantile: bool = False) -> list[np.ndarray]:
    """Lightness-only transfer for the CLOTH (and hair) pixels of a whole clip (A-s2): chroma below 0.06 and not blade-light. One shift and
    one spread for all frames, so the shading inside a clip stays consistent, and the jacket gets the same night / dusk / slate mix as the idle key.
    Warm pixels (leather, skin, gold, lining) are left alone: the take's warm drift is handled by snap_hero's warm ramp. Some long-sword takes
    come back flatter (almost all jacket pixels one lightness) than the idle key; the snap then puts them on one ramp step."""
    def cloth_L(fs: list[np.ndarray]) -> np.ndarray:
        out = []
        for f in fs:
            lab = srgb_to_oklab(f[..., :3])
            op = f[..., 3] >= ALPHA_CUT
            ch = np.hypot(lab[..., 1], lab[..., 2])
            out.append(lab[..., 0][op & (lab[..., 0] < BLADE_L) & (ch < 0.06)])
        return np.concatenate(out)

    src, dst = cloth_L(frames), cloth_L(ref)
    mu_s, sd_s, mu_r, sd_r = float(src.mean()), float(src.std()) + 1e-6, float(dst.mean()), float(dst.std()) + 1e-6
    src_sorted = np.sort(src)
    qs = np.linspace(0.0, 1.0, 257)
    src_q, dst_q = np.quantile(src, qs), np.quantile(dst, qs)

    def mapper(L: np.ndarray) -> np.ndarray:
        """Rank-preserving: the clip's k-th lightest cloth pixel gets the lightness of the idle key's k-th (histogram matching, one curve for the whole clip)."""
        if not quantile:
            return (L - mu_s) / sd_s * sd_r + mu_r
        return np.interp(L, src_q, dst_q)

    res = []
    for f in frames:
        lab = srgb_to_oklab(f[..., :3])
        ch = np.hypot(lab[..., 1], lab[..., 2])
        cloth = (f[..., 3] >= ALPHA_CUT) & (lab[..., 0] < BLADE_L) & (ch < 0.06)
        new_L = mapper(lab[..., 0])
        lab2 = lab.copy()
        lab2[..., 0] = np.where(cloth, lab[..., 0] + strength * (new_L - lab[..., 0]), lab[..., 0])
        g = f.copy()
        rgb = oklab_to_srgb(lab2)
        g[..., :3] = np.where(cloth[..., None], rgb, f[..., :3])
        res.append(g)
    return res


def hard_alpha(f: np.ndarray) -> np.ndarray:
    out = f.copy()
    op = out[..., 3] >= ALPHA_CUT
    out[..., 3] = np.where(op, 255, 0)
    out[~op, :3] = 0
    return out


def snap_index(f: np.ndarray, master: np.ndarray) -> np.ndarray:
    """Index of the nearest master colour (OKLab) per pixel; -1 where transparent."""
    lab_m = srgb_to_oklab(master)
    lab = srgb_to_oklab(f[..., :3])
    d = np.linalg.norm(lab[..., None, :] - lab_m[None, None, :, :], axis=-1)
    idx = np.argmin(d, axis=-1)
    return np.where(f[..., 3] >= ALPHA_CUT, idx, -1)


CLOTH_HEX = ("#1a1526", "#23202b", "#2e2742", "#4a4e5c")   # night, char, dusk, slate: the hero's cloth and hair ramp, dark to light
WARM_HEX = ("#3b221f", "#6b4230", "#9c6a42", "#b08d57", "#7a3f48", "#c07a62", "#efb893", "#b8a58a", "#5a1e2e")
LIGHT_HEX = ("#d9cbb0", "#f4eee0")
CLOTH_LIFT = 0.05  # OKLab lightness added before the cloth ramp lookup: the night/dusk jacket vanished against the dark lab (readability, Run 05 A-s1). ON since A-s2 (main default YES, GG can overrule): set 0.0 to flip back, then re-run assemble.py on every recipe


def _nearest_in(lab: np.ndarray, hexes: tuple[str, ...]) -> np.ndarray:
    pal = np.array([hex_to_rgb(h) for h in hexes], dtype=np.uint8)
    d = np.linalg.norm(lab[..., None, :] - srgb_to_oklab(pal)[None, None], axis=-1)
    return pal[np.argmin(d, axis=-1)]


def snap_hero(f: np.ndarray, lift: float | None = None) -> np.ndarray:
    """Snap onto the hero subset of the master by KIND of colour, not by nearest in 3-D: a brownish-grey jacket that sits on the
    border between dusk and wine in OKLab must stay cloth (PixelLab drew it a hair redder than the idle key and the plain nearest-
    colour snap turned the whole jacket maroon). Kinds: light (blade, bandage, highlights) -> ivory/white; warm (leather, skin, gold,
    the red lining: chroma >= 0.06) -> the nearest warm colour; everything else (cloth, hair) -> the cloth ramp by lightness."""
    f = hard_alpha(f)
    lab = srgb_to_oklab(f[..., :3])
    L = lab[..., 0]
    chroma = np.hypot(lab[..., 1], lab[..., 2])
    cloth_pal = np.array([hex_to_rgb(h) for h in CLOTH_HEX], dtype=np.uint8)
    cloth_L = srgb_to_oklab(cloth_pal)[:, 0]
    mids = (cloth_L[:-1] + cloth_L[1:]) / 2
    cloth = cloth_pal[np.clip(np.searchsorted(mids, L + (CLOTH_LIFT if lift is None else lift)), 0, len(CLOTH_HEX) - 1)]
    warm = _nearest_in(lab, WARM_HEX)
    light = _nearest_in(lab, LIGHT_HEX)
    out_rgb = np.where((L >= BLADE_L)[..., None], light, np.where((chroma >= 0.06)[..., None], warm, cloth))
    out = np.zeros_like(f)
    op = f[..., 3] == 255
    out[op, :3] = out_rgb[op]
    out[op, 3] = 255
    return out


def snap_frame(f: np.ndarray, master: np.ndarray) -> np.ndarray:
    f = hard_alpha(f)
    idx = snap_index(f, master)
    out = np.zeros_like(f)
    op = idx >= 0
    out[op, :3] = master[idx[op]]
    out[op, 3] = 255
    return out


def label_blobs(mask: np.ndarray, grow: int = 1) -> tuple[np.ndarray, int]:
    """8-connected labelling of mask after dilating by `grow` px (so a 1-px gap does not split a sprite).
    Returns (labels of the ORIGINAL pixels, count). Labels start at 1; background 0."""
    h, w = mask.shape
    m = mask.copy()
    if grow > 0:
        pad = np.pad(mask, grow)
        m = np.zeros_like(mask)
        for dy in range(-grow, grow + 1):
            for dx in range(-grow, grow + 1):
                m |= pad[grow + dy:grow + dy + h, grow + dx:grow + dx + w]
    lab = np.zeros((h, w), dtype=np.int32)
    n = 0
    for y in range(h):
        for x in range(w):
            if m[y, x] and lab[y, x] == 0:
                n += 1
                stack = [(y, x)]
                lab[y, x] = n
                while stack:
                    cy, cx = stack.pop()
                    for ny in range(max(0, cy - 1), min(h, cy + 2)):
                        for nx in range(max(0, cx - 1), min(w, cx + 2)):
                            if m[ny, nx] and lab[ny, nx] == 0:
                                lab[ny, nx] = n
                                stack.append((ny, nx))
    lab[~mask] = 0
    return lab, n


def keep_largest_blob(f: np.ndarray, grow: int = 1) -> tuple[np.ndarray, int]:
    """Drop every opaque blob but the largest (strips baked smear specks). Returns (frame, pixels removed)."""
    mask = f[..., 3] == 255
    lab, n = label_blobs(mask, grow)
    if n <= 1:
        return f, 0
    sizes = np.bincount(lab.ravel())[1:]
    keep = int(np.argmax(sizes)) + 1
    out = f.copy()
    drop = mask & (lab != keep)
    out[drop] = 0
    return out, int(drop.sum())


def bbox(f: np.ndarray) -> tuple[int, int, int, int] | None:
    ys, xs = np.where(f[..., 3] == 255)
    if len(ys) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def load_frames(paths: list[Path]) -> list[np.ndarray]:
    return [np.array(Image.open(p).convert("RGBA")) for p in paths]


def save_frames(frames: list[np.ndarray], out_dir: Path, stem: str = "f") -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    paths = []
    for i, f in enumerate(frames):
        p = out_dir / f"{stem}{i:02d}.png"
        Image.fromarray(f, "RGBA").save(p)
        paths.append(p)
    return paths


def feet_rows(f: np.ndarray, depth: int = 4) -> tuple[np.ndarray, np.ndarray]:
    """(xs, ys) of the opaque pixels in the bottom `depth` rows of the figure (the boots)."""
    ys, xs = np.where(f[..., 3] == 255)
    low = ys >= ys.max() - depth + 1
    return xs[low], ys[low]


def rear_foot_x(f: np.ndarray) -> float:
    """x centre of the REAR boot: the leftmost cluster of the bottom rows (the hero faces right). Clusters split at a gap of 3 px or more.
    The rear foot stays planted in a lunge, so aligning every drawing on it keeps the feet from sliding while the front foot steps."""
    xs, _ = feet_rows(f)
    xs = np.sort(np.unique(xs))
    end = len(xs)
    for i in range(1, len(xs)):
        if xs[i] - xs[i - 1] >= 3:
            end = i
            break
    return float(xs[:end].mean())


def front_foot_x(f: np.ndarray) -> float:
    xs, _ = feet_rows(f)
    xs = np.sort(np.unique(xs))
    start = 0
    for i in range(len(xs) - 1, 0, -1):
        if xs[i] - xs[i - 1] >= 3:
            start = i
            break
    return float(xs[start:].mean())
