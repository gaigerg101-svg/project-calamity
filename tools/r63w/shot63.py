"""Run 63 W: the PARRY room's gold shot drawn bigger (the readers, round 1: "one tiny orange dot"): a 14 x 14 orb, ink rim, the parry's own gold
ramp (tell_parry: gold = parry only, and this IS the parry's shot), a white-hot core, alpha 0 / 255. Out: assets/world/yard63/shot63.png."""
import os

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
INK = (11, 9, 18, 255)
RAMP = [(224, 138, 20, 255), (255, 201, 52, 255), (255, 240, 138, 255), (248, 242, 224, 255)]
N = 14
im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
c = (N - 1) / 2.0
for y in range(N):
    for x in range(N):
        d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
        if d > 6.6:
            continue
        if d > 5.6:
            im.putpixel((x, y), INK)
            continue
        # light from the upper left: the core offset by (-1.5, -1.5)
        dl = ((x - c + 1.5) ** 2 + (y - c + 1.5) ** 2) ** 0.5
        k = 3 if dl < 1.6 else (2 if dl < 3.0 else (1 if d < 4.6 else 0))
        im.putpixel((x, y), RAMP[k])
out = os.path.join(ROOT, "assets", "world", "yard63", "shot63.png")
im.save(out)
print("wrote", out, im.size)
