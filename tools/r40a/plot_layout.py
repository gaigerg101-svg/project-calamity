"""Run 40 lane A: a quick layout plot of a Snow piece (the shaped chunk polygons, planks, walls, ice, rings, items, the SnowBot route) for judging geometry before painting.
  python tools/r40a/plot_layout.py <data name, e.g. trail_r38> <out.png> [x0 x1] [scale]
"""
import json
import os
import re
import sys

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))


def chunk_polys(path):
    txt = open(path, encoding='utf-8').read()
    m = re.search(r'ground = Array\[PackedVector2Array\]\(\[(.*?)\]\)\n', txt)
    polys = []
    if m:
        for pm in re.finditer(r'PackedVector2Array\(([^)]*)\)', m.group(1)):
            v = [float(t) for t in pm.group(1).split(',') if t.strip()]
            polys.append(list(zip(v[0::2], v[1::2])))
    rects = {}
    for key in ('walls', 'platforms', 'ice_walls'):
        mm = re.search(key + r' = Array\[Rect2\]\(\[(.*?)\]\)\n', txt)
        rects[key] = []
        if mm:
            for rm in re.finditer(r'Rect2\(([^)]*)\)', mm.group(1)):
                rects[key].append([float(t) for t in rm.group(1).split(',')])
    return polys, rects


def main():
    name, out = sys.argv[1], sys.argv[2]
    d = json.load(open(os.path.join(ROOT, 'data', 'snow', name + '.json'), encoding='utf-8'))
    x0 = float(sys.argv[3]) if len(sys.argv) > 4 else 0.0
    x1 = float(sys.argv[4]) if len(sys.argv) > 4 else float(d['room_w'])
    sc = float(sys.argv[5]) if len(sys.argv) > 5 else 0.25
    top, bot = float(d['top']), float(d['bottom']) + 60
    W, H = int((x1 - x0) * sc) + 1, int((bot - top) * sc) + 1
    im = Image.new('RGB', (W, H), (26, 32, 56))
    dr = ImageDraw.Draw(im)
    P = lambda x, y: ((x - x0) * sc, (y - top) * sc)
    for c in d['chunks']:
        cx0 = float(c['x0'])
        if float(c['x1']) < x0 or cx0 > x1:
            continue
        polys, rects = chunk_polys(os.path.join(ROOT, c['path'].replace('res://', '')))
        for pl in polys:
            dr.polygon([P(cx0 + x, y) for x, y in pl], fill=(70, 84, 120), outline=(150, 170, 210))
        for r in rects['walls']:
            dr.rectangle([P(cx0 + r[0], r[1]), P(cx0 + r[0] + r[2], r[1] + r[3])], fill=(110, 110, 140))
        for r in rects['ice_walls']:
            dr.rectangle([P(cx0 + r[0], r[1]), P(cx0 + r[0] + r[2], r[1] + r[3])], fill=(90, 170, 170))
        for r in rects['platforms']:
            dr.rectangle([P(cx0 + r[0], r[1]), P(cx0 + r[0] + r[2], r[1] + 3 / sc)], fill=(200, 160, 110))
        dr.line([P(cx0, top), P(cx0, bot)], fill=(50, 56, 80))
    col = {'ring': (255, 230, 90), 'spawn': (255, 60, 120), 'lantern': (255, 170, 60), 'pole': (200, 200, 255), 'crumble': (180, 120, 255), 'icicle': (150, 255, 255), 'slot': (120, 255, 120)}
    for it in d['items']:
        c = col.get(it['k'], (255, 255, 255))
        x, y = P(it['x'], it['y'])
        r = 4 if it['k'] in ('ring', 'spawn') else 2
        dr.ellipse([x - r, y - r, x + r, y + r], outline=c)
        if it['k'] == 'spawn':
            dr.text((x + 4, y - 12), str(it.get('id', '')), fill=c)
    for cp in d.get('checkpoints', []):
        x, y = P(cp['x'], cp['y'])
        dr.polygon([(x, y - 10), (x + 6, y - 6), (x, y - 2)], fill=(90, 255, 140))
    for st in d['route']:
        if 'tx' in st and 'x' in st:
            yy = st.get('ty', 0)
            c = {'jump': (255, 255, 255), 'hook': (255, 230, 90), 'drop': (120, 200, 255)}.get(st['op'], (200, 200, 200))
            if st['op'] == 'jump' and st.get('dash'):
                c = (255, 90, 200)
            dr.line([P(st['x'], yy + (0 if st['op'] != 'jump' else 0)), P(st['tx'], st['ty'])], fill=c)
    for b in d.get('beats', []):
        x, _ = P(b['x0'], 0)
        dr.text((x + 2, 2), b['id'], fill=(180, 180, 180))
    im.save(out)
    print(out, im.size)


if __name__ == '__main__':
    main()
