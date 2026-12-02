# Run 28 O: the evening (the joins critic: "town__evening opens on the same street, light and framing as the arrival; nothing in the still
# says evening"): lane W's town layers regraded to nightfall (darker, cooler; the sky deeper with a few stars), its lit windows (the
# _emit layers) copied unchanged so they glow brighter against the dark. Writes art/arenas/evening/*. Usage: python tools/r28/o_evening.py
from PIL import Image
import json, os, random, shutil
W = 'C:/Users/gaige/calamity-demo-3-r28o'
SRC = W + '/art/arenas/town/'
OUT = W + '/art/arenas/evening/'
os.makedirs(OUT, exist_ok=True)
GRADE = {'sky': (0.50, 0.50, 0.72), 'far': (0.55, 0.55, 0.74), 'mid': (0.60, 0.58, 0.76), 'near': (0.64, 0.62, 0.78),
         'play': (0.70, 0.68, 0.82), 'fg': (0.72, 0.70, 0.84)}
for n, (kr, kg, kb) in GRADE.items():
    p = SRC + n + '.png'
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = (int(r * kr), int(g * kg), int(min(255, b * kb + 6)), a)
    if n == 'sky':  # a few stars in the upper sky (single pixels, two tones, never a cluster)
        rng = random.Random(28)
        for _ in range(26):
            x, y = rng.randrange(0, im.width), rng.randrange(4, 110)
            if px[x, y][3]:
                px[x, y] = (181, 180, 208, 255) if rng.random() < 0.4 else (118, 108, 152, 255)
    if n == 'play':  # the lead: Seren sat on the cobbles: a stone doorstep (30x3) at the home's door (W's Door marker 146), on the floor line
        for x in range(132, 162):
            for y in range(317, 320):
                c = (118, 108, 152, 255) if y == 317 else ((74, 65, 102, 255) if y == 318 else (46, 39, 66, 255))
                if x in (132, 161):
                    c = (26, 21, 38, 255)
                px[x, y] = c
    im.save(OUT + n + '.png')
for n in os.listdir(SRC):
    if n.endswith('_emit.png'):
        shutil.copy(SRC + n, OUT + n)  # the lit windows and lamps: unchanged (they read brighter against the dark)
m = json.load(open(SRC + 'props.json'))
m['room'] = 'evening'
m['made_by'] = 'tools/r28/o_evening.py (Run 28 lane O: lane W\'s town regraded to nightfall)'
json.dump(m, open(OUT + 'props.json', 'w', newline='\n'), indent=1)
print(sorted(os.listdir(OUT)))
