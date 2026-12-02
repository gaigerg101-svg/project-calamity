"""Run 31 F item 2: hand fixes on the kept create_image_pro take (art/wip/r31f/tree_pro1.png, 340 x 318, local x 60..400 of s3):
(1) the magenta fringe keyed out (a pixel whose colour is nearer magenta than the bark: transparent; alpha 0/255 everywhere);
(2) the left trunk's seam rows (thin lighter rows carried from the init) replaced by the row above, only inside the trunk's columns;
Writes art/wip/r31f/tree_clean.png and prints the rows it fixed."""
from PIL import Image
im = Image.open('art/wip/r31f/tree_pro1.png').convert('RGBA')
W, H = im.size
px = im.load()
def magentaish(c):
    r, g, b, a = c
    return a > 0 and r > 120 and b > 120 and g < 0.6 * min(r, b)
n = 0
for y in range(H):
    for x in range(W):
        r, g, b, a = px[x, y]
        if a < 128:
            px[x, y] = (0, 0, 0, 0)
        elif magentaish(px[x, y]):
            px[x, y] = (0, 0, 0, 0); n += 1
        else:
            px[x, y] = (r, g, b, 255)
print('fringe px', n)
# the left trunk's columns (opaque run around x 50..120 at mid height)
X0, X1 = 52, 118
def lum(c): return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
orig = im.copy().load()
cand = []
for y in range(2, H - 2):
    d = []
    for x in range(X0, X1):
        a, b, c = orig[x, y - 1], orig[x, y], orig[x, y + 1]
        if a[3] and b[3] and c[3]:
            d.append(abs(lum(b) - (lum(a) + lum(c)) / 2))
    if len(d) > 30 and sum(1 for v in d if v > 3) > 0.55 * len(d):
        cand.append(y)
# only thin seams (a run of 1-2 rows), never a band of real texture
fixed = [y for y in cand if not ((y - 1 in cand and y - 2 in cand) or (y + 1 in cand and y + 2 in cand) or (y - 1 in cand and y + 1 in cand))]
for y in fixed:
    for x in range(X0, X1):
        if px[x, y][3] and orig[x, y - 2][3]:
            px[x, y] = orig[x, y - 2]
print('seam rows', fixed)
im.save('art/wip/r31f/tree_clean.png')
bg = Image.new('RGBA', im.size, (40, 60, 70, 255)); bg.alpha_composite(im)
bg.resize((W * 2, H * 2), Image.NEAREST).save('proofs/r31/f/tree_clean_x2.png')
# pass 2: single light rows across the trunk (the init's slab seams): a row where >= 25 of the trunk's columns step lighter by > 6
im2 = Image.open('art/wip/r31f/tree_clean.png').convert('RGBA'); p2 = im2.load(); o2 = im2.copy().load()
rows = []
for y in range(3, H - 1):
    hits = [x for x in range(50, 120) if o2[x, y][3] and o2[x, y - 1][3] and lum(o2[x, y]) - lum(o2[x, y - 1]) > 6]
    if len(hits) >= 25:
        rows.append(y)
        for x in range(46, 124):
            if o2[x, y][3] and o2[x, y - 1][3] and lum(o2[x, y]) - lum(o2[x, y - 1]) > 3:
                p2[x, y] = o2[x, y - 1]
print('seam rows pass 2', rows)
im2.save('art/wip/r31f/tree_clean.png')
bg = Image.new('RGBA', im2.size, (40, 60, 70, 255)); bg.alpha_composite(im2)
bg.resize((W * 2, H * 2), Image.NEAREST).save('proofs/r31/f/tree_clean_x2.png')
