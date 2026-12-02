# Run 31 W: the Wasteland's first two enemies as recolours of the Trials' sheets (WASTELAND.md §4): the Trooper (Thrall Lancer: dark iron
# + wine cape -> dust-khaki coat, grey-brown greatcoat, a brass flask tone) and the Grenadier (Gullet Miner: iron -> khaki, its lime -> Ichor
# amber). Palette map only (no new drawing, no scaling). Writes assets/enemies/wl_<id>/ and data/enemies/wl_<id>.json.
import json, sys, os, shutil
from PIL import Image
W = sys.argv[1]
KHAKI = {
    '#4a4e5c': '#5c5038',  # iron mid -> khaki
    '#2e2742': '#3a3226',  # iron dark -> khaki dark
    '#766c98': '#8a7a58',  # iron light -> khaki light
    '#b5b4d0': '#c2b08a',  # iron highlight -> dust highlight (kept bright: the blade/rim reads)
    '#1a1526': '#221c16',
    '#23202b': '#2a241c',
    '#4a4166': '#4a4030',
}
TROOPER = dict(KHAKI, **{'#4e1030': '#4a3c30', '#5a1e2e': '#5e4c3a', '#7a3f48': '#6b5a44'})
GREN = dict(KHAKI, **{'#3f9a2a': '#8a4410', '#7a2e3a': '#5e4c3a', '#5a1e2e': '#4a3c30', '#7a3f48': '#6b5a44'})
def hx(c): return tuple(int(c[i:i+2], 16) for i in (1, 3, 5))
def bake(src, dst, mapping, name, aura, note):
    im = Image.open(f'{W}/assets/enemies/{src}/{src}.png').convert('RGBA')
    m = {hx(k): hx(v) for k, v in mapping.items()}
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in m:
                px[x, y] = m[(r, g, b)] + (255,)
    os.makedirs(f'{W}/assets/enemies/{dst}', exist_ok=True)
    im.save(f'{W}/assets/enemies/{dst}/{dst}.png')
    sheet = json.load(open(f'{W}/assets/enemies/{src}/{src}.json'))
    sheet['id'] = dst
    json.dump(sheet, open(f'{W}/assets/enemies/{dst}/{dst}.json', 'w'), indent=1)
    d = json.load(open(f'{W}/data/enemies/{src}.json', encoding='utf-8'))
    d['id'] = dst; d['name'] = name; d['aura'] = aura
    d['_note'] = note + ' Built from ' + src + ' (its verb and numbers; art recoloured by rooms/wasteland/_build/bake_enemies.py).'
    json.dump(d, open(f'{W}/data/enemies/{dst}.json', 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
bake('thrall_lancer', 'wl_trooper', TROOPER, 'Trooper', '#6b5a44', 'Run 31 W: a ration soldier of the plain (the drink keeps him steady): coils, then a bayonet lunge (red, no parry).')
bake('gullet_miner', 'wl_grenadier', GREN, 'Grenadier', '#6b5a44', 'Run 31 W: a soldier behind sandbags lobbing Ichor grenades that burn the ground.')
MULE = {'#4a4166': '#5a5248', '#2e2742': '#3a342e', '#6b4c8a': '#6e6458', '#766c98': '#8a7a58', '#4a4e5c': '#5c5038',
        '#9c6a42': '#8a4410', '#6b4230': '#6b3a18', '#1a1526': '#221c16', '#23202b': '#2a241c'}
bake('ox_carrier', 'wl_mule', MULE, 'The Mule', '#6b5a44', "Run 31 W: the army's Ichor-fed draught beast in riveted iron barding, an amber glass tank on its back (the weak point).")
print('ok')
