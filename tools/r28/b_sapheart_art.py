"""Run 28 lane B: the Sapheart's shipped sprites from the PixelLab raws (proofs/r28/b/sapheart_raw/, logged in docs/goal28/pixellab_log_b.md).
Only palette swaps and crops: alpha snapped to 0/255, the idle slit dimmed to the world's Ichor amber (a 2 px core may reach #bf5700),
a crimson-tipped spike for the rise, a gold-thorned pod for the parry glint. Run: python tools/r28/b_sapheart_art.py"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs/r28/b/sapheart_raw"
OUT = ROOT / "assets/bosses/forest"


def load(n: str) -> Image.Image:
    im = Image.open(RAW / n).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return im


def swap(im: Image.Image, table: dict) -> Image.Image:
    im = im.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] and p[:3] in table:
                px[x, y] = table[p[:3]] + (255,)
    return im


def hexc(h: str) -> tuple:
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


AMBER = (191, 87, 0)
idle_a = swap(load("heart_c5.png"), {AMBER: hexc("6b4230")})
idle_b = swap(load("heart_c5.png"), {AMBER: hexc("8a4410")})
dash = swap(load("heart_dash.png"), {AMBER: hexc("6b4230")})
tell = load("heart_tell.png")
for n, im in [("sapheart_idle_a", idle_a), ("sapheart_idle_b", idle_b), ("sapheart_tell", tell), ("sapheart_dash", dash)]:
    im.save(OUT / f"{n}.png")

# small pieces, cropped to their drawing
spike = load("spike.png")
spike = spike.crop(spike.getbbox())
spike.save(OUT / "root_spike.png")
# the rise's danger: the top 10 rows' light colours go crimson-magenta (the Desire shot ramp: #5a1e2e, #c02a5a)
sp = spike.copy()
px = sp.load()
for y in range(min(10, sp.height)):
    for x in range(sp.width):
        r, g, b, a = px[x, y]
        if a and (r + g + b) > 120:
            px[x, y] = hexc("c02a5a") + (255,) if (r + g + b) > 260 else hexc("5a1e2e") + (255,)
sp.save(OUT / "root_spike_hot.png")
seed = load("seedling.png")
# its yellow-gold eye and leaf glints go to the Ichor amber (gold is the parry tell only; the eye's 1 px core may reach #bf5700)
seed = swap(seed, {(241, 237, 66): hexc("8a4410"), (245, 187, 20): hexc("bf5700"), (242, 147, 8): hexc("8a4410")})
seed.crop(seed.getbbox()).save(OUT / "seedling.png")
pod = load("pod.png")
pod = pod.crop(pod.getbbox())
pod.save(OUT / "thorn_pod.png")
gp = pod.copy()
px = gp.load()
for y in range(gp.height):
    for x in range(gp.width):
        r, g, b, a = px[x, y]
        if a and (r + g + b) > 200:  # the lit thorns and husk ridges glint gold (the parry tell's ramp: #8a5a1e, #e0a33a)
            px[x, y] = hexc("e0a33a") + (255,) if (r + g + b) > 300 else hexc("8a5a1e") + (255,)
gp.save(OUT / "thorn_pod_gold.png")
for f in sorted(OUT.glob("*.png")):
    print(f.name, Image.open(f).size)


# Run 28 B take 2 (the lead: "too small for a boss"): the 192 x 192 redraw (#7 create_image_pro, #8-9 edits), its bright amber dimmed under
# the gold line (hue >= 30 deg at value > 0.6 reads as gold: those steps go to #bf5700 / #a14004)
DIM = {(248, 148, 15): (191, 87, 0), (236, 125, 7): (191, 87, 0), (214, 103, 5): (161, 64, 4)}
for src, dst in [("huge_c0.png", "sapheart2_idle_a"), ("huge_breath.png", "sapheart2_idle_b"), ("huge_tell.png", "sapheart2_tell"),
                 ("huge_dash.png", "sapheart2_dash")]:
    if (RAW / src).exists():
        swap(load(src), DIM).save(OUT / f"{dst}.png")
# the new root spike (#10): its purple bark mapped by brightness onto the bark ramp, its magenta seam onto the danger ramp (cold: dark; hot: lit)
import colorsys
BARK_RAMP = [hexc("12081a"), hexc("1a1526"), hexc("3b221f"), hexc("5a3a2e"), hexc("6b4230")]
sp2 = load("spike2.png")
sp2 = sp2.crop(sp2.getbbox())
cold = sp2.copy()
hot = sp2.copy()
pc, ph = cold.load(), hot.load()
for y in range(sp2.height):
    for x in range(sp2.width):
        r, g, b, a = pc[x, y]
        if not a:
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        seam = s > 0.55 and v > 0.45 and (h > 0.8 or h < 0.05)
        if seam:
            pc[x, y] = hexc("5a1e2e") + (255,)
            ph[x, y] = (hexc("e0507a") if v > 0.8 else hexc("c02a5a")) + (255,)
        else:
            c = BARK_RAMP[min(len(BARK_RAMP) - 1, 1 + int(v * len(BARK_RAMP) * 1.9))]
            pc[x, y] = c + (255,)
            ph[x, y] = c + (255,)
cold.save(OUT / "root_spike2.png")
hot.save(OUT / "root_spike2_hot.png")
for f in sorted(OUT.glob("*2*.png")):
    print(f.name, Image.open(f).size)


# Run 28 B take 5 (the critic: "the heart's resting glow reads amber-gold, so the pod doesn't stand apart"): the heart's Ichor pushed down
# to a dim red-amber (the world Ichor rule, below danger; the tell's crimson is untouched), the pod's parry glint a clean full gold.
# take 8 (the critic: "the heart's crack glows hotter than the shots"): one more step down, so crimson owns the top of the brightness
RED_AMBER = {(191, 87, 0): hexc("58221a"), (161, 64, 4): hexc("4e1e18"), (137, 57, 6): hexc("461c18"), (126, 49, 6): hexc("3e1a18"),
             (115, 44, 5): hexc("421c1a"), (138, 68, 16): hexc("52201a"), (107, 66, 48): hexc("421c1a")}
import colorsys as _hsv


def red_amber(im: Image.Image) -> Image.Image:
    """Every amber step (hue 12-45 deg, saturated) to the red-amber ramp by its value: the breath edit brought its own ambers."""
    im = swap(im, RED_AMBER)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s_, v = _hsv.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 12 / 360 <= h <= 45 / 360 and s_ > 0.5 and v > 0.3:
                c = "58221a" if v > 0.62 else ("4e1e18" if v > 0.5 else ("461c18" if v > 0.4 else "3e1a18"))
                px[x, y] = hexc(c) + (255,)
    return im


for n in ["sapheart2_idle_a", "sapheart2_idle_b"]:
    red_amber(Image.open(OUT / f"{n}.png").convert("RGBA")).save(OUT / f"{n}.png")
GOLD_RAMP = [hexc("12081a"), hexc("8a5a1e"), hexc("e0a33a"), hexc("ffc934"), hexc("fff08a")]
pod = Image.open(OUT / "thorn_pod.png").convert("RGBA")
gp = pod.copy()
px = gp.load()
for y in range(gp.height):
    for x in range(gp.width):
        r, g, b, a = px[x, y]
        if not a:
            continue
        v = max(r, g, b) / 255.0
        px[x, y] = GOLD_RAMP[0 if v < 0.12 else min(4, 1 + int(v * 4.5))] + (255,)
gp.save(OUT / "thorn_pod_gold.png")
# the seedling, bigger (#14, 48 x 48): its yellow and orange glints to the dim red-amber
if (RAW / "seedling2.png").exists():
    import colorsys as _cs
    sd = load("seedling2.png")
    px = sd.load()
    for y in range(sd.height):
        for x in range(sd.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s_, v = _cs.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.04 <= h <= 0.18 and s_ > 0.45 and v > 0.5:
                px[x, y] = (hexc("bf5700") if v > 0.85 else hexc("8a4410")) + (255,)
    # take 11 (the critic: its yellow-green competes with danger): the leaves to a duller moss, by value
    for y in range(sd.height):
        for x in range(sd.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            h, s_, v = _cs.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.17 <= h <= 0.45 and s_ > 0.3:
                px[x, y] = (hexc("507a76") if v > 0.6 else (hexc("3b666a") if v > 0.4 else hexc("2c545b"))) + (255,)
    sd.crop(sd.getbbox()).save(OUT / "seedling2.png")
    print("seedling2", Image.open(OUT / "seedling2.png").size)


# take 11: the dead heart (#15, edit of #10): split, drained, greyed; used once it has fallen (the kill's payoff)
if (RAW / "huge_dead.png").exists():
    load("huge_dead.png").save(OUT / "sapheart2_dead.png")


# take 13 (the critic: the cage's spikes must be crimson and brighter than the heart as they bite): a bite version of the new spike, the bark
# ramp mapped onto the danger ramp by brightness (plain colours), the seam the lightest pink
DANGER = [hexc("12081a"), hexc("5a1e2e"), hexc("7a1e3a"), hexc("c02a5a"), hexc("e0507a"), hexc("ff7a9a")]
bite = Image.open(OUT / "root_spike2_hot.png").convert("RGBA")
px = bite.load()
for y in range(bite.height):
    for x in range(bite.width):
        r, g, b, a = px[x, y]
        if not a:
            continue
        v = max(r, g, b) / 255.0
        px[x, y] = DANGER[min(len(DANGER) - 1, int(v * len(DANGER) * 1.6))] + (255,)
bite.save(OUT / "root_spike2_bite.png")
