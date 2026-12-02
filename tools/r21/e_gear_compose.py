"""Run 21 lane E (item 5): compose the hero's body drawings with the Seraph Wings layer at the back socket, offline (no Godot), the way
PaperDoll.update_layers pins it: wing cell `cell_i`, root pixel on the drawing's back socket. Also measures, per drawing:
  wing gap   the Chebyshev distance from the wing's opaque pixels to his body's opaque pixels (0 = touching)
  root reach how many wing pixels lie within 2 px of his body (a thin root reads as floating)
  boots      the Ember Greaves dye region: the boot-region pixels on his body vs boot-coloured pixels just outside the region (unpainted)
             and region pixels on empty cells (paint off the boot)
  python tools/r21/e_gear_compose.py --sheet out.png clip:i[:wingcell[:dx,dy]] ...
  python tools/r21/e_gear_compose.py --measure
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets" / "approved" / "hero_pl"
DATA = ROOT / "data" / "anim" / "hero_pl"
SOCK = DATA / "sockets"
WING = json.loads((DATA / "gear" / "seraph_wings.json").read_text(encoding="utf-8"))
WPNG = np.array(Image.open(str(ROOT / WING["png"].replace("res://", ""))).convert("RGBA"))
BOOT = (0xE0, 0x31, 0x4A)

_sock = {}
for f in SOCK.glob("*_sockets.json"):
    d = json.loads(f.read_text(encoding="utf-8"))
    for k, s in d.get("strips", {}).items():
        _sock[s.get("mask", "").replace("masks/", "").replace(".png", "")] = s


def strip(clip):
    p = ART / f"{clip}.png"
    return np.array(Image.open(p).convert("RGBA")) if p.exists() else None


def drawing(clip, i):
    s = _sock.get(clip)
    im = strip(clip)
    if s is None or im is None:
        return None
    cw, ch = s.get("cell", [64, 64])
    if (i + 1) * cw > im.shape[1]:
        return None
    return im[:ch, i * cw:(i + 1) * cw], s["drawings"][i] if i < len(s["drawings"]) else {}, (cw, ch)


def wing_cell(c):
    cw, ch = WING["cell"]
    return WPNG[:ch, c * cw:(c + 1) * cw]


def compose(clip, i, wc, dx=0, dy=0, pad=24):
    d = drawing(clip, i)
    if d is None:
        return None, None
    body, socks, (cw, ch) = d
    back = socks.get("back")
    W, H = cw + 2 * pad + 40, ch + 2 * pad
    can = np.zeros((H, W, 4), np.uint8)
    ox, oy = pad + 30, pad
    wing = wing_cell(wc)
    if back is not None:
        rx, ry = WING["root"]
        wx, wy = ox + back[0] - rx + dx, oy + back[1] - ry + dy
        wh, ww = wing.shape[:2]
        for y in range(wh):
            for x in range(ww):
                if wing[y, x, 3] == 255 and 0 <= wy + y < H and 0 <= wx + x < W:
                    can[wy + y, wx + x] = wing[y, x]
    bm = body[:, :, 3] == 255
    can[oy:oy + ch, ox:ox + cw][bm] = body[bm]
    return can, (ox, oy, back)


def sheet(specs, out, scale=3, label=None):
    tiles = []
    for sp in specs:
        p = sp.split(":")
        clip, i = p[0], int(p[1])
        wc = int(p[2]) if len(p) > 2 else 6
        dx, dy = (int(v) for v in p[3].split(",")) if len(p) > 3 else (0, 0)
        im, _ = compose(clip, i, wc, dx, dy)
        if im is not None:
            ys, xs = np.where(im[:, :, 3] == 255)
            tiles.append(im[max(0, ys.min() - 2):ys.max() + 3, max(0, xs.min() - 2):xs.max() + 3])
    h = max(t.shape[0] for t in tiles)
    row = np.zeros((h, sum(t.shape[1] for t in tiles), 4), np.uint8)
    x = 0
    for t in tiles:
        row[:t.shape[0], x:x + t.shape[1]] = t
        x += t.shape[1]
    bg = np.zeros_like(row)
    bg[:, :] = (27, 31, 51, 255)
    a = row[:, :, 3:4] == 255
    img = np.where(a, row, bg)
    Image.fromarray(img.astype(np.uint8)).resize((img.shape[1] * scale, img.shape[0] * scale), Image.NEAREST).save(out)


def boots(clip):
    s = _sock.get(clip)
    im = strip(clip)
    mp = ART / "masks" / f"{clip}.png"
    if s is None or im is None or not mp.exists():
        return None
    m = np.array(Image.open(mp).convert("RGBA"))
    reg = (m[:, :, 0] == BOOT[0]) & (m[:, :, 1] == BOOT[1]) & (m[:, :, 2] == BOOT[2]) & (m[:, :, 3] == 255)
    op = im[:, :, 3] == 255
    painted = reg & op
    off = reg & ~op
    cols = {tuple(c) for c in im[painted][:, :3].tolist()}
    near = np.zeros_like(reg)
    for ddy in (-1, 0, 1):
        for ddx in (-1, 0, 1):
            near |= np.roll(np.roll(reg, ddy, 0), ddx, 1)
    cand = near & op & ~reg
    miss = np.array([tuple(c) in cols for c in im[cand][:, :3].tolist()], bool) if cand.any() else np.zeros(0, bool)
    return int(painted.sum()), int(off.sum()), int(miss.sum())


if __name__ == "__main__":
    if sys.argv[1] == "--sheet":
        sheet(sys.argv[3:], sys.argv[2])
    elif sys.argv[1] == "--boots":
        tot = [0, 0, 0]
        worst = []
        for clip in sys.argv[2:] if len(sys.argv) > 2 else sorted(_sock):
            r = boots(clip)
            if r is None:
                continue
            for k in range(3):
                tot[k] += r[k]
            if r[0] + r[2]:
                worst.append((r[2] / (r[0] + r[2]), clip, r))
        worst.sort(reverse=True)
        print("R21E BOOTS painted %d, paint off the boot %d, unpainted boot-coloured pixels next to the region %d -> coverage %.1f%%" % (
            tot[0], tot[1], tot[2], 100.0 * tot[0] / max(1, tot[0] + tot[2])))
        for w in worst[:12]:
            print("   %5.1f%% unpainted %s %s" % (100 * w[0], w[1], w[2]))


LEATHER = (0x9C, 0x6A, 0x42)
COAT = (0x5B, 0x47, 0xC9)
TROUSERS = (0x14, 0x80, 0x8A)
BOOT_TOP = 17  # px above the feet (the clip's anchor row): a leather patch wholly below this line is a boot (the bag and belt sit higher)
BOOT_MAX = 48  # px: a boot patch is never bigger than this


SKIP = {"swing"}  # the rope swing's mask already puts its boot region on the coat: left alone


def grow_boots(m, cw, ch, anchor_y):
    """Run 21 E (the same rule as PaperDoll.grow_boot_region): the mask's leather patches (4-connected) below the knee line of each
    drawing, of boot size, join the boots region. Returns a new mask and the number of pixels added."""
    out = m.copy()
    added = 0
    lea = (m[:, :, 0] == LEATHER[0]) & (m[:, :, 1] == LEATHER[1]) & (m[:, :, 2] == LEATHER[2]) & (m[:, :, 3] == 255)
    H, W = lea.shape
    seen = np.zeros_like(lea)
    for y0 in range(H):
        for x0 in range(W):
            if not lea[y0, x0] or seen[y0, x0]:
                continue
            st = [(y0, x0)]
            seen[y0, x0] = True
            comp = []
            while st:
                y, x = st.pop()
                comp.append((y, x))
                for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H and 0 <= xx < W and lea[yy, xx] and not seen[yy, xx] and xx // cw == x0 // cw:
                        seen[yy, xx] = True
                        st.append((yy, xx))
            top = min(p[0] for p in comp) % ch
            coat = any(0 <= y + dy < H and 0 <= x + dx < W and tuple(m[y + dy, x + dx, :3]) == COAT
                       for y, x in comp for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)))  # the bag hangs on the coat; a boot never touches it
            legs = any(0 <= y + dy < H and 0 <= x + dx < W and tuple(m[y + dy, x + dx, :3]) == TROUSERS
                       for y, x in comp for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)))  # a boot sits on a trouser leg
            if top >= anchor_y - BOOT_TOP and len(comp) <= BOOT_MAX and not coat and legs:
                for y, x in comp:
                    out[y, x] = (BOOT[0], BOOT[1], BOOT[2], 255)
                added += len(comp)
    return out, added


def _ramp(name):
    p = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))["ramps"][name]
    return [tuple(int(h.lstrip("#")[k:k + 2], 16) for k in (0, 2, 4)) for h in p]


def dyed(clip, i, grow, ramp="umbra", sole=True):
    """The drawing with the boots dye as PaperDoll.dye_image bakes it (per strip: the region's source colours sorted by luminance onto
    the ramp; `sole` = the lowest pixel of each column lit with the ramp's top colour)."""
    s = _sock[clip]
    cw, ch = s.get("cell", [64, 64])
    im = strip(clip)
    m = np.array(Image.open(ART / "masks" / f"{clip}.png").convert("RGBA"))
    if grow and clip not in SKIP:
        m, _ = grow_boots(m, cw, ch, json.loads((DATA / f"{clip}.json").read_text(encoding="utf-8"))["anchor"][1])
    reg = (m[:, :, 0] == BOOT[0]) & (m[:, :, 1] == BOOT[1]) & (m[:, :, 2] == BOOT[2]) & (m[:, :, 3] == 255)
    rmp = _ramp(ramp)
    src = sorted({tuple(c) for c in im[reg][:, :3].tolist()}, key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
    lut = {c: rmp[round(j * (len(rmp) - 1) / max(1, len(src) - 1))] for j, c in enumerate(src)}
    out = im.copy()
    ys, xs = np.where(reg)
    for y, x in zip(ys, xs):
        c = lut[tuple(im[y, x, :3])]
        if sole and (y + 1 >= reg.shape[0] or not reg[y + 1, x]):
            c = rmp[-1]
        out[y, x, :3] = c
        out[y, x, 3] = 255
    return out[:ch, i * cw:(i + 1) * cw]


def gear_tile(clip, i, wc, grow, dy=0, pad=24):
    s = _sock[clip]
    cw, ch = s.get("cell", [64, 64])
    body = dyed(clip, i, grow)
    back = s["drawings"][i].get("back") if i < len(s["drawings"]) else None
    W, H = cw + 2 * pad + 40, ch + 2 * pad
    can = np.zeros((H, W, 4), np.uint8)
    ox, oy = pad + 30, pad
    if back is not None:
        wing = wing_cell(wc)
        rx, ry = WING["root"]
        wx, wy = ox + back[0] - rx, oy + back[1] - ry + dy
        wh, ww = wing.shape[:2]
        sub = can[max(0, wy):wy + wh, max(0, wx):wx + ww]
        w2 = wing[max(0, -wy):max(0, -wy) + sub.shape[0], max(0, -wx):max(0, -wx) + sub.shape[1]]
        a = w2[:, :, 3] == 255
        sub[a] = w2[a]
    bm = body[:, :, 3] == 255
    can[oy:oy + ch, ox:ox + cw][bm] = body[bm]
    return can, oy + json.loads((DATA / f"{clip}.json").read_text(encoding="utf-8"))["anchor"][1]


def gear_sheet(out, rows, scale=2):
    """rows: [(label, [(clip, i, wingcell, grow, dy), ...])]; tiles aligned on the feet."""
    from PIL import ImageDraw
    built = []
    for label, specs in rows:
        built.append((label, [gear_tile(*sp) for sp in specs]))
    tw, th, foot = 96, 96, 80
    lw = 70
    W = lw + max(len(t) for _, t in built) * (tw + 2)
    H = len(built) * (th + 4)
    can = np.zeros((H, W, 4), np.uint8)
    can[:, :] = (12, 14, 24, 255)
    for r, (label, tiles) in enumerate(built):
        for k, (t, fy) in enumerate(tiles):
            x0 = lw + k * (tw + 2)
            y0 = r * (th + 4)
            can[y0:y0 + th, x0:x0 + tw] = (27, 31, 51, 255)
            can[y0 + foot, x0:x0 + tw] = (58, 63, 92, 255)
            ys, xs = np.where(t[:, :, 3] == 255)
            cx = (t.shape[1]) // 2
            for y, x in zip(ys, xs):
                yy, xx = y0 + foot - fy + y, x0 + tw // 2 - cx + x
                if y0 <= yy < y0 + th and x0 <= xx < x0 + tw:
                    can[yy, xx] = t[y, x]
    im = Image.fromarray(can).resize((W * scale, H * scale), Image.NEAREST)
    d = ImageDraw.Draw(im)
    for r, (label, _) in enumerate(built):
        d.text((4, r * (th + 4) * scale + 20), label, fill=(230, 230, 240))
    im.save(out)
