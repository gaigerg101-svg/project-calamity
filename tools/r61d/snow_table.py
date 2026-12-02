"""Run 61 D: the Snow's screens (beats) on the default route with their enemies, checkpoints and the walk's ASSISTs (read only)."""
import json, re, sys, os
ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
PIECES = ['trail', 'falls', 'ridge', 'mountain', 'join']
ASSISTS = {'trail': [(2125, 43, 'jump'), (9531, -39, 'jump-from-here'), (9624, -90, 'walk'), (14167, 72, 'hook')],
           'falls': [(1003, -2720, 'goto')], 'ridge': [(10425, 129, 'jump')], 'mountain': [(2299, -760, 'goto')]}
ov = json.load(open(os.path.join(ROOT, 'data/snow/enemies.json')))['_overlay']
def items_of(path):
    p = os.path.join(ROOT, path.replace('res://', ''))
    txt = open(p, encoding='utf-8').read()
    m = re.search(r'items = Array\[Dictionary\]\((\[.*?\])\)', txt, re.S)
    if not m:
        return []
    s = m.group(1)
    s = re.sub(r'(\w+):', r'"\1":', s) if False else s
    try:
        return json.loads(s)
    except Exception:
        return []
for piece in PIECES:
    d = json.load(open(os.path.join(ROOT, 'data/snow/%s_r38.json' % piece)))
    spawns = []
    for c in d['chunks']:
        for it in items_of(c['path']):
            if it.get('k') == 'spawn':
                sid = it.get('id', '')
                o = ov.get('spawns', {}).get(sid, {})
                kind = o.get('kind', it.get('kind'))
                spawns.append((c['x0'] + it['x'] + o.get('dx', 0), it['y'] + o.get('dy', 0), kind, sid))
    for a in ov.get('add', []):
        if a['piece'] == piece:
            spawns.append((a['x'], a['y'], a['kind'], a['id']))
    cps = [(c.get('id'), c.get('x')) for c in d.get('checkpoints', [])]
    print('== %s: %d chunks, width %s, subs %s' % (piece, len(d['chunks']), d.get('room_w'), [(s['id'], s['x0'], s['x1']) for s in d['subs']]))
    beats = d.get('beats', [])
    for b in beats:
        en = [k + '@' + str(int(x)) for (x, y, k, i) in spawns if b['x0'] <= x < b['x1']]
        cp = [c for c in cps if c[1] is not None and b['x0'] <= c[1] < b['x1']]
        asst = [t + '@' + str(x) for (x, y, t) in ASSISTS.get(piece, []) if b['x0'] <= x < b['x1']]
        print('%-8s %5d-%5d | %-28s | cp %-22s | ASSIST %-14s | %s' % (b['id'], b['x0'], b['x1'], ','.join(en), ','.join(str(c[0]) for c in cp), ','.join(asst), b['ask'][:110]))
