"""Run 43 E: pad a source drawing onto a transparent canvas and upload it to PixelLab (get_upload_url) -> prints the upload ref.
usage: PLUP=<upload url> python tools/r43e/pl_up.py <src.png> <out_name> <canvasW> <canvasH> <x> <y> [mirror]
The padded PNG is kept in proofs/r43/e/up/<out_name>.png (the skeleton fractions are of THIS canvas)."""
import os, subprocess, sys, json
from PIL import Image
src, name, cw, ch, x, y = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
im = Image.open(src).convert("RGBA")
if len(sys.argv) > 7 and sys.argv[7] == "mirror":
    im = im.transpose(Image.FLIP_LEFT_RIGHT)
cv = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
cv.alpha_composite(im, (x, y))
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "proofs", "r43", "e", "up")
os.makedirs(root, exist_ok=True)
p = os.path.join(root, name + ".png")
cv.save(p)
r = subprocess.run(["curl", "-sS", "-F", "file=@" + p, os.environ["PLUP"]], capture_output=True, text=True)
print(r.stdout.strip() or r.stderr.strip())
