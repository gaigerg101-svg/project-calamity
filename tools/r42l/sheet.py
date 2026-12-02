"""Run 42 L: lay 1x stills side by side (2 columns) with a magenta gutter: python tools/r42l/sheet.py <out.png> <a.png> <b.png> ..."""
import sys
from PIL import Image
out, files = sys.argv[1], sys.argv[2:]
ims = [Image.open(f).convert("RGB") for f in files]
cols = 2
rows = (len(ims) + cols - 1) // cols
sh = Image.new("RGB", (644 * cols, 364 * rows), (255, 0, 255))
for i, im in enumerate(ims):
    sh.paste(im, ((i % cols) * 644, (i // cols) * 364))
sh.save(out)
