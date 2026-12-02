"""Run 39 U (copy of tools/r38u/u_clip_pack.py): pack the recorder's frames (proofs/r39/u/clips/<id>/f###.png, native windows of any size up to 185 x 100) into assets/ui/r38/clips/<id>.png (a horizontal strip) and merge data/tree_clips_r38.json.
    python tools/r39u/u_clip_pack.py [clips dir] [id,id]"""
import json, os, sys, glob
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "proofs", "r39", "u", "clips")
dst = os.path.join(ROOT, "assets", "ui", "r38", "clips")
os.makedirs(dst, exist_ok=True)
jpath = os.path.join(ROOT, "data", "tree_clips_r38.json")
info = json.load(open(jpath, encoding="utf-8")) if os.path.exists(jpath) else {}
_full = sorted(glob.glob(os.path.join(src, "*", "full000.png")))
CLEAR = Image.open(_full[0]).convert("RGB").getpixel((639, 2)) if _full else (13, 13, 26)  # the stage's flat clear colour (the top right of a full frame is bare)
BANDS = [(0x44, 0x30, 0x60), (0x4f, 0x38, 0x66), (0x5b, 0x3d, 0x6e), (0x68, 0x44, 0x72), (0x77, 0x4a, 0x78)]  # art/palette.json yard biome: a mid-tone painted wall, hard bands


def paint(im: Image.Image) -> Image.Image:
    """The lab's flat clear colour (connected to the frame's edge) becomes the painted wall; everything else (hero, floor, dummy, effects) is untouched."""
    w, h = im.size
    px = im.load()
    bg = CLEAR
    def near(c): return abs(c[0] - bg[0]) <= 2 and abs(c[1] - bg[1]) <= 2 and abs(c[2] - bg[2]) <= 2
    seen = set()
    stack = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    out = im.copy()
    op = out.load()
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or not (0 <= x < w and 0 <= y < h) or not near(px[x, y]):
            continue
        seen.add((x, y))
        op[x, y] = BANDS[min(len(BANDS) - 1, y * len(BANDS) // h)]
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    return out


only = sys.argv[2].split(",") if len(sys.argv) > 2 else []
for d in sorted(glob.glob(os.path.join(src, "*"))):
    if not os.path.isdir(d):
        continue
    cid = os.path.basename(d)
    if only and cid not in only:
        continue
    fs = sorted(glob.glob(os.path.join(d, "f[0-9][0-9][0-9].png")))
    if len(fs) < 4:
        continue
    lift = [i for i in range(256)]  # the backdrop is lit now: no lift  # the lab is dark: a gamma lift (a point operation, no colours of its own) so a 96 px clip reads in the panel
    ims = [paint(Image.open(f).convert("RGB").point(lift * 3)) for f in fs]
    w, h = ims[0].size
    strip = Image.new("RGB", (w * len(ims), h))
    for i, im in enumerate(ims):
        strip.paste(im, (i * w, 0))
    strip.save(os.path.join(dst, cid + ".png"), optimize=True)
    info[cid] = {"frames": len(ims), "fps": 12, "w": w, "h": h}
json.dump(dict(sorted(info.items())), open(jpath, "w", encoding="utf-8", newline="\n"), indent=1)
print(len(info), "clips in", jpath)
