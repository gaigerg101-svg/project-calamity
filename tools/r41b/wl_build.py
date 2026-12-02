# Run 41 B: the Wasteland's layout (docs/goal41/ITER_B.md, the room table). Run: python tools/r41b/wl_build.py <worktree> [--paint]
# World px, y down; the plain's walk line y 320; the room is 500 tall (pits to y 470), solids end at y 520. Reach (measured, Snow): running jump 172 across / 80 up; + double jump 292 / 143 up;
# + dash 260 / 80; both 384 / 142. The layout keeps to: one jump <= 150 across and <= 66 up; a double jump <= 250 across and <= 125 up; anything higher is the UPDRAFT (a vent), wider is a ring.
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from wl_lib import Piece, Walker, write

ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else '.'
PAINT = '--paint' in sys.argv
BASE = 520
TOP, BOTTOM = 0, 500
W_TOTAL = 16640  # grows with the sub-areas built so far (the place's far edge is the exit). Run 42 A: 15360 + the 2-screen night approach (w5); with F2 R42 ARRIVALS OFF the far edge stays at 15360 (`exit_off`)
OLD_END = 15360


def vent(p, x, foot, h, w=64, **kw):
    """A hot vent: its column's foot on the floor at y `foot`, h tall, x = the column's left edge (the item's x/y are the column's top-left)."""
    p.item('vent', x, foot - h, w=w, h=h, **kw)


def ride(p, vx, w, ytop, tx, ty, **kw):
    """The route step the bot has to make: walk to the vent's centre, jump, hold Jump up past ytop, steer to (tx, ty)."""
    st = {'op': 'ride', 'x': vx + w // 2, 'x0': vx, 'x1': vx + w, 'ytop': ytop, 'tx': tx, 'ty': ty}
    st.update(kw)
    p.route.append(st)


def sump(p, w, x0, y_lip, floor, width, far_y, vent_dx, vent_h, teach=False, period=0, phase=0, blow=100, tell=30, ring=None, route=True):
    """A pit with a vent on its floor and a far lip that is higher than any jump from the floor: the way across is the heat. The near wall has its plank stair (the way back)."""
    w._stop_before(x0 - 34)
    w.end()
    p.island([(x0 - 140, floor), (x0 + width + 140, floor)])  # the floor slab runs 140 px under both walls: no slot between its end and a wall's undercut face
    p.pit_stairs(x0, y_lip, floor, 'left')
    p.pits.append((x0, x0 + width, floor, y_lip))
    vx = x0 + width - vent_dx
    kw = {'teach': True} if teach else {}
    if period:
        kw.update(period=period, phase=phase, blow=blow, tell=tell)
    vent(p, vx, floor, vent_h, **kw)
    if route:
        p.route.append({'op': 'drop', 'x': x0 + 24, 'ty': floor})
    w.x, w.y = x0 + width, far_y
    w.pts = [(w.x, w.y)]
    if route:
        ride(p, vx, 64, far_y - 40, w.x + 40, far_y)
    return vx


def layers():
    """The painted bands, composed by tools/r41b/wl_bands.py from our own pictures (Run 31's sky + mid + near pieces, this run's PixelLab mid_c / mid_d with style = our kept mid_b): far 0.015 (the Fortress sky), mid 0.15
    (pylons, derrick and pipeline, the burst valve, the trench line and the Fortress mesa nearer), near 0.3 (the trench lips): spans for a 12800 px place = 640 + scroll x 12160."""
    A = 'res://art/arenas/wasteland/r41/'
    B = 'res://art/arenas/wasteland/r42/'  # Run 42 A (tools/r42a/arrive_art.py): the ARRIVALS-only layers (skipped with F2 R42 ARRIVALS OFF)
    return [{'id': 'far_0', 'path': A + 'far.png', 'scroll': 0.015, 'x': 0, 'y': 0},
            {'id': 'mid_0', 'path': A + 'mid.png', 'scroll': 0.15, 'x': 0, 'y': 0},
            {'id': 'near_0', 'path': A + 'near.png', 'scroll': 0.3, 'x': 0, 'y': 25},
            {'id': 'mid_1', 'path': B + 'mid_arr.png', 'scroll': 0.15, 'x': 2500, 'y': 0, 'arrive': True},
            {'id': 'near_1', 'path': B + 'near_arr.png', 'scroll': 0.3, 'x': 4400, 'y': 25, 'arrive': True},
            {'id': 'arr_ribtip', 'path': B + 'ribtip.png', 'scroll': 1.0, 'x': 70, 'y': 192, 'arrive': True}]


def lorry(p, w):
    """The wrecked lorry (Run 31's kit piece, 181 x 79): its drawn silhouette is the collider (runs of columns whose tops agree within 5 px, one solid each: the cab is lower than the bed); he climbs on to its roof
    (a double jump), walks its length and drops off the far end. The route steps are written here."""
    from PIL import Image
    im = Image.open(os.path.join(ROOT, 'art/arenas/wasteland/props/lorry.png')).convert('RGBA')
    wd, ht = im.size
    w.flat(90)
    x0 = w.x
    surf = w.y
    tops = []
    for xx in range(wd):
        t = next((yy for yy in range(ht) if im.getpixel((xx, yy))[3] > 0), ht)
        tops.append(t)
    runs = []
    for xx, t in enumerate(tops):
        if t >= ht - 4:
            runs.append(None)
            continue
        if runs and runs[-1] is not None and abs(runs[-1][2] - t) <= 16:  # steps under 16 px are one shelf (a person hops small steps; a bot should not have to)
            r = runs[-1]
            runs[-1] = (r[0], xx, r[2], r[3] + [t])
        else:
            runs.append((xx, xx, t, [t]))
    shelves = []
    for r in runs:
        if r is None or r[1] - r[0] + 1 < 20:
            continue
        top = surf - ht + sorted(r[3])[len(r[3]) // 2] + 1
        p.wall(x0 + r[0], top, r[1] - r[0] + 1, surf - top)
        shelves.append((x0 + r[0], top, r[1] - r[0] + 1))
    p.meta['props'].append({'kind': 'lorry', 'x': x0 + wd // 2})
    w._stop_before(x0 - 40)
    w._jump(x0 - 34, surf, shelves[0][0] + shelves[0][2] // 2, shelves[0][1])
    for (a_, b_) in zip(shelves, shelves[1:]):  # a hop from each shelf to the next (the cab roof to the bed): one explicit jump, never a reactive one
        p.route.append({'op': 'walk', 'x': a_[0] + a_[2] - 14})
        p.route.append({'op': 'jump', 'x': a_[0] + a_[2] - 8, 'tx': b_[0] + 40, 'ty': b_[1], 'dj': 0, 'dash': 0})
    p.route.append({'op': 'walk', 'x': x0 + wd - 30})
    p.route.append({'op': 'drop', 'x': x0 + wd + 10, 'ty': surf})
    w.flat(wd + 40)


def wire(p, w):
    """A wire coil to jump: a solid 40 x 26 block on the walk line (the drawn coil is its collider), a run-up before it and the landing after."""
    w.flat(60)
    x = w.x
    p.wall(x, w.y - 26, 40, 26)
    p.meta['props'].append({'kind': random_wire(x), 'x': x + 20})
    w._stop_before(x - 30)
    w._jump(x - 30, w.y, x + 74, w.y)
    w.flat(40 + 40)


def random_wire(x):
    return 'wire_s' if (x // 40) % 2 == 0 else 'wire_s2'


# life at the hero's depth (the lead's 1x note: every screen at least one thing on the walk line): x, kind (kit pieces of Run 31: sandbags, soldiers, lamps; drawn here: pickets with wire, drums, tank traps)
W1_PROPS = [(420, 'picket', {'n': 3}), (560, 'sandbags_s'), (760, 'sandbags_s2'), (830, 'barrel'), (1170, 'picket', {'n': 2}), (1380, 'sandbags_s3'), (1330, 'barrel'),
            (1905, 'soldier_s2'), (2000, 'picket', {'n': 3}), (2250, 'hedgehog'), (2400, 'sandbags_s'), (2438, 'sandbags_s3'), (2700, 'barrel'), (2860, 'picket', {'n': 2})]
W2_PROPS = [(3420, 'barrel'), (3600, 'picket', {'n': 3}), (4250, 'hedgehog'), (4800, 'sandbags_s2'), (4860, 'barrel'), (5700, 'picket', {'n': 3}), (5790, 'sandbags_s'),
            (5900, 'barrel'), (6150, 'hedgehog'), (6700, 'barrel'), (6760, 'sandbags_s3')]


def add_props(p, rows):
    for r in rows:
        d = {'x': r[0], 'kind': r[1]}
        if len(r) > 2:
            d.update(r[2])
        p.meta['props'].append(d)


MARKS = []


def mark(w, name):
    MARKS.append((name, w.x, w.y))


def w1(p, w, cp):
    """W1 the Ash Line: the updraft taught alone (x 0..3210)."""
    cp.append({'id': 'cp_w1_0', 'x': 96, 'y': 320})
    # 1a Threshold (0..640): ash stubble from the Rib Gate, a low dune, the fallen soldier at his picket
    w.flat(300).slope(130, -22).flat(70).slope(140, 22)
    p.meta['props'] += [{'kind': 'soldier_s', 'x': 262}, {'kind': 'lantern_dead', 'x': 150}]
    add_props(p, W1_PROPS)
    mark(w, '1a end')
    # 1b The Trooper's Rise (640..1330): the first soldier, alone, on a rise (he stands uphill and coils)
    w.flat(90).slope(230, -52).flat(160)
    p.item('spawn', w.x - 80, w.y, kind='trooper', id='w1_a', wake=300)
    w.slope(210, 52)
    mark(w, '1b end')
    # 1c The Sump (1330..2360): a 130 px drop, a 420 px floor, a far lip 60 px higher than the near one; the heat is the only way across
    w.flat(110)
    x0 = w.x
    sump(p, w, x0, 320, 450, 420, 260, 120, 250, teach=True)
    w.flat(500)
    mark(w, '1c end')
    # 1d The Lamp at the Wire (2360..3210): a lit lamp on the plateau (rest + checkpoint), a descent to the plain, a wire coil to jump, a shallow ditch with a second vent
    # (the heat lifts him above the Trooper on the far lip, or he fights it from the ditch), ash to the next area
    p.item('lantern', w.x - 300, w.y, id='w1_rest')
    cp.append({'id': 'cp_w1_1', 'x': w.x - 300, 'y': 260})
    w.flat(120).slope(280, 60)
    w.flat(60)
    wire(p, w)
    w.flat(30)
    x1 = w.x
    sump(p, w, x1, 320, 380, 220, 312, 120, 150)
    p.item('spawn', w.x + 110, w.y, kind='trooper', id='w1_b', wake=280)
    mark(w, '1d end')
    p.meta['subs'][0]['x1'] = int(w.x)


def w2(p, w, cp):
    """W2 the Wire Field: the breath (x 3210..6660). Wire rows and soldiers, then craters whose vents BREATHE (a tell, a blow, a rest), then the nest on its mound with a flank vent."""
    p.meta['subs'].append({'id': 'w2', 'x0': int(w.x), 'x1': W_TOTAL})
    add_props(p, W2_PROPS)
    cp.append({'id': 'cp_w2_start', 'x': int(w.x) + 40, 'y': 320})
    # 2a Wire Rows: the soldiers drive him into the wire; the jump is the answer
    w.slope(160, 8).flat(100)
    wire(p, w)
    w.flat(160)
    p.item('spawn', w.x + 100, w.y, kind='trooper', id='w2_a', wake=300)
    w.flat(120)
    lorry(p, w)
    wire(p, w)
    w.flat(100)
    p.item('spawn', w.x + 160, w.y, kind='trooper', id='w2_b', wake=300)
    mark(w, '2a end')
    # 2b The Breathing Ground: two craters; the first exhales every 4.5 s (a plume and a glowing grate 30 frames before), the far lip is 90 px above the near one
    x0 = w.x
    sump(p, w, x0, 320, 450, 320, 230, 100, 250, period=270, blow=110, phase=0)
    w.flat(60)
    cp.append({'id': 'cp_w2_0', 'x': w.x, 'y': w.y})
    w.flat(60).slope(300, 90).flat(80)
    x1 = w.x
    sump(p, w, x1, 320, 470, 360, 290, 120, 260, period=300, blow=110, phase=130)
    w.flat(100).slope(120, 30).flat(120)
    mark(w, '2b end')
    # 2c The Nest Flank: a Trooper to pull, the nest on a 90 px mound, a vent at the mound's flank
    p.item('spawn', w.x + 80, w.y, kind='trooper', id='w2_c', wake=320)
    w.flat(380)
    face = w.x + 30
    vent(p, face - 110, 320, 170, 64)
    p.route.append({'op': 'walk', 'x': face - 150})
    w.flat(30).up(90)
    ride_x = face - 110
    p.route.append({'op': 'ride', 'x': ride_x + 32, 'x0': ride_x, 'x1': ride_x + 64, 'ytop': 190, 'tx': face + 80, 'ty': w.y})
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': face + 150}, {'kind': 'sandbags_s2', 'x': face + 188}]
    p.item('spawn', w.x + 150, w.y, kind='grenadier', id='w2_n', wake=360)
    w.flat(190).slope(150, 90).flat(40)
    mark(w, '2c end')
    # 2d The Lorry Lantern: the lamp, the searchlight, a breath of quiet
    w.flat(60)
    p.item('lantern', w.x + 40, w.y, id='w2_rest')
    cp.append({'id': 'cp_w2_1', 'x': w.x + 40, 'y': w.y})
    mark(w, '2d end')


def pit_floor(p, x_a, x_b, floor, lip_y, stairs_left=True, stairs_right=False):
    """A pit's floor slab (140 px under each wall) with a plank stair up its walls: the way back from a fall (one stage, never the area)."""
    p.island([(x_a - 140, floor), (x_b + 140, floor)])
    if stairs_left:
        p.pit_stairs(x_a, lip_y, floor, 'left')
    if stairs_right:
        p.pit_stairs(x_b, lip_y, floor, 'right')


def pillar(p, x, top, w=96):
    """A rock pillar standing in a pit: its top is a landing; a plank stair up its side."""
    p.island([(x, top), (x + w, top)])
    p.pit_stairs(x, top, 470, 'right', w=56)


W3_PROPS = [(7040, 'barrel'), (7180, 'picket', {'n': 2})]


def w3(p, w, cp):
    """W3 the Bleeding Pipe: the updraft with the grapple and the dash. 3a the ditch under the pipe, 3b the trestle swing, 3c the bellows, 3d the valve (a rest)."""
    X3 = int(w.x)
    p.meta['subs'][-1]['x1'] = X3
    p.meta['subs'].append({'id': 'w3', 'x0': X3, 'x1': W_TOTAL})
    cp.append({'id': 'cp_w3_start', 'x': X3 + 40, 'y': 320})
    # 3a The Ditch Under the Pipe: the pipeline hangs 170 px over the lip, out of a double jump; the heat in the middle of the ditch carries him up through the pipe's catwalk
    w.flat(140)
    x0 = int(w.x)
    pipe_x, pipe_y, pw = x0 + 70, 150, 203
    vx = sump(p, w, x0, 320, 430, 360, 320, 360 - 150, 300, route=False)
    p.plat(pipe_x, pipe_y, pw)
    p.meta['props'].append({'kind': 'pipe', 'x': pipe_x + pw // 2, 'top': pipe_y})
    p.route.append({'op': 'drop', 'x': x0 + 24, 'ty': 430})
    ride(p, vx, 64, 130, pipe_x + 100, pipe_y)
    p.route.append({'op': 'walk', 'x': pipe_x + pw - 26})
    p.route.append({'op': 'jump', 'x': pipe_x + pw - 14, 'tx': x0 + 360 + 50, 'ty': 320, 'dj': 0, 'dash': 0})
    p.item('spawn', vx + 32, 430, kind='kite', id='w3_kite', wake=360)  # lane E's Flare Kite (Run 42): over the ditch's vent, the floor under it is the ditch's (y 430)
    p.item('spawn', w.x + 70, w.y, kind='trooper', id='w3_a', wake=300)  # on the far lip, 70 px from the ditch (not on the catwalk: a fight on a one-way plank knocked the bot into the ditch 8 times; not at 3b's vent)
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': x0 + 400}, {'kind': 'barrel', 'x': x0 + 540}]
    mark(w, '3a end')
    w.flat(300)
    # 3b The Trestle Swing (the GRAPPLE, a new use): the ring hangs from a gantry over a 380 px chasm, 200 px up and 200 px out: out of the hook's 240 from the ground, in range from the top of the heat at the lip;
    # the far catwalk is 150 px higher than the near lip
    x1 = int(w.x)
    cw_ = 380
    ring_x, ring_y = x1 + 160, 120
    vent(p, x1 - 76, 320, 190)
    p.item('ring', ring_x, ring_y)
    w._stop_before(x1 - 34)
    w.end()
    pit_floor(p, x1, x1 + cw_, 470, 320)
    p.pits.append((x1, x1 + cw_, 470, 320))
    p.route.append({'op': 'ride', 'x': x1 - 76 + 32, 'x0': x1 - 76, 'x1': x1 - 12, 'ytop': 150, 'tx': x1 + cw_ + 70, 'ty': 170, 'rx': ring_x, 'ry': ring_y})
    w.x, w.y = x1 + cw_, 170
    w.pts = [(w.x, w.y)]
    w.flat(260)
    p.meta['props'].append({'kind': 'gallows', 'x': x1 + 100, 'xl': x1 - 120, 'yl': 320, 'xr': x1 + cw_ + 200, 'yr': 170, 'beam_y': 96, 'ring_x': ring_x, 'ring_y': ring_y})
    p.meta['props'] += [{'kind': 'sandbags_s2', 'x': x1 + cw_ + 120}, {'kind': 'barrel', 'x': x1 + cw_ + 230}]
    cp.append({'id': 'cp_w3_1', 'x': w.x - 80, 'y': 170})
    # 3b2 The Long Swing (the first swing he cannot stop halfway): a 600 px chasm, two rings on the gantry; ring A is in the hook's reach from the catwalk's end (190 px), ring B is 400 px out: only reachable
    # from the hang at A (220 px on): hook, swing, throw again from the hold, let go onto the far catwalk 60 px under the ring
    xe = int(w.x)
    cw2 = 600
    ax2, ay2 = xe + 170, 112
    bx2, by2 = xe + 390, 112
    w._stop_before(xe - 34)
    w.end()
    pit_floor(p, xe, xe + cw2, 470, 170, stairs_left=True)
    p.pits.append((xe, xe + cw2, 470, 170))
    p.item('ring', ax2, ay2)
    p.item('ring', bx2, by2)
    p.route.append({'op': 'hook', 'x': xe - 16, 'rx': ax2, 'ry': ay2, 'tx': xe + cw2 + 60, 'ty': 170, 'more': [[bx2, by2]]})
    w.x, w.y = xe + cw2, 170
    w.pts = [(w.x, w.y)]
    w.flat(220)
    p.meta['props'].append({'kind': 'gallows', 'x': xe + 300, 'xl': xe - 110, 'yl': 170, 'xr': xe + cw2 + 150, 'yr': 170, 'beam_y': 84, 'rings': [[ax2, ay2], [bx2, by2]]})
    cp.append({'id': 'cp_w3_1b', 'x': w.x - 100, 'y': 170})
    mark(w, '3b2 end')
    w.slope(280, 150).flat(110)
    # 3b3 The Quarry (the tall shaft, climbing on the ground's breath): a ramp down into a basin 150 px below the plain, a 340 px cliff on its far side with a plank ledge halfway; two breathing vents in anti-phase (240 f,
    # the second 120 f behind) lift him ledge to ledge to the top: nothing else gets him out but the ramp he came by
    xq = int(w.x)
    w.slope(360, 150)
    w.flat(250)
    xwq = int(w.x)
    w._stop_before(xwq - 40)
    w._go(w.x, w.y - 340)
    p.pits.append((xq, xwq, 470, 320, 0))
    p1 = (xwq - 124, 300, 130)
    p.plat(*p1)
    v0x = xwq - 112
    vent(p, v0x, 470, 180, period=240, phase=0, blow=100)
    vent(p, v0x, 300, 175, period=240, phase=120, blow=100)
    p.route.append({'op': 'ride', 'x': v0x + 32, 'x0': v0x, 'x1': v0x + 64, 'ytop': 290, 'tx': p1[0] + 60, 'ty': 300})
    p.route.append({'op': 'ride', 'x': v0x + 32, 'x0': v0x, 'x1': v0x + 64, 'ytop': 125, 'tx': xwq + 60, 'ty': 130})
    w.flat(240)
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': xwq + 120}, {'kind': 'barrel', 'x': xwq + 200}]
    cp.append({'id': 'cp_w3_q', 'x': xwq + 140, 'y': 130})
    w.slope(300, 190).flat(150)
    mark(w, '3b3 end')
    w.flat(60)
    mark(w, '3b end')
    # 3c The Bellows (the DASH, a new use; numbers from tools/r41b/wl_reach.gd): a vent lifts him to 15 px under a catwalk's height, 110 px away from the column's edge: unaided he reaches 78 px sideways there,
    # a dash or a double jump alone 82-84, a dash then a double jump 192: the ledge needs both. Two such hops along the pipeline's catwalk (planks on trestles) over a 1100 px pit; both vents breathe
    # (240 f), the second a beat behind the first. A fall = the plank stair back up the near wall (one stage, never the area).
    x2 = int(w.x)
    total = 1100
    w._stop_before(x2 - 34)
    w.end()
    pit_floor(p, x2, x2 + total, 470, 320, stairs_left=True, stairs_right=True)
    p.pits.append((x2, x2 + total, 470, 320))
    v1x = x2 - 76
    vent(p, v1x, 320, 190, period=240, phase=0, blow=100)
    l1 = (x2 + 98, 145, 170)
    l2 = (x2 + 418, 145, 130)
    px_, pw_ = x2 + 640, 96
    p.island([(px_, 390), (px_ + pw_, 390)])
    p.pit_stairs(px_, 390, 470, 'right', w=56)
    v2x = px_ + 32
    vent(p, v2x, 390, 240, period=240, phase=110, blow=100)
    l3 = (v2x + 64 + 110, 165, 280)
    for (lx, ly, lw) in (l1, l2, l3):
        p.plat(lx, ly, lw)
    p.route.append({'op': 'ride', 'x': v1x + 32, 'x0': v1x, 'x1': v1x + 64, 'ytop': 130, 'tx': l1[0] + 70, 'ty': 145, 'dash': 1})
    p.route.append({'op': 'walk', 'x': l1[0] + l1[2] - 22})
    p.route.append({'op': 'jump', 'x': l1[0] + l1[2] - 10, 'tx': l2[0] + 50, 'ty': 145, 'dj': 0, 'dash': 0})
    p.route.append({'op': 'walk', 'x': l2[0] + l2[2] - 16})
    p.route.append({'op': 'drop', 'x': l2[0] + l2[2] + 8, 'tx': px_ + 48, 'ty': 390})
    p.route.append({'op': 'ride', 'x': v2x + 32, 'x0': v2x, 'x1': v2x + 64, 'ytop': 150, 'tx': l3[0] + 70, 'ty': 165, 'dash': 1})
    p.route.append({'op': 'walk', 'x': l3[0] + l3[2] - 18})
    p.route.append({'op': 'drop', 'x': x2 + total + 6, 'ty': 320})
    w.x, w.y = x2 + total - 40, 320
    w.pts = [(w.x, w.y)]
    cp.append({'id': 'cp_w3_2', 'x': x2 - 60, 'y': 320})
    mark(w, '3c end')
    # 3d The Cracked Valve (rest): a lamp, a burst pipe spilling amber into the ditch, a quiet plain
    w.flat(160)
    p.item('lantern', w.x + 20, w.y, id='w3_rest')
    cp.append({'id': 'cp_w3_3', 'x': w.x + 20, 'y': w.y})
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': w.x + 120}, {'kind': 'barrel', 'x': w.x + 200}, {'kind': 'hedgehog', 'x': w.x + 300}]
    w.flat(520)
    mark(w, '3d end')


def w4(p, w, cp):
    """W4 the Trench: the army's own line, sunk 120 px below the plain: 4a down to the line, 4b the Mule's trench (a dugout vent lifts him to the duckboard bridge over it), 4c the railhead rise
    (the vent at the trench's end lifts him out onto the plain: the rails far ahead)."""
    X4 = int(w.x)
    p.meta['subs'][-1]['x1'] = X4
    p.meta['subs'].append({'id': 'w4', 'x0': X4, 'x1': W_TOTAL})
    cp.append({'id': 'cp_w4_start', 'x': X4 + 40, 'y': 320})
    # 4a Down to the Line: sandbag-lined ramp into the trench, a lamp at its foot, the dying soldier's alcove
    w.flat(60)
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': w.x + 30}, {'kind': 'barrel', 'x': w.x + 90}]
    w.slope(250, 120)
    xs = int(w.x)
    p.item('lantern', xs + 80, w.y, id='w4_a')
    cp.append({'id': 'cp_w4_a', 'x': xs + 80, 'y': 440})
    p.meta['props'] += [{'kind': 'soldier_s2', 'x': xs + 230, 'pit': True}, {'kind': 'barrel', 'x': xs + 300, 'pit': True}, {'kind': 'sandbags_s3', 'x': xs + 360, 'pit': True}]
    # 4b The Mule's Trench: a dugout vent (steady) beside a duckboard bridge over the trench; the Mule below, a Trooper behind it
    vx = xs + 440
    w.flat(vx - w.x)
    vent(p, vx, 440, 130)
    bridge = (vx + 64 + 40, 330, 200)
    p.plat(*bridge)
    p.route.append({'op': 'ride', 'x': vx + 32, 'x0': vx, 'x1': vx + 64, 'ytop': 310, 'tx': bridge[0] + 50, 'ty': 330})
    p.route.append({'op': 'walk', 'x': bridge[0] + bridge[2] - 20})
    p.route.append({'op': 'drop', 'x': bridge[0] + bridge[2] + 6, 'ty': 440})
    p.item('spawn', bridge[0] + bridge[2] // 2, 330, kind='kite', id='w4_kite', wake=360)  # lane E's Flare Kite: over the plank before the Mule's room (its floor is the duckboards, y 330)
    p.item('spawn', vx + 450, 440, kind='mule', id='w4_m', wake=420)  # E's probe (04:55): the first slam hit every cold run; 120 px further from the trench's entry = more time to read the 44 f tell
    # 4b2 The Second Bridge (a FIGHT room: no vent stands here, the second Mule's slam opens one 60 px in front of it, 90 frames: the fight that hands him the updraft, E's SLAM VENT): a duckboard bridge at y 330
    # over the trench floor, the Mule at its far end, a Trooper behind it
    bridge2 = (vx + 650, 330, 260)
    p.plat(*bridge2)
    p.item('spawn', vx + 950, 440, kind='mule', id='w4_m2', wake=460)
    p.item('spawn', vx + 1180, 440, kind='trooper', id='w4_t', wake=300)
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': vx + 560, 'pit': True}, {'kind': 'barrel', 'x': vx + 620, 'pit': True}, {'kind': 'sandbags_s2', 'x': vx + 1060, 'pit': True}, {'kind': 'barrel', 'x': vx + 1120, 'pit': True}]
    cp.append({'id': 'cp_w4_b', 'x': vx + 560, 'y': 440})
    w.flat(1330)
    mark(w, '4b end')
    # 4c The Railhead Rise: the trench ends in a 190 px wall; the heat at its foot lifts him out onto the plain, the rails beyond
    xw = int(w.x)
    ev = xw - 90
    vent(p, ev, 440, 200)
    p.pits.append((xs - 40, xw, 440, 320, 120))
    w._stop_before(xw - 40)
    w._go(w.x, w.y - 190)  # the wall (a vertical step; the route is the ride below, not a jump)
    p.route.append({'op': 'ride', 'x': ev + 32, 'x0': ev, 'x1': ev + 64, 'ytop': 250, 'tx': xw + 70, 'ty': 250})
    w.flat(120)
    p.item('lantern', w.x + 20, w.y, id='w4_rest')
    cp.append({'id': 'cp_w4_rest', 'x': w.x + 20, 'y': w.y})
    p.meta['props'] += [{'kind': 'sandbags_s', 'x': w.x + 120}, {'kind': 'hedgehog', 'x': w.x + 200}, {'kind': 'picket', 'x': w.x + 260, 'n': 3}]
    w.flat(440)
    mark(w, '4c end')


def w5(p, w, cp):
    """T3 (Run 42 A): the night approach, x 15360-16640 (two screens past Run 41's far edge). The Railhead Rise's lamp (w4_rest, 15221) is the rest; from it the plain runs on and a little down toward the trench's
    mouth, the grade goes from dusk to night over its length, and the mast stands far off in the mid band (mid_arr.png). A show and a quiet: no enemy, no hazard, a few wrecks and a picket to walk past."""
    X5 = int(w.x)
    p.meta['subs'][-1]['x1'] = X5
    p.meta['subs'].append({'id': 'w5', 'x0': X5, 'x1': W_TOTAL})
    w.flat(160).slope(300, 12).flat(40)
    p.item('lantern', w.x + 20, w.y, id='w5_rest')  # the REST (the lead, head 2): a lamp and a checkpoint, then a first look up
    cp.append({'id': 'cp_w5', 'x': int(w.x) + 20, 'y': int(w.y)})
    w.flat(70).slope(260, -8).flat(120)
    p.item('spawn', w.x + 100, w.y, kind='kite', id='w5_kite', wake=360)  # lane E's Flare Kite hangs over the plain ahead of the lamp: the approach's one thing to look up at
    w.flat(120).slope(210, 6)
    add_props(p, [(15520, 'picket', {'n': 3}), (15640, 'barrel'), (15790, 'hedgehog'), (15900, 'sandbags_s2'), (15940, 'barrel'), (16080, 'picket', {'n': 2}), (16200, 'sandbags_s3'),
                  (16330, 'hedgehog'), (16440, 'sandbags_s'), (16470, 'barrel'), (16560, 'picket', {'n': 2})])
    mark(w, '5 end')


def build():
    p = Piece('place41', W_TOTAL, TOP, BOTTOM, BASE, (96, 320), nxt='pass_end')
    p.meta['subs'] = [{'id': 'w1', 'x0': 0, 'x1': 3210}]
    p.meta['layers'] = layers()
    p.meta['exit_off'] = OLD_END
    p.meta['grade'] = [[0, 0.87, 0.92, 1.10], [1200, 0.95, 0.97, 1.04], [1900, 1.0, 1.0, 1.0], [15200, 1.0, 1.0, 1.0], [16300, 0.58, 0.62, 0.84]]  # the Rib Gate's cold dusk -> the Wasteland's own -> night
    p.meta['enemy_scenes'] = ['res://game/enemies/wasteland/trooper.tscn', 'res://game/enemies/wasteland/grenadier.tscn', 'res://game/enemies/wasteland/mule.tscn']
    w = Walker(p, 0, 320)
    cp = p.meta['checkpoints']
    w1(p, w, cp)
    if W_TOTAL > 3300:
        w2(p, w, cp)
    if W_TOTAL > 7100:
        w3(p, w, cp)
    if W_TOTAL > 11000:
        w4(p, w, cp)
    w.flat(OLD_END - w.x)
    if W_TOTAL > OLD_END:
        w5(p, w, cp)
    w.flat(W_TOTAL - w.x)
    w.end()
    return p


if __name__ == '__main__':
    from wl_shape import shape_piece
    pc = build()
    pc = shape_piece(pc)
    if PAINT:
        import wl_paint
        sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'r42a'))
        import approach_dress
        wl_paint.paint(pc, ROOT, first_chunk=24 if '--new' in sys.argv else 0, dress=approach_dress.dress if '--new' in sys.argv else None)
    n = write(pc, ROOT)
    for m in MARKS:
        print('mark', m)
    print('place41', n, 'chunks, ground', len(pc.ground), 'plats', len(pc.plats), 'items', len(pc.items))
