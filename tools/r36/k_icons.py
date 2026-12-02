"""Run 36 K item 3 (rule K5): the skill-tree icon set. Raw PixelLab pixflux 32 px icons (assets/ui/r36/icons_raw/) are snapped to art/palette.json (master colours,
no gold: gold means parry), alpha 0/255, and written to assets/ui/r36/icons/<id>.png. One id, one picture; the map says which raw take was kept.
    python tools/r36/k_icons.py            (writes the icons + proofs/r36/k/icons_set.png)"""
import json, os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RAW = os.path.join(ROOT, "assets", "ui", "r36", "icons_raw")
OUT = os.path.join(ROOT, "assets", "ui", "r36", "icons")
NO_GOLD = {"#ffc934", "#fff08a"}
# icon id -> raw take (the kept one of the PixelLab rolls)
MAP = {
    "jump": "jump_v2", "double_jump": "double_jump_v3", "grapple": "grapple", "dash": "dash", "dash2": "dash2_v2", "float": "float", "wings": "wings_v2",
    "ferrum_t1": "sword_t1", "ferrum_t2": "sword_t2", "ferrum_t3": "sword_t3", "ferrum_a4": "sword_a4", "ferrum_a8": "sword_a8", "ferrum_b4": "sword_b4", "ferrum_b8": "sword_b8",
    "arcanum_t1": "magic_t1", "arcanum_t2": "magic_t2", "arcanum_t3": "magic_t3", "arcanum_a4": "magic_a4", "arcanum_a8": "magic_a8_v2", "arcanum_b4": "magic_b4", "arcanum_b8": "magic_b8",
    "sagitta_t1": "bow_t1_v2", "sagitta_t2": "bow_t2_v2", "sagitta_t3": "bow_t3", "sagitta_a4": "bow_a4", "sagitta_a8": "bow_a8", "sagitta_b4": "bow_b4", "sagitta_b8": "bow_b8",
}
EXTRA = json.load(open(os.path.join(os.path.dirname(__file__), "k_icons_extra.json"))) if os.path.exists(os.path.join(os.path.dirname(__file__), "k_icons_extra.json")) else {}
MAP.update(EXTRA)


def palette() -> list[tuple[int, int, int]]:
    p = json.load(open(os.path.join(ROOT, "art", "palette.json"), encoding="utf-8"))
    out = []
    for c in p["master"]:
        h = c["hex"].lower()
        if h in NO_GOLD:
            continue
        out.append((int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)))
    return out


def snap(im: Image.Image, pal: list[tuple[int, int, int]]) -> Image.Image:
    im = im.convert("RGBA")
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    src, dst = im.load(), out.load()
    cache: dict = {}
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = src[x, y]
            if a < 128:
                continue
            k = (r, g, b)
            if k not in cache:
                cache[k] = min(pal, key=lambda c: 2 * (c[0] - r) ** 2 + 4 * (c[1] - g) ** 2 + 3 * (c[2] - b) ** 2)
            dst[x, y] = cache[k] + (255,)
    return out


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    pal = palette()
    ids = list(MAP)
    for i in ids:
        raw = os.path.join(RAW, MAP[i] + ".png")
        snap(Image.open(raw), pal).save(os.path.join(OUT, i + ".png"))
    sc, cols = 4, 7
    rows = (len(ids) + cols - 1) // cols
    S = Image.new("RGBA", (cols * (32 * sc + 4), rows * (32 * sc + 4)), (40, 36, 52, 255))
    for k, i in enumerate(ids):
        S.alpha_composite(Image.open(os.path.join(OUT, i + ".png")).resize((32 * sc, 32 * sc), Image.NEAREST), ((k % cols) * (32 * sc + 4), (k // cols) * (32 * sc + 4)))
    os.makedirs(os.path.join(ROOT, "proofs", "r36", "k"), exist_ok=True)
    S.convert("RGB").save(os.path.join(ROOT, "proofs", "r36", "k", "icons_set.png"))
    print(len(ids), "icons")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
