"""Run 15 lane D: the three new boots' 16x16 Grimoire icons, recoloured from the Ember Greaves icon (the same drawing, a ramp swap on its
accent pixels, plus one tiny motif each). Palette ramps from art/palette.json. Run from the repo root: python tools/r15d/make_boot_icons.py"""
import json
from PIL import Image

pal = json.load(open("art/palette.json"))["ramps"]
def hx(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)

# ember accent colours -> ramp index (0 dark .. 3 light)
ACCENT = {(78, 16, 48): 0, (154, 29, 60): 1, (191, 87, 0): 1, (224, 49, 74): 2, (232, 130, 58): 2, (224, 138, 20): 2,
          (107, 66, 48): 0, (255, 201, 52): 3}
BOOTS = {
    "gale_boots": ("sagitta", [(1, 4, 3), (2, 4, 3), (0, 7, 2), (1, 7, 3)]),       # two wind dashes behind the heel
    "anchor_greaves": ("golem", [(x, 15, 2) for x in range(4, 13)]),  # no flame: a heavy iron sole line instead
    "veilwalkers": ("arcanum", [(3, 14, 2), (5, 15, 3), (11, 14, 2)]),            # motes under the step
}
src = Image.open("assets/ui/icons/ember_greaves.png").convert("RGBA")
for name, (ramp, marks) in BOOTS.items():
    r = [hx(c) for c in pal[ramp]]
    while len(r) < 4:
        r.append(r[-1])
    im = src.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if name == "anchor_greaves" and x <= 3:
                px[x, y] = (0, 0, 0, 0)
            elif p[3] and p[:3] in ACCENT:
                px[x, y] = (0, 0, 0, 0) if (name == "anchor_greaves" and x <= 3) else r[ACCENT[p[:3]]]
    for (x, y, i) in marks:
        if px[x, y][3] == 0:
            px[x, y] = r[i]
    im.save("assets/ui/icons/%s.png" % name)
    print("wrote", name)
