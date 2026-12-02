"""Run 40 lane A: tests/r39_w_faces_test.gd's vertical-run check in Python, on one piece's shaped chunks (fast, no Godot).  python tools/r40a/faces.py trail_r38"""
import json
import re
import sys


def polys(path):
    txt = open(path, encoding='utf-8').read()
    m = re.search(r'ground = Array\[PackedVector2Array\]\(\[(.*?)\]\)\n', txt)
    out = []
    if m:
        for pm in re.finditer(r'PackedVector2Array\(([^)]*)\)', m.group(1)):
            v = [float(t) for t in pm.group(1).split(',') if t.strip()]
            out.append(list(zip(v[0::2], v[1::2])))
    w = float(re.search(r'width = ([\d.]+)', txt).group(1))
    b = float(re.search(r'bottom = ([\d.]+)', txt).group(1))
    return out, w, b


def main():
    d = json.load(open('data/snow/%s.json' % sys.argv[1]))
    bad = 0
    for c in d['chunks']:
        ps, w, bottom = polys(c['path'].replace('res://', ''))
        for poly in ps:
            n = len(poly)
            best, run, dr, start = (0, 0, 0), 0.0, 0.0, None
            for k in range(2 * n):
                a, b = poly[k % n], poly[(k + 1) % n]
                dy, dx = b[1] - a[1], b[0] - a[0]
                on_cut = (abs(a[0]) < .5 and abs(b[0]) < .5) or (abs(a[0] - w) < .5 and abs(b[0] - w) < .5)
                on_base = a[1] >= bottom - .5 and b[1] >= bottom - .5
                vert = abs(dy) > .5 and abs(dx) < 0.2 * abs(dy) and not on_cut and not on_base
                if vert and (run == 0 or (dy > 0) == (dr > 0)):
                    if run == 0:
                        start = a
                    run += abs(dy)
                    dr = dy
                else:
                    run, dr = 0.0, 0.0
                    if vert:
                        start, run, dr = a, abs(dy), dy
                if run > best[0]:
                    best = (run, start[0] + c['x0'], start[1])
            if best[0] > 48:
                bad += 1
                print(c['id'], 'vertical run %.0f px at world x %.0f y %.0f' % best)
    print('faces:', bad, 'polygons over 48 px')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
