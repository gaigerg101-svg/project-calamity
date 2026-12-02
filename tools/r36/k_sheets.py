"""Run 36 K: contact sheets + GIFs from a k_play wings capture (frames/f###.png, native-pixel crops around the hero).
    python tools/r36/k_sheets.py <capture dir> [label]
beat_3x.png: one 16-tick beat (every tick, 4 x 4); rise_3x.png: 12 frames across the rise; glide_3x.png: 8 frames of the glide; wings.gif: take-off to landing (every 2nd tick)."""
import glob, os, re, sys
from PIL import Image, ImageDraw

d = sys.argv[1].rstrip("/\\") + "/"
label = sys.argv[2] if len(sys.argv) > 2 else ""
notes = open(d + "notes.txt").read().splitlines()
state = {}
for l in notes:
    m = re.match(r"f(\d+) state=(\w+) flying=(\w+) gliding=(\w+)", l)
    if m:
        state[int(m.group(1))] = (m.group(3) == "true", m.group(4) == "true")
fly = [i for i, (f, g) in sorted(state.items()) if f]
glide = [i for i, (f, g) in sorted(state.items()) if g]


def frame(i):
    return Image.open(d + "frames/f%03d.png" % i).convert("RGB")


def sheet(idx, cols, scale, out, names=True):
    ims = [frame(i) for i in idx]
    w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    S = Image.new("RGB", (cols * (w * scale + 2), rows * (h * scale + 2)), (20, 20, 24))
    dr = ImageDraw.Draw(S)
    for k, im in enumerate(ims):
        x, y = (k % cols) * (w * scale + 2), (k // cols) * (h * scale + 2)
        S.paste(im.resize((w * scale, h * scale), Image.NEAREST), (x, y))
        if names:
            dr.text((x + 3, y + 3), "t%d" % idx[k], fill=(255, 255, 255))
    S.save(out)
    print(out, S.size)


a = fly[len(fly) // 3]
sheet(list(range(a, a + 16)), 4, 3, d + "beat_3x%s.png" % label)
sheet(fly[:: max(1, len(fly) // 12)][:12], 4, 3, d + "rise_3x%s.png" % label)
g0 = glide[10] if len(glide) > 10 else glide[0]
sheet(list(range(g0, g0 + 64, 8)), 4, 3, d + "glide_3x%s.png" % label)
allf = sorted(state)
fr = [frame(i).resize((frame(i).width * 2, frame(i).height * 2), Image.NEAREST) for i in allf[:: 2]]
fr[0].save(d + "wings%s.gif" % label, save_all=True, append_images=fr[1:], duration=33, loop=0, optimize=False)
print("gif frames", len(fr))
