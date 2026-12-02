# Run 28 O: Seren's hand on her hilt made readable (the Run 27 judge: "her hand on the hilt unreadable"): on the drawings where her blade
# hangs at her side (idle, walk, talk, stance), a 3x4 hand of the palette's skin ramp grips the hilt's top, and the pommel gets one light pixel.
# Usage: python tools/r28/o_seren_hand.py <in.png> <out.png>
from PIL import Image
import json, sys
W = 'C:/Users/gaige/calamity-demo-3-r28o'
m = json.load(open(W + '/assets/npc/seren/seren.json'))
im = Image.open(sys.argv[1]).convert('RGBA')
cw, ch = m['cell']
STEEL = {(118, 108, 152), (181, 180, 208)}
SHADE, MID, LIGHT, INK, POMMEL = (122, 63, 72, 255), (192, 122, 98, 255), (239, 184, 147, 255), (11, 9, 18, 255), (181, 180, 208, 255)
px = im.load()
done = []
for name in ('idle', 'walk', 'talk'):  # (stance raises the blade: its top is the tip, not the hilt)
    c = m['clips'][name]
    for i in range(c['frames']):
        x0, y0 = i * cw, c['row'] * ch
        steel = {(x, y) for y in range(ch) for x in range(cw) if px[x0 + x, y0 + y][3] and px[x0 + x, y0 + y][:3] in STEEL}
        if not steel:
            continue
        blade, seen = [], set()  # the blade = the biggest run of steel pixels (a buckle or a rim pixel is not it)
        for s0 in steel:
            if s0 in seen:
                continue
            st, comp = [s0], []
            seen.add(s0)
            while st:
                a, b = st.pop()
                comp.append((a, b))
                for da in (-1, 0, 1):
                    for db in (-1, 0, 1):
                        q = (a + da, b + db)
                        if q in steel and q not in seen:
                            seen.add(q)
                            st.append(q)
            if len(comp) > len(blade):
                blade = comp
        hy = min(y for x, y in blade)
        hx = min(x for x, y in blade if y <= hy + 1)
        if hy > 56:
            continue  # the blade swung low in this walk drawing: its hand reads already
        for dy in range(4):
            for dx in range(3):
                col = SHADE if dx == 0 else MID
                if dy == 0 and dx == 1:
                    col = LIGHT
                px[x0 + hx - 3 + dx, y0 + hy + dy] = col
            px[x0 + hx - 4, y0 + hy + dy] = INK  # the hand's own outline on its back edge
        px[x0 + hx, y0 + hy - 1] = POMMEL
        done.append((name, i, hx, hy))
im.save(sys.argv[2])
print(done)
