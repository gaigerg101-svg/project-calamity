"""Run 16 lane E: the stitched finale map as one picture, drawn from the numbers in docs/design/FINALE_WORLD.md (section 2.1).
A diagram for docs and the report, never a game asset.  python tools/r16e/world_map.py [--out proofs/r16/e/world_map.png]
The same WORLD dict is what tests/r16_e_world_test.gd pins (keep the two in step)."""
import argparse, json, os, subprocess
from PIL import Image, ImageDraw, ImageFont

WORLD = {
    "hall": (16, -176, 1120, 480), "hall_shell": (0, -208, 1152, 572), "hole": (1136, 176, 16, 128),
    "lip": (1152, 304, 96, 96), "step_a": (1248, 336, 48, 64), "step_b": (1296, 368, 48, 32),
    "cloister": (1344, -80, 1600, 480), "deck": (1344, 400, 1600, 32), "edge": (2736, 400, 208, 32),
    "cliff_x": 2736, "fall": (2736, 960, 960, 480), "ground_y": 1376, "slab": (3184, 1376, 64, 16), "shore_x": 3264,
    "shaft_px": 6000,
}
S = 4  # world px per picture px
PAL = {"bg": "#0b0912", "stone": "#4a4166", "bone": "#b8a58a", "play": "#1a1526", "line": "#b5b4d0", "text": "#f8f2e0", "amber": "#8a4410",
       "sky": "#2e2742", "hole": "#766c98", "fall": "#221a3d", "dim": "#766c98"}

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="proofs/r16/e/world_map.png")
    a = ap.parse_args()
    x0, y0, x1, y1 = -80, -300, 3800, 2440   # the shaft is drawn cut: 1440..1700 stands for the 6000 nominal px
    w, h = (x1 - x0) // S, (y1 - y0) // S
    im = Image.new("RGB", (w, h), PAL["bg"])
    d = ImageDraw.Draw(im)
    f = ImageFont.load_default()
    def R(r, fill=None, outline=None):
        x, y, ww, hh = r
        d.rectangle([(x - x0) // S, (y - y0) // S, (x + ww - x0) // S - 1, (y + hh - y0) // S - 1], fill=fill, outline=outline)
    def T(x, y, s, c="text"):
        d.text(((x - x0) // S, (y - y0) // S), s, fill=PAL[c], font=f)
    W = WORLD
    R((1152, -300, 2700, 700), fill=PAL["sky"])                       # the open sky east of the Hall
    R(W["hall_shell"], fill=PAL["stone"]); R(W["hall"], fill=PAL["play"], outline=PAL["line"])
    R(W["hole"], fill=PAL["hole"])
    R((1152, 304, 96, 2136), fill=PAL["stone"]); R((1248, 336, 48, 2104), fill=PAL["stone"]); R((1296, 368, 48, 2072), fill=PAL["stone"])
    R((1344, 432, 1392, 1868), fill=PAL["bone"])                      # the spine under the deck, down to the bottom
    for yy in range(432, 2236, 192):                                  # vertebra module 192 px
        d.line([((1344 - x0) // S, (yy - y0) // S), ((2736 - x0) // S, (yy - y0) // S)], fill=PAL["stone"])
    R((2000, 432, 24, 1868), fill=PAL["amber"])                       # one Ichor vein, the whole way down
    R(W["cloister"], outline=PAL["line"]); R(W["deck"], fill=PAL["stone"]); R(W["edge"], fill=PAL["line"])
    R(W["fall"], fill=PAL["fall"], outline=PAL["line"])
    R((2640, 960, 96, 480), outline=PAL["dim"])                       # the 96 px of cliff the camera shows before the turn
    gy = 2236                                                         # the bottom, drawn under the cut
    R((2624, gy, 1100, 64), fill=PAL["stone"]); R((W["shore_x"], gy, 460, 64), fill=PAL["amber"]); R((3184, gy - 8, 64, 8), fill=PAL["line"])
    for i in range(3):                                                # rib arches over the lake
        d.arc([(2500 + i * 260 - x0) // S, (gy - 420 + i * 60 - y0) // S, (3700 + i * 120 - x0) // S, (gy + 300 - y0) // S], 180, 300, fill=PAL["bone"], width=2)
    d.line([((2736 - x0) // S, (1470 - y0) // S), ((3696 - x0) // S, (1470 - y0) // S)], fill=PAL["dim"])
    T(2760, 1480, "the box stays; the shaft scrolls up through it:")
    T(2760, 1530, "6000 px nominal (75 s at 80 px/s), bands 1-8")
    T(40, -160, "THE HALL (chamber)  play 16,-176  1120 x 480   floor y 304")
    T(820, 110, "the breach: hole 1136..1152, y 176..304")
    T(1150, 250, "the Lip", "bg"); T(1150, 240, "the Lip")
    T(1380, -60, "THE CLOISTER (ledge)  play 1344,-80  1600 x 480   deck y 400")
    T(2700, 340, "the Edge 2736..2944")
    T(1380, 470, "band 1: the Cloister underside (real, pinned)", "bg")
    T(1380, 900, "the spine: the cliff strip, x < 2736", "bg")
    T(2760, 980, "THE FALL (fall)  box 2736,960  960 x 480")
    T(1500, gy + 90, "THE BOTTOM: ground line y 1376 in the box; landing slab 3184..3248; lake shore x 3264")
    T(40, 2330, "world px, x right, y down; 1 picture px = %d world px" % S, "dim")
    try:
        head = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    except Exception:
        head = "?"
    T(40, 2380, "FINALE_WORLD.md map, commit " + head, "dim")
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    im = im.resize((w * 2, h * 2), Image.NEAREST)
    im.save(a.out)
    print(json.dumps({"out": a.out, "size": im.size}))

if __name__ == "__main__":
    main()
