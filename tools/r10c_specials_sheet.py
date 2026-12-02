#!/usr/bin/env python3
"""Run 10 C2: 3x contact sheet of the six specials (proofs/r10/c/specials/<alt>_<tick>.png from tools/r10c_specials_still.tscn):
one row per special, one column per captured tick (every 3 ticks), each crop at 3x nearest. Writes proofs/r10/c/specials_sheet.png
and one sheet per special (specials_<alt>.png)."""
from pathlib import Path
from PIL import Image, ImageDraw

D = Path(__file__).resolve().parent.parent / "proofs" / "r10" / "c"
ALTS = ["spin_slash", "charged_cleave", "reaper", "rune_pillar", "starfall", "void_orb", "pick_sp_reap_a", "pick_sp_reap_b", "pick_sp_reap_c"]
for alt in ALTS:
    files = sorted((D / "specials").glob(f"{alt}_*.png"))
    if not files:
        continue
    ims = [Image.open(f).convert("RGB") for f in files]
    w, h = ims[0].size
    cols = 4
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (w * 3 * cols, (h * 3 + 14) * rows), (12, 10, 18))
    dr = ImageDraw.Draw(sheet)
    for i, (f, im) in enumerate(zip(files, ims)):
        x, y = (i % cols) * w * 3, (i // cols) * (h * 3 + 14)
        sheet.paste(im.resize((w * 3, h * 3), Image.NEAREST), (x, y + 14))
        dr.text((x + 4, y + 2), f"{alt} tick {f.stem.split('_')[-1]}", fill=(248, 242, 224))
    sheet.save(D / f"specials_{alt}.png")
    print("wrote", D / f"specials_{alt}.png", sheet.size)
# one overview: each special at 4 ticks, 1x crops side by side (2x), rows = specials
pick = {"spin_slash": [3, 6, 9, 15], "charged_cleave": [42, 45, 48, 54], "reaper": [3, 6, 9, 15], "rune_pillar": [12, 18, 24, 30],
        "starfall": [6, 12, 18, 24], "void_orb": [6, 12, 18, 27]}
tiles = []
for alt, ticks in pick.items():
    row = []
    for tk in ticks:
        f = D / "specials" / f"{alt}_{tk:02d}.png"
        if not f.exists():
            cands = sorted((D / "specials").glob(f"{alt}_*.png"))
            f = min(cands, key=lambda c: abs(int(c.stem.split("_")[-1]) - tk)) if cands else None
        if f:
            row.append(Image.open(f).convert("RGB"))
    tiles.append((alt, row))
w, h = tiles[0][1][0].size
ov = Image.new("RGB", (w * 2 * 4, (h * 2 + 14) * len(tiles)), (12, 10, 18))
dr = ImageDraw.Draw(ov)
for r, (alt, row) in enumerate(tiles):
    dr.text((4, r * (h * 2 + 14) + 2), alt, fill=(248, 242, 224))
    for c, im in enumerate(row):
        ov.paste(im.resize((w * 2, h * 2), Image.NEAREST), (c * w * 2, r * (h * 2 + 14) + 14))
ov.save(D / "specials_overview.png")
print("wrote overview", ov.size)

# the Reaper pick (rule 5): the three candidates, 4 ticks each, 2x
rows = []
for k in "abc":
    row = []
    for tk in [3, 6, 9, 12]:
        f = D / "specials" / f"pick_sp_reap_{k}_{tk:02d}.png"
        if f.exists():
            row.append(Image.open(f).convert("RGB"))
    rows.append((k, row))
if rows and rows[0][1]:
    w, h = rows[0][1][0].size
    pk = Image.new("RGB", (w * 2 * 4, (h * 2 + 16) * 3), (12, 10, 18))
    dr = ImageDraw.Draw(pk)
    names = {"a": "A  soul-drain into the blade tip", "b": "B  scythe-reap crescent", "c": "C  blood crescent (path-blood)"}
    for r, (k, row) in enumerate(rows):
        dr.text((4, r * (h * 2 + 16) + 2), names[k] + "   (game pixels x2, ticks 3 6 9 12)", fill=(248, 242, 224))
        for c, im in enumerate(row):
            pk.paste(im.resize((w * 2, h * 2), Image.NEAREST), (c * w * 2, r * (h * 2 + 16) + 16))
    pk.save(D / "reaper_pick.png")
    print("wrote reaper pick", pk.size)
