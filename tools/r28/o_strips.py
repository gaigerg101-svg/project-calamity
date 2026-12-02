# Run 28 O: a contact sheet for every join strip a joins walk wrote (tools/bots/walkthrough.py --joins=<dir>): <dir>/<join>/NNNN.png ->
# <dir>/<join>/sheet.png (every 2nd frame of the 12 fps strip, 6 a row, at 1x: the critic reads the frames at 3x from the PNGs themselves),
# and <dir>/index.json (frames per join). Usage: python tools/r28/o_strips.py <dir>
import json, sys
from pathlib import Path
from PIL import Image

d = Path(sys.argv[1])
idx = {}
for j in sorted(p for p in d.iterdir() if p.is_dir()):
    fs = sorted(j.glob('[0-9]*.png'))
    idx[j.name] = len(fs)
    if not fs:
        continue
    pick = fs[::2]
    w, h = Image.open(pick[0]).size
    cols = 6
    rows = (len(pick) + cols - 1) // cols
    sheet = Image.new('RGB', (cols * w // 2, rows * h // 2), (0, 0, 0))
    for i, f in enumerate(pick):
        im = Image.open(f).convert('RGB').resize((w // 2, h // 2), Image.NEAREST)
        sheet.paste(im, ((i % cols) * w // 2, (i // cols) * h // 2))
    sheet.save(j / 'sheet.png')
(d / 'index.json').write_text(json.dumps(idx, indent=1))
print(json.dumps(idx))
