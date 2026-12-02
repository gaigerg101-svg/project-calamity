"""Run 09 C3: measure the ink height of sample text in a Grimoire still (body text must be 7-9 px tall; blackletter titles excepted).

  python tools/ui/text_heights.py proofs/r9c/grimoire_tab_equipped.png

Each sample is a box round one word of a known line (no descenders in the box's columns), so the height is the cap height of the
body font (m6x11 at size 11). Text = pixels brighter than luma 70 on the dark boxes (the room's tonemap shifts exact colours).
"""
import sys
from PIL import Image

SAMPLES = [  # name, x0, x1, y0, y1 (the equipped still: Seraph Wings in the info box)
    ("info line 1 'Hold'", 365, 371, 262, 276),
    ("info line 2 '+0.6'", 365, 384, 274, 286),
    ("weapon name 'FERRUM'", 530, 568, 142, 156),
    ("slot label 'Acc 1'", 531, 556, 52, 66),
    ("footer 'ARROWS' (dim)", 18, 52, 336, 356, (0x76, 0x6c, 0x98)),
    ("purse '12 ICHOR'", 590, 626, 14, 28),
]


def lit(p):
    return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] > 70


im = Image.open(sys.argv[1]).convert("RGB")
bad = 0
for name, x0, x1, y0, y1, *col in SAMPLES:
    test = (lambda p, c=col[0]: all(abs(p[i] - c[i]) <= 3 for i in range(3))) if col else lit  # a box on a bright frame line: match the text colour
    rows = [y for y in range(y0, y1) if any(test(im.getpixel((x, y))) for x in range(x0, x1))]
    h = rows[-1] - rows[0] + 1 if rows else 0
    ok = 7 <= h <= 9
    bad += 0 if ok else 1
    print(f"{name:24s} rows {rows[0] if rows else '-'}..{rows[-1] if rows else '-'}  height {h} px  {'ok' if ok else 'OUT'}")
print("RESULT", "PASS" if bad == 0 else f"{bad} samples outside 7-9 px")
