"""Run 31 F item 4: re-skins of the Trials' enemies for the Forest (reuse before generating). Each source sheet is recoloured by
luminance onto a Forest ramp (dark to light; the ink stays the darkest step), its clip table copied, its numbers copied with the changes
given (the first-met tell >= 30 ticks), and a scene made with the source's script and a forest_<name> id.
  python tools/r31f/reskin.py   (all kinds below)"""
import json, os
from PIL import Image

KINDS = {
    # name: (source id, source script, ramp (dark..light), data changes)
    "sporemoth": ("mote_moth", "res://game/enemies/mote_moth/mote_moth.gd",
                  ["#12242a", "#2e5a50", "#5f9a80", "#9fd0a8", "#d0f0c8", "#f0fce8"],
                  {"name": "Spore Moth", "min_tell_f": 30, "attacks.dart.tell_f": 30,
                   "_note": "Run 31 F: the Trials' Mote Moth re-skinned for the Deep Forest's glowcap hollow (pale spores); the dart's tell 30 ticks (first met)."}),
    "root_thrall": ("thrall_lancer", "res://game/enemies/thrall_lancer/thrall_lancer.gd",
                    ["#0d1012", "#2a2420", "#4a3a2e", "#6e5640", "#9a7a52", "#c8a070"],
                    {"name": "Root Thrall", "_note": "Run 31 F: the Trials' Thrall Lancer re-skinned in bark for the Amber Clearing: a charger (its long coil = the tell)."}),
    "burrow_maw": ("gullet_miner", "res://game/enemies/gullet_miner/gullet_miner.gd",
                   ["#0a1214", "#1a2a2c", "#2e4644", "#4a6a5e", "#7a9a7e", "#b8c8a0"],
                   {"name": "Burrow Maw", "attacks.spit.tell_f": 30, "min_tell_f": 30, "_note": "Run 31 F: the Trials' Gullet Miner re-skinned in root and moss for the Root Shaft: it waits in the root wall and spits."}),
}


def hexc(h):
    h = h.lstrip('#'); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def recolour(src, ramp):
    """Rank-based: the drawing's distinct luminances sorted, cut into len(ramp) even shares (its shading survives any ramp)."""
    im = Image.open(src).convert('RGBA'); px = im.load()
    rc = [hexc(h) for h in ramp]
    lum = lambda r, g, b: int(0.3 * r + 0.59 * g + 0.11 * b)
    vals = sorted(lum(r, g, b) for (r, g, b, a) in im.get_flattened_data() if a) if hasattr(im, 'get_flattened_data') else sorted(lum(r, g, b) for (r, g, b, a) in im.getdata() if a)
    n = len(vals)
    cuts = [vals[min(n - 1, (n * (i + 1)) // len(rc))] for i in range(len(rc) - 1)]
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if not a:
                continue
            l = lum(r, g, b)
            k = sum(1 for c in cuts if l > c)
            px[x, y] = rc[k] + (255,)
    return im


def setk(d, key, v):
    parts = key.split('.')
    for p in parts[:-1]:
        d = d[p]
    d[parts[-1]] = v


for name, (sid, script, ramp, changes) in KINDS.items():
    out = f'assets/enemies/forest/{name}'
    os.makedirs(out, exist_ok=True)
    recolour(f'assets/enemies/{sid}/{sid}.png', ramp).save(f'{out}/{name}.png')
    meta = json.load(open(f'assets/enemies/{sid}/{sid}.json'))
    json.dump(meta, open(f'{out}/{name}.json', 'w'), indent=1)
    data = json.load(open(f'data/enemies/{sid}.json'))
    data['id'] = f'forest_{name}'
    for k, v in changes.items():
        setk(data, k, v)
    json.dump(data, open(f'game/enemies/forest/forest_{name}.json', 'w'), indent=1)
    cls = ''.join(w.capitalize() for w in name.split('_'))
    open(f'game/enemies/forest/{name}.tscn', 'w').write(f'''[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="{script}" id="1"]

[node name="{cls}" type="CharacterBody2D"]
script = ExtResource("1")
enemy_id = &"forest_{name}"
''')
    print(name, 'ok')
