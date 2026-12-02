# Run 37 W: the Snow's layouts (docs/goal37/MAP.md). Run: python rooms/snow/_build/build_snow.py <worktree>   (writes rooms/snow/*.tscn, chunks, data/snow/*.json)
# World px, y down; the walk line of a flat piece is y 320. The TRAIL is S1 (x 0..5119, the floor climbs 360 px over its length) + S2 (x 5120..11519, flat at y -40 with pits).
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from snowlib import Piece, write

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
S2 = 5120  # the world x where S2 starts in the trail


def add_beats(p, sub, x0, rows):
    for i, (bid, ask) in enumerate(rows):
        p.meta['beats'].append({'id': bid, 'sub': sub, 'x0': x0 + i * 640, 'x1': x0 + (i + 1) * 640, 'ask': ask})


def cairn(p, cx, floor, w=36, h=48, ring=None, shelter=True):
    """A windbreak cairn standing on the floor at cx (centre); its lee is the left (the wind blows against a rightward walk)."""
    p.wall(cx - w // 2, floor - h, w, h)
    if shelter:
        p.meta['shelters'].append([cx - 70, floor - 90, 70 + w // 2, 90])
    if ring is not None:
        p.item('ring', cx, floor - h - ring)


def gap_ring(p, x0, x1, ring_dy=60, floor=-40, pit_floor=320, stairs=True, ring_x=None):
    """A pit between two islands (the islands are drawn by the caller): its floor slab, a ring over it, the way out up its left wall."""
    p.island([(x0, pit_floor), (x1, pit_floor)])
    rx = ring_x if ring_x is not None else (x0 + x1) // 2
    p.item('ring', rx, floor - ring_dy)
    if stairs:
        p.pit_stairs(x0, floor, pit_floor, 'left')
    p.pits.append((x0, x1, pit_floor, floor))
    p.meta['lights'].append({'kind': 'ichor', 'x': (x0 + x1) // 2, 'y': pit_floor - 6, 'w': x1 - x0})


def trail():
    """S1 the Fir Line (x 0..5119) and S2 the Cairn Trail (x 5120..11519) as ROOMS: every screen asks for a vertical move (a bank, a hump, a wall with planks, a
    gully, a tower, a chasm of ledges, a hook gap). The Walker draws the walk line and writes the route SnowBot has to be able to run."""
    from snowlib import Walker
    S2 = S2_R40 if R38 else globals()['S2']  # Run 40 A: S1 is a screen longer in the shaped layout (the crown road), so S2 starts later
    TW = TRAIL_W_R40 if R38 else 11520
    p = Piece('trail', TW, TRAIL_TOP_R40 if R38 else -360, 360, 420, (200, 320), nxt='res://rooms/snow/falls.tscn')
    p.meta['subs'] = [{'id': 's1', 'x0': 0, 'x1': S2}, {'id': 's2', 'x0': S2, 'x1': TW}]
    p.meta['bands'] = [{'sub': 'trail', 'x0': 0, 'json': 'res://art/arenas/snow/trail/layers%s.json' % ('_r38' if R38 else '')}]  # lane A's one picture set for S1+S2 (R38: the grounded near band, the extended branches)
    w = Walker(p, 0, 320)
    # ---------------- S1 the Fir Line: 8 screens of rooms, the floor climbs 360 px in all
    p.item('slot', 220 if R38 else 320, 320, id='SL0')
    p.meta['slots'].append({'id': 'SL0', 'sub': 's1', 'x': 320, 'y': 320})
    if R38:  # E's frost-rimed stump (the Snow's parry lesson) alone on the first level floor: 210 px of level ground each side, before the first Pilgrim
        w.flat(240).up(40).flat(360)
        p.item('spawn', 450, 280, kind='stump', id='s1_stump')
    else:
        w.flat(300).up(40).flat(300)                               # a: arrive, a snowbank
    w.flat(60).climb(360).flat(160)                                # b: fir tower A: 360 up the trunk, the canopy, six steps down
    canopy_y, canopy_x = w.y, w.x                                   # (before the stair down) the top of tower A
    p.secret('LC1', (canopy_x - 80, canopy_y), [(canopy_x - 130, canopy_y - 56, 70), (canopy_x - 50, canopy_y - 112, 70), (canopy_x + 40, canopy_y - 168, 70), (canopy_x + 130, canopy_y - 224, 100)])  # a view from above the firs
    w.stair_down(6, 60, 64).flat(40)
    w.stair_up(3, 56, 64).flat(140)                                # c: the hump with the first Pilgrim on its top
    p.item('spawn', w.x - 70, w.y, kind='pilgrim', id='s1_a')
    w.stair_down(3, 56, 64)
    w.flat(60).climb(180).flat(120)                                # d: a wall of 130 with planks, then the ravine (a pit with a floor, the stair out)
    p.item('spawn', w.x + 200, w.y, kind='pilgrim', id='s1_b')
    w.gap(150, floor_pit=312).flat(120)
    cp1 = (w.x, w.y)                                               # the checkpoint after the ravine
    p.meta['drifts'] += [[w.x - 100, w.x + 180]]
    w.flat(40).up(40).flat(120).up(40).flat(150)                   # e: two ledges up and a calm
    p.secret('LC2', (w.x - 100, w.y), [(w.x - 140, w.y - 56, 70), (w.x - 60, w.y - 112, 70), (w.x + 30, w.y - 168, 70), (w.x + 120, w.y - 224, 110)], rest=True)  # a rest up in the firs: the way back down is a drop
    w.flat(30).down(170).flat(50)                                  # f: the gully: a cairn on its floor, the wall out
    p.wall(w.x, w.y - 48, 36, 48)
    w.flat(250).climb(170).flat(100)
    p.item('spawn', w.x + 60, w.y, kind='pilgrim', id='s1_c')
    w.flat(160)
    w.flat(40).climb(300).flat(200)                                # g: fir tower B: 300 up, a canopy, the long drop
    if R38:  # Run 40 A: the crown road (N1) and the laden descent (N2) instead of the long drop and the three ledges
        crown_road(p, w)
    else:
        w.down(300)
        w.flat(40).chasm(380, [(80, w.y - 50, 70), (190, w.y - 100, 70), (300, w.y - 50, 70)], pit_floor=312)  # h: three ledges over a pit
        w.flat(60)
    # the last stretch climbs to the Forest-to-Snow height the next sub-area starts at (y -40)
    need = -40 - w.y
    assert need <= 0, ('S1 ends below -40', w.y)
    rest = S2 - w.x - 140
    assert rest > 300, ('S1 is too long', w.x)
    assert abs(need) / (rest - 320) <= 0.3, ('the last climb is too steep', need, rest)
    w.slope(rest - 320, need)                                      # j: a long gentle climb to the lantern
    p.meta['drifts'] += [[w.x - 220, w.x - 60]]
    w.flat(160)
    p.item('lantern', w.x, w.y, id='s1_rest')
    p.meta['lights'] += [{'kind': 'lantern', 'x': w.x, 'y': w.y - 44}]
    w.flat(160)
    p.item('pole', w.x - 40, w.y)
    assert abs(w.y - (-40)) <= 2, w.y
    w.flat(S2 - w.x)
    p.meta['checkpoints'] += [{'id': 'cp_s1_0', 'x': 200, 'y': 320}, {'id': 'cp_s1_1', 'x': cp1[0], 'y': cp1[1]}]
    if R38:  # Run 40 A: nine screens (the crown road and the laden descent are rooms of their own)
        add_beats(p, 's1', 0, [('s1_a', 'arrive: the first flakes, firs, the threshold, a snowbank'), ('s1_b', 'fir tower A: 300 up the trunk, a canopy, five steps down'),
                               ('s1_c', 'the hump with the first Pilgrim on its top'), ('s1_d', 'a wall with planks, then the ravine and its stair'), ('s1_e', 'two ledges up, a calm, the second Pilgrim'),
                               ('s1_f', 'the gully, a cairn on its floor, the wall out, the third Pilgrim'), ('s1_g', 'fir tower B: 300 up to its crown, the first dash gap'),
                               ('s1_n1', 'the crown road: dash gaps between fir crowns 300 px over the pits, a fall costs the stair back'),
                               ('s1_n2', 'the laden descent: planks down to a hollow, a Pilgrim met from above, the climb to the lantern')])
    else:
        add_beats(p, 's1', 0, [('s1_a', 'arrive: the first flakes, firs, the threshold, a snowbank'), ('s1_b', 'fir tower A: 300 up the trunk, a canopy, five steps down'),
                               ('s1_c', 'the hump with the first Pilgrim on its top'), ('s1_d', 'a wall with planks, then the ravine and its stair'), ('s1_e', 'two ledges up, a calm, the second Pilgrim'),
                               ('s1_f', 'the gully, a cairn on its floor, the wall out, the third Pilgrim'), ('s1_g', 'fir tower B, the long drop, three ledges over a pit'), ('s1_h', 'a long climb, the lantern, the first wind pole')])
    # ---------------- S2 the Cairn Trail: 10 screens at y -40, the gusts, the shrine, the rings
    f = w.y
    X = lambda lx: S2 + lx

    def pad(lx_to):
        assert X(lx_to) >= w.x, ('pad behind the walker', lx_to, w.x - S2)
        w.flat(X(lx_to) - w.x)

    def cairn_at(x, y, ring=False):
        """A windbreak cairn ON the walk line (a 48 px step up, 36 across, a step down: the route jumps it, no reactive guessing); its lee is its left side."""
        assert abs(w.y - y) <= 1, ('a cairn off the walk line', w.y, y)
        gap_to = x - 18 - w.x
        assert gap_to >= 0, ('cairn at', x, 'is behind the walker at', w.x)
        w.flat(gap_to)
        p.meta['shelters'].append([x - 70, y - 90, 70 + 18, 90])
        w.up(48).flat(36).down(48)
        if ring:
            p.item('ring', x, y - 48 - 70)

    for lx in (40, 640, 2560, 6340 + (GORGE_R40 + WARDEN_SPACE_R40 + LAST_CROSSING_ADD_R40 if R38 else 0)):
        p.item('pole', X(lx), f)
    w.flat(150)                                                     # 0: arrive; the first cairn's lee; a mound
    cairn_at(X(230), f)
    w.flat(110).up(44).flat(120).down(44)
    pad(640)
    p.meta['checkpoints'].append({'id': 'cp_s2_0', 'x': S2, 'y': f})
    w.flat(40)                                                      # 1: broken ice: a chasm crossed on three ledges, the pit and its stair below
    w.chasm(420, [(80, f - 30, 70), (200, f - 62, 70), (320, f - 28, 70)])
    cairn_at(X(1180), f)
    pad(1280)
    w.flat(40).climb(200)                                           # 2: a cairn stack to scale (200), a canopy, four steps down
    w.flat(110)
    cairn_at(w.x + 40, w.y)
    w.flat(110).stair_down(4, 50, 70)
    pad(1920)
    p.item('shrine', X(2000), f, id='hook')                         # 3: the hook shrine: SHOW (its ring lights), TAKE, TRY (the pit with a floor)
    p.item('lantern', X(2070), f, id='s2_shrine')
    p.meta['lights'] += [{'kind': 'lantern', 'x': X(2070), 'y': f - 44}, {'kind': 'lantern', 'x': X(2000), 'y': f - 70}]
    w.route_note = None
    p.secret('LC3', (X(1930), f), [(X(1880), f - 60, 70), (X(1960), f - 120, 70), (X(2050), f - 180, 70), (X(2140), f - 240, 100)])  # above the shrine: the Rib Gate's arch seen from over its top
    p.route.append({'op': 'wait', 'x': X(2000), 'ticks': 45})
    pad(2150)
    w.gap(290, ring=(X(2295), f - 70), floor_pit=320)
    pad(2560)
    p.item('spawn', X(2900), f, kind='warden', id='s2_a')            # 4: the first Warden alone: two tiers of planks to dodge on
    for lx, y in ((2750, f - 70), (2880, f - 128), (3010, f - 70)):
        p.plat(X(lx), y, 72)
    cairn_at(X(2700), f)
    cairn_at(X(3100), f)
    pad(3200)
    w.flat(20)                                                      # 5: USE: the gap over the Ichor ice, a gust on it, ring to ring
    p.meta['checkpoints'].append({'id': 'cp_s2_gap', 'x': w.x - 10, 'y': f})
    w.gap(440, ring=(X(3440), f - 82), floor_pit=320)
    cairn_at(X(3740), f)
    pad(3840)
    w.flat(50).climb(200)                                           # 6: a calm after the peak: a bigger cairn stack, the next gap seen from its top
    w.flat(200)
    w.down(200)
    if R38:  # E: the ram alone on a level floor >= 400 px, a plank tier 80 px up on its right (the safe place to wait)
        assert X(4430) - 200 >= w.x, ('the ram floor starts at', w.x - S2)
        p.item('spawn', X(4430), f, kind='ram', id='s2_ram')
        p.plat(X(4540), f - 80, 110)
    pad(4480)
    if R38:  # Run 40 A: the gorge (N3 the hook ascent, N4 the high road, N5 the plank descent) between the ram's calm and the frozen climber; the Wardens spaced
        s2_tail_r40(p, w, X, f, pad, cairn_at, S2, TW)
        w.end()
        return p
    p.meta['checkpoints'].append({'id': 'cp_s2_ring', 'x': X(4700) if R38 else X(4480), 'y': f})  # R38: after the ram's floor
    p.item('slot', X(4800), f, id='SL1')                            # 7: the frozen climber, then ice ledges over a drop
    p.meta['slots'].append({'id': 'SL1', 'sub': 's2', 'x': X(4800), 'y': f})
    w.flat(250)
    w.chasm(360, [(60, f - 40, 66), (150, f - 100, 66), (250, f - 50, 66)])
    pad(5120)
    p.item('spawn', X(5350), f, kind='warden', id='s2_b')            # 8: two Wardens on two tiers
    p.item('spawn', X(5600), f, kind='warden', id='s2_c')
    for lx, y in ((5200, f - 70), (5330, f - 128), (5460, f - 70), (5600, f - 128), (5730, f - 70)):
        p.plat(X(lx), y, 72)
    cairn_at(X(5150), f)
    cairn_at(X(5690), f)                                            # a lee to wait in before the crossing
    w.gap(440, ring=(X(6000), f - 82), floor_pit=320)                # 9: the last ring over the chasm, the falls seen far ahead
    cairn_at(X(6290), f)                                            # a windbreak just past the far lip: the gust blows toward the chasm
    pad(6400)
    p.meta['drifts'] += [[X(1400), X(1700)], [X(4000), X(4160)]]
    p.meta['gusts'] += [{'x0': S2, 'x1': X(1900), 'clear_s': 18, 'taut_f': 120, 'gust_s': 10, 'dir': -1, 'push': 70},
                        {'x0': X(2560), 'x1': 11520, 'clear_s': 15, 'taut_f': 120, 'gust_s': 10, 'dir': -1, 'push': 120}]
    add_beats(p, 's2', S2, [('s2_a', 'arrive: the pole, the first gust (a clear window first), a mound'), ('s2_b', 'broken ice: a chasm crossed on ledges'),
                            ('s2_c', 'a cairn stack to scale, a canopy, the way down'), ('s2_d', 'SHOW: the shrine, its ring lights; TAKE the hook; TRY: the pit with a floor'),
                            ('s2_e', 'the first Warden alone, after the shrine'), ('s2_f', 'USE: the gap over the Ichor ice in a gust, ring to ring'),
                            ('s2_g', 'a calm after the peak, a cairn stack'), ('s2_h', 'the frozen climber, ice ledges over a drop'),
                            ('s2_i', 'two Wardens on two tiers'), ('s2_j', 'the last ring over the chasm, the falls seen far ahead')])
    w.end()
    return p


# ---------------- Run 40 A: length through rooms (docs/kickoff/V3_RUN_40.md lane A item 1; the room plan approved by the lead 18:25). Shaped (R38) layout only:
# Run 37's layout stays byte for byte. S1 gets the crown road + the laden descent (+640 px), S2 the gorge (+2240 px) and the Wardens spaced (+320 px), the trail's top
# rises 200 px so the camera can follow him up onto the high road.
S1_ADD_R40 = 640
GORGE_R40 = 2240
WARDEN_SPACE_R40 = 320
S2_R40 = 5120 + S1_ADD_R40
LAST_CROSSING_ADD_R40 = 640  # S2's last ring becomes the last crossing: a three-ring chain over the widest chasm
TRAIL_W_R40 = S2_R40 + 6400 + GORGE_R40 + WARDEN_SPACE_R40 + LAST_CROSSING_ADD_R40
TRAIL_TOP_R40 = -560
HIGH_R40 = -345  # the high road's walk line in S2 (305 px over the trail)


def notch(p, w, width, dy, floor_y, stairs='left', route=True):
    """A pit cut INTO one continuous ground line (Run 40 A: a gap() pit is a separate floor slab whose free ends get their own tiered caps, so a pit floor high in the view shows dark
    slits down to the base between its caps and the walls; a notch has no free ends, its faces are shaped like any rise or drop). Its floor at floor_y, a plank stair up its
    left wall (or right) 26 px clear of the face, the crossing a jump (the dash when it is that wide) unless route=False (the caller writes a hook chain or drops)."""
    x0, y0 = w.x, w.y
    x1, y1 = x0 + width, y0 + dy
    if route:
        w._stop_before(x0 - 34)
        w._jump(x0 - 20, y0, x1 + 30, y1, crossing=True)
    w._go(x0, floor_y)
    w._go(x1, floor_y)
    w._go(x1, y1)
    lip = y0 if stairs == 'left' else y1
    h = floor_y - lip
    n = max(2, -(-h // 60) - 1)
    for i in range(n):
        y = round(floor_y - h * (i + 1) / (n + 1))
        if stairs == 'left':
            x = x0 + 26 + (84 if i % 2 else 0)
        else:
            x = x1 - 26 - 64 - (84 if i % 2 else 0)
        p.plat(x, y, 64)
    p.pits.append((x0, x1, floor_y, min(y0, y1)))
    return w


def crown_road(p, w):
    """S1 N1 the crown road + N2 the laden descent. From fir tower B's crown (y -280): two DASH gaps between fir crowns (a double jump alone reaches 292 px, these ask 330-340),
    each over a pit whose floor sits 300 px down with a plank stair back up to the crown behind (a fall costs that stair, never the area). Then N2: four planks step down off the last
    crown to a hollow (a Pilgrim met from above), and the climb on to the lantern."""
    p.meta['checkpoints'].append({'id': 'cp_s1_crown', 'x': w.x - 90, 'y': w.y})  # on tower B's crown, before the first gap
    notch(p, w, 290, -20, 20)                                       # dash gap 1: to crown C, 20 px higher
    w.flat(150)
    notch(p, w, 280, 10, 20)                                        # dash gap 2: to crown D, 10 px lower
    w.flat(170)
    # N2: the descent. Crown D's right face drops to the hollow (y 20); the planks are the way down (a fall onto the hollow costs nothing but the read)
    xf, yt, floor = w.x, w.y, 20
    w.pts.append((xf, floor))
    w.x, w.y = xf, floor
    steps = [(26, yt + 58), (140, yt + 116), (252, yt + 174), (356, yt + 232)]  # the first plank 26 px off the face: a slow walk-off lands on it
    cx = xf - 30
    for dx, y in steps:
        p.plat(xf + dx, y, 66)
        p.route.append({'op': 'drop', 'x': cx, 'tx': xf + dx + 33, 'ty': y})
        cx = xf + dx + 33
    p.route.append({'op': 'drop', 'x': cx, 'tx': xf + 470, 'ty': floor})
    w.flat(560)
    p.item('spawn', xf + 470, floor, kind='pilgrim', id='s1_d')     # E (18:30): one Pilgrim on the hollow's floor, met from the planks above, nothing else on the screen


def s2_tail_r40(p, w, X, f, pad, cairn_at, S2, TW):
    """S2 from the ram's calm on (local x lx = world x - S2). N3 the hook ascent: three rings rise out of the gorge (pit A, its floor 320 below with a stair back to the near lip) to
    the first spire's top, the high road (y HIGH_R40). N4: a cairn's lee on the spire, a wind pole, then a DASH gap (290 px) to the second spire, in the gust zone (wait out the
    gust in the lee, cross in the clear window; a fall = pit B, a stair back up the first spire). N5: planks step down off the second spire over pit C (a stair out up its far
    wall) to the far floor, the second ram's level floor under the last plank. Then Run 38's frozen climber, the two Wardens (the second 320 px further on: E 18:20, the bot
    stood inside both 260 px beams), the last ring."""
    G, SP, H = GORGE_R40, WARDEN_SPACE_R40, HIGH_R40
    p.meta['checkpoints'].append({'id': 'cp_s2_ring', 'x': X(4700), 'y': f})  # after the ram's floor: the gorge's foot
    pad(4800)
    # ---- N3 the hook ascent over pit A (lx 4800..5300)
    x0 = w.x
    w._stop_before(x0 - 34)
    rings = [(X(4960), f - 110), (X(5110), f - 225), (X(5250), H + 15)]
    for rx, ry in rings:
        p.item('ring', rx, ry)
    p.route.append({'op': 'hook', 'x': x0 - 16, 'rx': rings[0][0], 'ry': rings[0][1], 'more': [list(r) for r in rings[1:]], 'tx': X(5340), 'ty': H})
    notch(p, w, X(5300) - x0, H - f, 280, 'left', route=False)    # pit A: its floor 320 down, the stair back up the near lip
    p.meta['lights'].append({'kind': 'ichor', 'x': (x0 + X(5300)) // 2, 'y': 274, 'w': X(5300) - x0})
    # ---- N4 the high road: spire 1 (its top 280 px), a lee and a pole on it, the dash gap over pit B, spire 2
    p.meta['checkpoints'].append({'id': 'cp_s2_high', 'x': X(5350), 'y': H})
    w.flat(100)
    p.meta['shelters'].append([X(5420) - 70, H - 90, 70 + 18, 90])
    w.up(48).flat(36).down(48)                                      # a cairn on the spire: its lee is where he waits out the gust
    p.item('pole', X(5540), H)
    w.flat(X(5580) - w.x)
    notch(p, w, 290, 0, 0)                                          # dash gap 3 (x 5580 -> 5870): pit B's floor 345 down, the stair back up spire 1's face
    w.flat(230)                                                     # spire 2 (to lx 6100)
    # ---- N5 the plank descent over pit C (lx 6100..6300), the far lip at the walk line; the ram's floor under the last planks
    xs = w.x
    steps = [(22, H + 55), (132, H + 115), (242, H + 175), (350, H + 235)]  # the first plank 22 px off spire 2's face (the bot walked off slowly and fell past it)
    cx = xs - 30
    for dx, y in steps:
        p.plat(xs + dx, y, 66)
        p.route.append({'op': 'drop', 'x': cx, 'tx': xs + dx + 33, 'ty': y})
        cx = xs + dx + 33
    lip = X(6360)  # (not 6400: that is a chunk cut, and a face on a cut cannot be tiered)
    notch(p, w, lip - xs, f - H, 120, 'right', route=False)        # pit C under the upper planks: a miss costs the stair out up its far wall
    p.meta['lights'].append({'kind': 'ichor', 'x': (xs + lip) // 2, 'y': 114, 'w': lip - xs})
    p.route.append({'op': 'drop', 'x': cx, 'tx': X(6530), 'ty': f})
    p.item('spawn', X(6640), f, kind='ram', id='s2_ram2')           # E (18:30): one Votive Ram on a level floor >= 300 px with the last plank above it
    pad(4480 + G)
    p.meta['checkpoints'].append({'id': 'cp_s2_climber', 'x': X(4480 + G) + 20, 'y': f})
    T = lambda lx: X(lx + G)
    p.item('slot', T(4800), f, id='SL1')                            # 7: the frozen climber, then ice ledges over a drop
    p.meta['slots'].append({'id': 'SL1', 'sub': 's2', 'x': T(4800), 'y': f})
    w.flat(250)
    w.chasm(360, [(60, f - 40, 66), (150, f - 100, 66), (250, f - 50, 66)])
    pad(5120 + G)
    p.item('spawn', T(5350), f, kind='warden', id='s2_b')            # 8: two Wardens on two tiers, 570 px apart (each 260 px beam alone)
    p.item('spawn', T(5600 + SP), f, kind='warden', id='s2_c')
    for lx, y in ((5200, f - 70), (5330, f - 128), (5460, f - 70)):
        p.plat(T(lx), y, 72)
    for lx, y in ((5600, f - 128), (5730, f - 70)):
        p.plat(T(lx + SP), y, 72)
    cairn_at(T(5150), f)
    cairn_at(T(5640), f)                                            # a lee between the two Wardens' rows
    cairn_at(T(5690 + SP), f)                                       # a lee to wait in before the crossing
    # 9 (Run 40 A, N6 the last crossing): the widest chasm, three rings ring to ring in the gust zone (S2's rule at full: wait in the lee for the clear window, then the
    # chain); Run 38 had one ring over 440 px. The pit's floor 360 down with the stair back to the near lip (a notch: no slab slits).
    w.flat(90)                                                      # a run-up off the lee cairn (its drop landed him at the lip: the bot fell in before the throw)
    x0 = w.x
    w._stop_before(x0 - 34)
    rings = [(x0 + 160, f - 95), (x0 + 400, f - 120), (x0 + 640, f - 95)]
    for rx, ry in rings:
        p.item('ring', rx, ry)
    p.route.append({'op': 'hook', 'x': x0 - 16, 'rx': rings[0][0], 'ry': rings[0][1], 'more': [list(r) for r in rings[1:]], 'tx': x0 + 800, 'ty': f})
    notch(p, w, 760, 0, 320, 'left', route=False)
    p.meta['lights'].append({'kind': 'ichor', 'x': x0 + 380, 'y': 314, 'w': 760})
    cairn_at(w.x + 160, f)                                          # a windbreak just past the far lip: the gust blows toward the chasm
    pad(6400 + G + SP + LAST_CROSSING_ADD_R40)
    assert w.x == TW, (w.x, TW)
    p.meta['drifts'] += [[X(1400), X(1700)], [X(4000), X(4160)]]
    p.meta['gusts'] += [{'x0': S2, 'x1': X(1900), 'clear_s': 18, 'taut_f': 120, 'gust_s': 10, 'dir': -1, 'push': 70},
                        {'x0': X(2560), 'x1': TW, 'clear_s': 15, 'taut_f': 120, 'gust_s': 10, 'dir': -1, 'push': 120}]
    add_beats(p, 's2', S2, [('s2_a', 'arrive: the pole, the first gust (a clear window first), a mound'), ('s2_b', 'broken ice: a chasm crossed on ledges'),
                            ('s2_c', 'a cairn stack to scale, a canopy, the way down'), ('s2_d', 'SHOW: the shrine, its ring lights; TAKE the hook; TRY: the pit with a floor'),
                            ('s2_e', 'the first Warden alone, after the shrine'), ('s2_f', 'USE: the gap over the Ichor ice in a gust, ring to ring'),
                            ('s2_g', 'a calm after the peak, a cairn stack, the ram alone'), ('s2_n3', 'the hook ascent: three rings up out of the gorge to the high road'),
                            ('s2_n4', 'the high road: wait out the gust in the lee on the spire, then dash the gap'), ('s2_n5', 'the plank descent over the last pit, a ram read from above'),
                            ('s2_h', 'the frozen climber, ice ledges over a drop'), ('s2_i', 'two Wardens, each beam alone'), ('s2_i2', 'the second Warden, a lee before the crossing'),
                            ('s2_j', 'the last crossing: three rings over the widest chasm in the gust'), ('s2_j2', 'the far lip, the falls seen ahead')])


def falls():
    """S3 the Frozen Falls: 1280 x 2160, world y -1800..360, five stages of 380 px (a plank above is out of the hook's 300 px range). Every stage's floor is a
    full-width one-way plank (a fall costs one stage, never the area; he jumps up through it from below). Stage 0 a wall-jump shaft between ice pillars, 1
    crumbling ledges up a zigzag, 2 ring to ring, 3 a ladder of planks and the first Bell, 4 a shaft with icicles under stubs and two Bells; the top is the exit."""
    p = Piece('falls', 1280, FALLS_TOP_R40 if R38 else -1800, 360, 420, (200, 320), nxt='res://rooms/snow/ridge.tscn')
    p.meta['subs'] = [{'id': 's3', 'x0': 0, 'x1': 1280}]
    p.meta['bands'] = [{'sub': 's3', 'x0': 0, 'json': 'res://art/arenas/snow/falls/layers%s.json' % ('_r38' if R38 else '')}]
    p.island([(0, 320), (1280, 320)])
    ys = [320, -60, -440, -820, -1200, -1580] + (FALLS_NEW_FLOORS_R40 if R38 else [])  # stage floors (index k = stage k's floor); Run 40 A: two more stages on top (R38 only)
    if R38:  # the shelves are broken: each stage's floor has open gaps (staggered, so a fall lands on the floor below, never two stages) instead of one plank across the whole screen
        gaps = {1: [(900, 1040)] if FALLS_STAGE1_FIX_R40 else [(612, 676), (900, 1040)], 2: [(430, 860)] if FALLS_STAGE1_FIX_R40 else [(430, 600)], 3: [(850, 1010)], 4: [(640, 800)], 5: [(900, 964)], 6: [(1100, 1180)], 7: [(240, 320)], 8: [(240, 320)]}
        for k, y in enumerate(ys[1:], 1):
            xs_ = [0] + [v for g in gaps[k] for v in g] + [1280]
            for a_, b_ in zip(xs_[0::2], xs_[1::2]):
                if b_ - a_ >= 24:
                    p.plat(a_, y, b_ - a_)
    else:
        for y in ys[1:]:
            p.plat(0, y, 1280)
    # stage 0: the shaft (a 128 px gap between ice pillars, 380 tall)
    p.ice += [(552, ys[1], 60, 330), (676, ys[1], 60, 330)]  # hung from the shelf, 50 px clear of the floor, a 64 px gap (the wall jump crosses it in the time it rises): he walks in under one and climbs the gap
    p.item('icicle', 626, ys[1] + 8, len=22, **({'reach': 110} if R38 else {}))  # Run 41 A (E's probe: hit 3 of 3 cold runs at the shaft's foot): near the top only, he is above it when it falls
    p.item('icicle', 662, ys[1] + 8, len=26, **({'reach': 110} if R38 else {}))
    # stage 1: crumbling ledges zigzagging up (60 px a ledge, 160 across)
    CX, CS = ((100, 176) if FALLS_STAGE1_FIX_R40 else (100, 200)) if R38 else (140, 160)  # Run 40 A: 176 (was 200: from a standing start on a 64 px crumble the bot left at 85 px/s and fell short 8 times in 8 runs; E's real-damage bot died there 3/3); R38: the staircase of 60 px drops (a crumble that costs nothing) becomes a diagonal across the open middle: 220 across a ledge, a double jump or a dash between, a fall costs the stage
    CW_ = 80 if (R38 and FALLS_STAGE1_FIX_R40) else 64  # Run 40 A: a wider crumble: a visible landing and a step of run-up before the next jump
    for i in range(6):
        p.item('crumble', CX + CS * i, ys[1] - 60 - 60 * i, w=CW_)
    if R38 and FALLS_STAGE1_FIX_R40:  # Run 40 A: the stage-2 shelf is open over the crumbles' upper half (a double jump off crumble 5 went up through the one-way shelf and
        # landed on it, short of the step the route asked: 30 falls a run); its two icicles hang from the shelf's new lip, over the last crumble
        p.item('icicle', 892, ys[2] + 8, len=24)
        p.item('icicle', 1030, ys[2] + 8, len=20)
    else:
        p.item('icicle', 620, ys[2] + 8, len=24)
        p.item('icicle', 780, ys[2] + 8, len=20)
    # stage 2: ring to ring up the open middle
    for rx, ry in (FALLS_S2_RINGS_R40 if (R38 and FALLS_STAGE1_FIX_R40) else ((900, -560), (680, -690), (520, -800))):
        p.item('ring', rx, ry)
    # a secret on the left of stage 2: a rest and a lore-cairn slot up the open side of the falls
    p.secret('LC4', (150, ys[2]), [(60, ys[2] - 56, 70), (150, ys[2] - 112, 70), (240, ys[2] - 168, 70), (330, ys[2] - 224, 110)], rest=True)
    # stage 3: a ladder of planks round the first Bell
    for i in range(5):
        p.plat(80 + 200 * i, ys[3] - 60 - 60 * i - (10 if (R38 and i == 0) else 0), 160)  # (R39: the first plank 10 px higher, clear of the ram's horns) 160 wide: the Bell's two shock lines run 120 px each way and stop at the edge
    p.item('spawn', 560, ys[3] - 180, kind='bell', id='s3_a')
    if R38:
        p.item('spawn', 180, ys[3], kind='ram', id='s3_ram')  # E: a ram on the stage-3 floor (a 850 px shelf, level), the first Bell's ladder above it
    # stage 4: the second shaft, stubs with icicles under them, two Bells on the floor below it
    p.ice += [(840, ys[5], 60, 330), (964, ys[5], 60, 330)]
    p.wall(900, -1400, 20, 12)
    p.wall(944, -1500, 20, 12)
    p.item('icicle', 910, -1388, len=22, **({'reach': 110} if R38 else {}))  # Run 41 A: the shaft's checkpoint stands right under them (E's probe: a hit at the foot, x 913 y -1200)
    p.item('icicle', 954, -1488, len=22, **({'reach': 110} if R38 else {}))
    p.item('spawn', 250, ys[4], kind='bell', id='s3_b')
    p.item('spawn', 520, ys[4], kind='bell', id='s3_c')
    p.item('lantern', 240, ys[5], id='s3_top')
    p.meta['lights'] += [{'kind': 'lantern', 'x': 240, 'y': ys[5] - 44}]
    if R38:
        falls_top_r40(p, ys)
    else:
        p.meta['exit_rect'] = [1160, ys[5] - 140, 120, 140]
    fixed_ = R38 and FALLS_STAGE1_FIX_R40  # Run 40 A: the route no longer passes x 1100 on these floors (the shelf's lip and the second shaft's foot are where he stands)
    p.meta['checkpoints'] += [{'id': 'cp_s3_0', 'x': 200, 'y': 320, 'pass': False, 'r': 140}, {'id': 'cp_s3_1', 'x': 950 if fixed_ else 1100, 'y': ys[2], 'pass': False, 'r': 140},
                              {'id': 'cp_s3_2', 'x': 932 if fixed_ else 1100, 'y': ys[4], 'pass': False, 'r': 140}]
    p.meta['stages'] = ys
    # the route (the bot has to be able to climb it): shaft, ledges, rings, planks, shaft, out
    R = p.route
    J = lambda lx, ly, tx, ty: R.append({'op': 'jump', 'x': lx, 'tx': tx, 'ty': ty, 'dj': int(ly - ty > 66 or abs(tx - lx) > 150), 'dash': 0})
    R.append({'op': 'goto', 'x': 644})
    R.append({'op': 'shaft', 'x': 644, 'ytop': ys[1] + 4, 'tx': 644, 'ty': ys[1]})
    R.append({'op': 'goto', 'x': 110})
    cx, cy = 110, ys[1]
    for i in range(6):
        tx, ty = CX + CS * i + CW_ // 2, ys[1] - 60 - 60 * i
        if R38 and FALLS_STAGE1_FIX_R40 and i == 5:  # Run 40 A: off crumble 5 straight up onto the shelf's lip (a double jump went up through the one-way shelf over crumble 6 anyway)
            break
        J(cx, cy, tx, ty)
        cx, cy = tx, ty
    J(cx, cy, cx + (106 if (R38 and FALLS_STAGE1_FIX_R40) else 28), ys[2])
    if R38 and FALLS_STAGE1_FIX_R40:
        R.append({'op': 'hook', 'x': 940, 'rx': FALLS_S2_RINGS_R40[0][0], 'ry': FALLS_S2_RINGS_R40[0][1], 'more': [list(r) for r in FALLS_S2_RINGS_R40[1:]], 'tx': FALLS_S2_RINGS_R40[-1][0], 'ty': ys[3]})
    else:
        R.append({'op': 'hook', 'x': 940, 'rx': 900, 'ry': -560, 'more': [[680, -690], [520, -800]], 'tx': 520, 'ty': ys[3]})
    R.append({'op': 'goto', 'x': 130})
    cx, cy = 130, ys[3]
    for i in range(5):
        tx, ty = 80 + 200 * i + (30 if (R38 and FALLS_STAGE1_FIX_R40) else 80), ys[3] - 60 - 60 * i - (10 if (R38 and i == 0) else 0)  # Run 40 A: the near third of each plank (the Bell stands on the middle of the third)
        J(cx, cy, tx, ty)
        cx, cy = tx, ty
    J(cx, cy, cx + 40, ys[4])
    R.append({'op': 'goto', 'x': 932})
    R.append({'op': 'shaft', 'x': 932, 'ytop': ys[5] + 4, 'tx': 932, 'ty': ys[5]})
    if R38:
        falls_top_route_r40(R, J, ys)
    R.append({'op': 'goto', 'x': 1190})
    asks = ['the wall-jump shaft: ice slides a little faster', 'crumbling ledges: keep moving (20 ticks)', 'ring to ring across the open middle',
            'a ladder of planks round the first Bell: climb between tolls', 'the second shaft, icicles under the stubs, two Bells below']
    if R38:
        asks += ['the crumble wall: crumbles up the open middle to a ledge, then the wall jumps', 'the ring under the lip, the ledge, the wall jumps',
                 'the icicle climb: crumbles under falling icicles, a ring thrown back, the last shaft to the top']
    for i, ask in enumerate(asks):
        p.meta['beats'].append({'id': 's3_%s' % 'abcdefgh'[i], 'sub': 's3', 'x0': 0, 'x1': 1280, 'y0': ys[i + 1], 'y1': ys[i], 'ask': ask})
    return p


# ---------------- Run 40 A: the Falls' two new stages (R38 only), on top of stage 4's floor (y -1580, the lantern s3_top). The lead 18:25: S3's second new stage is required.
FALLS_STAGE1_FIX_R40 = True  # the lead 21:20: stage 1's crumble diagonal was the Falls' one broken step (30 falls, 8 assists a run; the shelf gap under it dropped him down the shaft)
FALLS_S2_RINGS_R40 = ((900, -560), (720, -670), (560, -808))  # stage 2's chain shortened: each throw from the hang ~235 px (Run 38's second ring was ~280 from the hang, at the hook's 300 reach: the bot missed it and fell), the last ring just under the next shelf so the let-go lands on it
FALLS_TOP_R40 = -2940
FALLS_NEW_FLOORS_R40 = [-1960, -2340, -2720]
N6_CRUMBLES = ((300, -60), (500, -120), (700, -180))  # (x, dy above stage 5's floor): a diagonal like stage 1's (200 across, 60 up)
N6_LEDGE = (880, -210, 196)  # the footing under the shaft (under both pillars: the frozen fall runs down to it)
N6_SHAFT_X = 974  # the 64 px gap between the pillars hung from the shelf above
N7_RING = (800, -220)  # (x, dy above stage 6's floor): hung under the overhang
N7_LEDGE = (480, -210, 320)
N7_SHAFT_X = 586
N8_CRUMBLES = ((700, -60), (900, -120))  # (x, dy above stage 7's floor): under icicles hung from the shelf above
N8_LEDGE_M = (1080, -150, 120)  # the footing for the throw
N8_RING = (950, -240)
N8_LEDGE_N = (620, -220, 230)  # he lets go onto it; the last shaft above it (under both pillars)
N8_SHAFT_X = 742


def falls_top_r40(p, ys):
    """N6 the crumble wall (stage 5, y -1580 -> -1960): three crumbles up the open middle (a diagonal: double jumps, 20 ticks each), a ledge, then a short wall-jump shaft
    between ice pillars hung from the shelf above (50 px clear of the ledge, a 64 px gap: stage 0's rule). N7 the ring under the lip (stage 6, -1960 -> -2340): a rock
    overhang juts from the right wall, a ring hangs under its tip; the hook swings him up and over to a ledge on the left, and the last wall jumps take him through the top
    shelf to the exit. A fall from either costs that stage (the shelf below is whole under the route)."""
    y5, y6, y7 = ys[5], ys[6], ys[7]
    for cx_, dy in N6_CRUMBLES:
        p.item('crumble', cx_, y5 + dy, w=64)
    lx, ldy, lw = N6_LEDGE
    p.plat(lx, y5 + ldy, lw)
    gl = N6_SHAFT_X - 32
    hh = (y5 + ldy - 50) - y6
    p.ice += [(gl - 60, y6, 60, hh), (gl + 64, y6, 60, hh)]
    rx, rdy = N7_RING
    p.plat(rx - 20, y6 + rdy - 110, 1280 - rx + 20)  # the overhang: an ice shelf from the right side, 110 px over the ring, which hangs on a chain under its tip (a rock wall rect read as a floating bar at 1x)
    p.item('ring', rx, y6 + rdy)
    ex, edy, ew = N7_LEDGE
    p.plat(ex, y6 + edy, ew)
    gl2 = N7_SHAFT_X - 32
    hh2 = (y6 + edy - 50) - y7
    p.ice += [(gl2 - 60, y7, 60, hh2), (gl2 + 64, y7, 60, hh2)]
    # N8 the icicle climb (stage 7, -2340 -> -2720): two crumbles under icicles hung from the shelf above (they crack and drip 46 ticks, then fall: keep moving), a ledge,
    # a ring thrown back over the crumbles to a ledge on the left, the last wall jumps through the top shelf, the exit on the right
    y8 = ys[8]
    for cx_, dy in N8_CRUMBLES:
        p.item('crumble', cx_, y7 + dy, w=64)
        p.item('icicle', cx_ + 32, y8 + 8, len=24)
    mx, mdy, mw = N8_LEDGE_M
    p.plat(mx, y7 + mdy, mw)
    rx8, rdy8 = N8_RING
    p.item('ring', rx8, y7 + rdy8)
    nx, ndy, nw = N8_LEDGE_N
    p.plat(nx, y7 + ndy, nw)
    gl3 = N8_SHAFT_X - 32
    hh3 = (y7 + ndy - 50) - y8
    p.ice += [(gl3 - 60, y8, 60, hh3), (gl3 + 64, y8, 60, hh3)]
    p.meta['exit_rect'] = [1160, y8 - 140, 120, 140]
    p.meta['checkpoints'].append({'id': 'cp_s3_3', 'x': 1100, 'y': y6, 'pass': False, 'r': 140})
    p.meta['checkpoints'].append({'id': 'cp_s3_4', 'x': 640, 'y': y7, 'pass': False, 'r': 140})
    if R41_CP5:  # E's ask: the new Bell ahead of the exit lip kills him one icicle climb below cp_s3_4; the lip's own start is a checkpoint (the icicles hang UNDER the lip: no trigger there)
        p.meta['checkpoints'].append({'id': 'cp_s3_5', 'x': 742, 'y': y8, 'pass': False, 'r': 140})


def falls_top_route_r40(R, J, ys):
    y5, y6, y7 = ys[5], ys[6], ys[7]
    R.append({'op': 'goto', 'x': 250})
    cx, cy = 250, y5
    for x_, dy in N6_CRUMBLES:
        J(cx, cy, x_ + 32, y5 + dy)
        cx, cy = x_ + 32, y5 + dy
    lx, ldy, lw = N6_LEDGE
    J(cx, cy, lx + 50, y5 + ldy)
    R.append({'op': 'goto', 'x': N6_SHAFT_X})
    R.append({'op': 'shaft', 'x': N6_SHAFT_X, 'ytop': y6 + 4, 'tx': N6_SHAFT_X, 'ty': y6})
    R.append({'op': 'goto', 'x': 930})
    rx, rdy = N7_RING
    ex, edy, ew = N7_LEDGE
    R.append({'op': 'hook', 'x': 930, 'rx': rx, 'ry': y6 + rdy, 'tx': ex + ew - 80, 'ty': y6 + edy})
    R.append({'op': 'goto', 'x': N7_SHAFT_X})
    R.append({'op': 'shaft', 'x': N7_SHAFT_X, 'ytop': y7 + 4, 'tx': N7_SHAFT_X, 'ty': y7})
    y8 = ys[8]
    R.append({'op': 'goto', 'x': 640})
    cx, cy = 640, y7
    for x_, dy in N8_CRUMBLES:
        J(cx, cy, x_ + 32, y7 + dy)
        cx, cy = x_ + 32, y7 + dy
    mx, mdy, mw = N8_LEDGE_M
    J(cx, cy, mx + 40, y7 + mdy)
    rx8, rdy8 = N8_RING
    nx, ndy, nw = N8_LEDGE_N
    R.append({'op': 'hook', 'x': mx + 20, 'rx': rx8, 'ry': y7 + rdy8, 'tx': nx + nw - 50, 'ty': y7 + ndy})
    R.append({'op': 'goto', 'x': N8_SHAFT_X})
    R.append({'op': 'shaft', 'x': N8_SHAFT_X, 'ytop': y8 + 4, 'tx': N8_SHAFT_X, 'ty': y8})


def ridge():
    """S4 the Waystation (x 0..1279, flat y 320, no enemies, no hazards: the breather) + S5 the Aurora Ridge (x 1280..7679, night) as ROOMS (the Walker): a crest of stairs, a notch
    bridged by thin ice over an Ichor pit (a floor and a stair out: a fall is a detour, never a death), a fir tower, a gully, an ARENA OF THIN ICE for the cub pair (stand 40 ticks and a
    plate breaks: keep moving), ledges over a pit, a hook gap, and the flat floors E's pairs need (the cubs 450 flat, Wisp + Pilgrim 480, cub + Warden 560)."""
    from snowlib import Walker
    RW = (10560 if R41_YARD else 9600) if (R38 and R40_END) else 7680                      # Run 40 B: two rooms appended at S5's end + the quiet approach to the mouth (the bands extended once: layers_r40.json)
    p = Piece('ridge', RW, -360, 360, 420, (100, 320), nxt='res://rooms/snow/mountain.tscn')
    p.meta['subs'] = [{'id': 's4', 'x0': 0, 'x1': 1280}, {'id': 's5', 'x0': 1280, 'x1': RW}]
    p.meta['bands'] = [{'sub': 'ridge', 'x0': 0, 'json': 'res://art/arenas/snow/ridge/layers%s.json' % ('_r41' if RW > 9600 else '_r40' if RW > 7680 else '')}]
    # S4: flat, the hut, the cart, the fire
    if R38:
        w = waystation_r40(p)
    else:
        p.wall(330, 296, 86, 24)  # the half-buried cart (a low step)
        p.item('slot', 380, 320, id='SL2')
        p.item('slot', 700, 320, id='SL3')
        p.item('lantern', 700, 320, id='s4_fire')
        p.meta['slots'] += [{'id': 'SL2', 'sub': 's4', 'x': 380, 'y': 320}, {'id': 'SL3', 'sub': 's4', 'x': 700, 'y': 320}]
        p.meta['lights'] += [{'kind': 'fire', 'x': 700, 'y': 290}, {'kind': 'window', 'x': 900, 'y': 250}]
        p.meta['checkpoints'] += [{'id': 'cp_s4_0', 'x': 100, 'y': 320}]
        for i, ask in enumerate(['arrive: the falls behind, dusk turns to night', 'the cart, the horses gone, a leopard\'s tracks', 'the fire: rest (full heal), the hut\'s far door']):
            p.meta['beats'].append({'id': 's4_%s' % 'abc'[i], 'sub': 's4', 'x0': 0 + i * 427, 'x1': (i + 1) * 427 if i < 2 else 1280, 'ask': ask})
        w = Walker(p, 0, 320)
        w.flat(1280)
        p.route.append({'op': 'walk', 'x': 1290})
    # ---- S5
    X0 = 1280
    w.flat(120).up(40).flat(120)                                   # a: the hut door, a bank, a crest of three steps
    w.stair_up(3, 50, 70).flat(60)
    p.meta['checkpoints'].append({'id': 'cp_s5_0', 'x': X0 + 40, 'y': 320})
    p.item('spawn', w.x + 220, w.y, kind='wisp', id='s5_a')        # b: the Wisp alone on a flat floor, then a notch bridged by thin ice
    w.flat(440)
    x0, y0 = w.x, w.y
    if R38:  # Run 40 B: THE FIRST PLATE (thin ice taught alone): two plates over a SHALLOW notch (70 px, a stair out), a rock step at its far lip: you cross ON the ice and hop off it; stand on it and the glow grows, it breaks: a 70 px drop
        w.end()
        for k in range(2):
            p.item('thin_ice', x0 + 70 * k, y0, w=70)
        p.island([(x0, y0 + 70), (x0 + 140, y0 + 70)])
        p.pit_stairs(x0, y0, y0 + 70, 'left')
        p.pits.append((x0, x0 + 140, y0 + 70, y0))
        p.meta['lights'].append({'kind': 'ichor', 'x': x0 + 70, 'y': y0 + 62, 'w': 140})
        if p.route and p.route[-1]['op'] == 'walk':
            p.route[-1]['x'] = x0 + 200                              # he walks across the plates (a runner never stands 40 ticks; a careful look at the glow does)
        w.x, w.y, w.pts = x0 + 140, y0, [(x0 + 140, y0)]
        w.flat(60)                                                 # (the same x afterwards as Run 39's gap + 60: c's plank ladder starts over the notch's far half)
    else:
        w.gap(140, floor_pit=320).flat(60)
        p.item('thin_ice', x0 - 8, y0, w=156)
    w.flat(40).climb(240).flat(140)                                # c: a fir tower in the dark, the steps down
    p.secret('LC5', (w.x - 90, w.y), [(w.x - 140, w.y - 56, 70), (w.x - 60, w.y - 112, 70), (w.x + 30, w.y - 168, 100)])  # a view of the aurora from above the crest
    w.stair_down(4, 60, 70).flat(40)
    if R38:  # Run 40 B, d: THE CRACKING SPAN (thin ice ramped with the dash): 140 px of plates, then 300 px of open Ichor: only a double jump + dash off the moving ice reaches the far lip; stop to line up and the ice breaks (a 190 px drop, a stair back up the near wall). Same 480 px as Run 39's gully.
        d0, dy0 = w.x, w.y
        w.flat(30)
        w.end()
        for k in range(2):
            p.item('thin_ice', d0 + 30 + 70 * k, dy0, w=70)
        p.island([(d0 + 30, 320), (d0 + 470, 320)])
        p.pit_stairs(d0 + 30, dy0, 320, 'left')
        p.pits.append((d0 + 30, d0 + 470, 320, dy0))
        p.meta['lights'].append({'kind': 'ichor', 'x': d0 + 250, 'y': 312, 'w': 440})
        if p.route and p.route[-1]['op'] == 'walk':
            p.route[-1]['x'] = d0 + 164                              # onto the plates, never stopping
        p.route.append({'op': 'jump', 'x': d0 + 164, 'tx': d0 + 500, 'ty': dy0, 'dj': 1, 'dash': 1, 'crossing': 1})
        w.x, w.y, w.pts = d0 + 470, dy0, [(d0 + 470, dy0)]
        w.flat(10)
    else:
        w.flat(40).down(150).flat(100)                             # d: a gully in the ridge, the wall out
        p.wall(w.x, w.y - 40, 30, 40)
        w.flat(160).climb(150).flat(60)
    p.meta['checkpoints'].append({'id': 'cp_s5_1', 'x': w.x, 'y': w.y})
    p.item('lantern', w.x + 40, w.y, id='s5_mid')                   # e: the lantern, then the cub pair's arena: five plates of thin ice over an Ichor pit
    p.meta['lights'] += [{'kind': 'lantern', 'x': w.x + 40, 'y': w.y - 44}]
    if R38 and R41_LEDGE:  # Run 41 A (E's ask: meet the arena cub on a ledge it can not reach): a rock ledge 96 px over the plates at the arena's left end; the lantern stays at its foot
        w.flat(80)                                                 # (lantern 3450, checkpoint 3410), then 96 px up (a double jump), 160 px of level top, the right face all soffits (under_cap)
        w.up(96)
        w.flat(160)
        lx0, lx1, ly = w.x - 160, w.x, w.y
        p.under = getattr(p, 'under', []) + [(lx1, ly + 96, 22)]
        p.route.append({'op': 'drop', 'x': lx1 + 24, 'ty': ly + 96})     # off the ledge's far end onto the first plate (w.up added the jump onto the ledge)
        ax0, ay = w.x, ly + 96
        w.end()
        w.x, w.y = 4010, ay                                        # everything after the arena keeps its x and its y
        w.pts = [(w.x, ay)]
        p.island([(ax0, 320), (w.x, 320)])
        p.pit_stairs(ax0, ay, 320, 'left')
        p.pits.append((ax0, w.x, 320, ay))
        for i, (px_, pw_) in enumerate([(0, 96), (96, 96), (192, 96), (288, w.x - ax0 - 288)]):
            p.item('thin_ice', ax0 + px_, ay, w=pw_)
        p.item('spawn', 3700, ay, kind='cub', id='s5_b')
        p.item('spawn', 3820, ay, kind='cub', id='s5_c')
        p.route.append({'op': 'walk', 'x': w.x})
        p.meta['lights'].append({'kind': 'ichor', 'x': ax0 + 180, 'y': 312, 'w': 360})
    else:
        w.flat(120)
        ax0, ay = w.x, w.y
        w.end()
        w.x = ax0 + 480
        w.pts = [(w.x, ay)]
        p.island([(ax0, 320), (w.x, 320)])
        p.pit_stairs(ax0, ay, 320, 'left')
        p.pits.append((ax0, w.x, 320, ay))
        for i in range(5):
            p.item('thin_ice', ax0 + 96 * i, ay, w=96)
        p.item('spawn', ax0 + 170, ay, kind='cub', id='s5_b')
        p.item('spawn', ax0 + 290, ay, kind='cub', id='s5_c')
        p.route.append({'op': 'walk', 'x': w.x})
        p.meta['lights'].append({'kind': 'ichor', 'x': ax0 + 240, 'y': 312, 'w': 480})
    w.flat(100)                                                    # f: ledges over a pit
    w.chasm(360, [(70, w.y - 50, 70), (180, w.y - 100, 70), (290, w.y - 50, 70)])
    w.flat(60)
    if R38:  # Run 40 B, g: THE RING OVER THE BREAKING FLOOR (thin ice combined with the grapple; replaces "a second tower", a repeat of c): 280 px of plates over the Ichor, the far cliff 160 up
        g0, gy0 = w.x, w.y                                         # (more than a double jump): hook the ring off the ice and swing up; stand to aim and the ice breaks: the stair back up the near wall
        w.flat(20)
        w.end()
        for k in range(4):
            p.item('thin_ice', g0 + 20 + 50 * k, gy0, w=50)
        p.island([(g0 + 20, 320), (g0 + 220, 320)])
        p.pit_stairs(g0 + 20, gy0, 320, 'left')
        p.pits.append((g0 + 20, g0 + 220, 320, gy0))
        p.meta['lights'].append({'kind': 'ichor', 'x': g0 + 120, 'y': 312, 'w': 200})
        p.item('ring', g0 + 170, gy0 - 170)
        if p.route and p.route[-1]['op'] == 'walk':
            p.route[-1]['x'] = g0 + 110
        p.route.append({'op': 'hook', 'x': g0 + 110, 'rx': g0 + 170, 'ry': gy0 - 170, 'tx': g0 + 240, 'ty': gy0 - 160})
        w.x, w.y, w.pts = g0 + 220, gy0 - 160, [(g0 + 220, gy0 - 160)]
        w.flat(40).down(46).down(40).down(44).down(30).flat(20)    # the cliff top, then four uneven drops (each under R9's 48 px) to the trio's floor (440 px in all, as Run 39's tower)
    else:
        w.flat(40).climb(200).flat(120).stair_down(4, 50, 70)      # g: a second tower
    w.flat(60)
    p.item('spawn', w.x + 140, w.y, kind='pilgrim', id='s5_e')      # h: the Wisp and a Pilgrim on a flat 480
    p.item('spawn', w.x + 300, w.y, kind='wisp', id='s5_d')
    if R38:
        p.item('spawn', w.x + 400, w.y, kind='ram', id='s5_ram')    # E: trio 1 (the ram's chain is a level line: the floor keeps level 200 px round it)
    w.flat(480)
    p.meta['checkpoints'].append({'id': 'cp_s5_2', 'x': w.x, 'y': w.y})
    w.flat(60)
    gx0, gy = w.x, w.y                                             # i: a hook gap, the dark mountain's mouth seen far ahead
    w.gap(440, ring=(gx0 + 220, gy - 82), floor_pit=320)
    w.flat(80)
    p.item('spawn', w.x + 140, w.y, kind='cub', id='s5_f')          # j: a cub and a Warden on a flat 560, the mouth
    p.item('spawn', w.x + 400, w.y, kind='warden', id='s5_g')
    if R38:
        p.item('spawn', w.x + 240, w.y, kind='cub', id='s5_cub2')   # E: trio 2 (cub + cub + the Warden)
    w.flat(560)
    if R38:  # the 1600 px flat tail is a DASH room now: a 280 px gap (a double jump and a dash), a fir tower and a drop, then the last stretch
        p.meta['checkpoints'].append({'id': 'cp_s5_dash', 'x': w.x, 'y': w.y})
        w.flat(100)
        w.gap(280, floor_pit=320).flat(80 if not R40_TAIL else 220)  # Run 40 B: 220 (was 80): the dash landed on the tower's first plank (its ladder started over the gap)
        w.flat(40).climb(170).flat(140)
        w.down(170).flat(60)
        end_far, end_b = ridge_end_r40(p, w) if R40_END else (None, None)
    yard = R38 and R40_END and R41_YARD
    poles = (X0 + 20, w.x - 400, w.x - 40) if not (R38 and R40_END) else (X0 + 20, end_far + 10, (9600 if yard else RW) - 120)
    for x in poles:
        p.item('pole', x, (320 if (R38 and x < 2000) else w.y))  # R38: the first pole stood at the end floor's height (190 px up in the sky over the S5 start): it stands on the floor now
    last = w.x
    if yard:
        assert last <= 9600 - 60, ('S5 is too long', last)
        w.flat(9600 - w.x)
        exam_yard_r41(p, w, RW)
    else:
        assert last <= RW - 60, ('S5 is too long', last)
        w.flat(RW - w.x)
        p.route.append({'op': 'walk', 'x': RW - 20})
    p.meta['drifts'] += [[X0 + 200, X0 + 330], [X0 + 2000, X0 + 2150]]
    asks = ['up onto the ridge: a crest of steps, the first aurora', 'the Wisp alone, a notch bridged by thin ice', 'a fir tower in the dark, the steps down',
            'a gully in the ridge, the wall out', 'the lantern; the cub pair on an arena of thin ice: keep moving', 'ledges over a pit',
            'a second tower', 'the Wisp and a Pilgrim on a flat floor', 'a hook gap over the Ichor', 'a cub and a Warden, the mountain\'s mouth']
    if R38:  # Run 40 B: the rooms' jobs (thin ice taught alone in b, ramped with the dash in d, combined with the cubs in e and the grapple in g)
        asks[1] = 'teach: the Wisp alone, then the first plate: cross the thin ice, hop off its far step (stand and it breaks: a shallow drop)'
        asks[3] = 'ramp: the cracking span: run the plates, double jump and dash over the Ichor (stop and the ice breaks)'
        asks[6] = 'combine: the ring over the breaking floor: hook off the ice and swing up the cliff'
    if RW > 7680:
        asks += ['combine: the plate chain: a plate, a dash to the next plate, the ring up to the far lip: never stand', 'combine: the crossing under fire: thin ice either side of one rock to stand on']
    for i, ask in enumerate(asks):
        p.meta['beats'].append({'id': 's5_%s' % 'abcdefghijkl'[i], 'sub': 's5', 'x0': 1280 + i * 640, 'x1': 1280 + (i + 1) * 640, 'ask': ask})
    if RW > 7680:  # the appended rooms' beats follow their rock (a beat edge on the ice makes a careful player stop there: the bot's stop broke a plate)
        bk, bl = p.meta['beats'][-2], p.meta['beats'][-1]
        bk['x1'] = bl['x0'] = end_far
        bl['x1'] = end_b + 20
        p.meta['beats'].append({'id': 's5_m', 'sub': 's5', 'x0': end_b + 20, 'x1': 9600 if yard else RW, 'ask': 'show: the last stretch under the mountain, its mouth ahead'})
        if yard:
            p.meta['beats'].append({'id': 's5_n', 'sub': 's5', 'x0': 9600, 'x1': RW, 'ask': 'combine: the exam yard: a plain post to start from, two rock lees to stand on, the rest lantern at the far end and the mountain\'s mouth ahead: every kind the Snow taught, in waves'})
    if R38:
        stair_clearance_r40(p)
    w.end()
    return p


def ridge_end_r40(p, w):
    """Run 40 lane B (R38 only): two rooms appended at S5's end (the lead, Block B), each combining the sub-area's thin ice with what came before, never a flat run; then the
    quiet approach to the mountain's mouth (the screen after the last fight).
      k THE PLATE CHAIN: a 640 px Ichor gorge crossed plate, ring, plate, dash: a plate 20 px under the lip (a double jump onto it), a ring 150 px over it (hook at once:
        it cracks in 40 ticks), the second plate under the ring's hang, then a double jump + dash 310 px to the far lip; a fall is the gorge's floor and a stair back to the lip.
      l THE CROSSING UNDER FIRE: a 500 px basin of thin ice with ONE rock pillar in it to stand on (the only place to wait); E places a shooter on the far side (the cover the
        brief asks for); each half of the basin has its own stair out.
    Free ends stay >= 48 px from every 640 px chunk cut (Run 39: a tiered face across a cut folded the polygon)."""
    R = p.route
    k0, ky = w.x, w.y
    w.flat(130)
    w.end()
    lip = k0 + 130
    far = lip + 640
    hi = ky - 150                                                   # the far lip stands 150 over the plates (more than a double jump): only the ring gets him up
    p.island([(lip, 320), (far, 320)])
    p.pit_stairs(lip, ky, 320, 'left')
    p.pits.append((lip, far, 320, ky))
    p.meta['lights'].append({'kind': 'ichor', 'x': (lip + far) // 2, 'y': 312, 'w': far - lip})
    p.item('thin_ice', lip + 110, ky + 20, w=60)                    # plate 1: 20 px under the lip (a double jump onto it)
    p.item('thin_ice', lip + 430, ky, w=70)                         # plate 2: 320 px on (a double jump + dash off plate 1: it cracks if he waits)
    p.item('ring', far - 50, ky - 160)                              # the ring 90 px past plate 2 (hook at once), the far lip 50 px on and 20 over its hang
    if R and R[-1]['op'] == 'walk':
        R[-1]['x'] = min(R[-1]['x'], lip - 24)
    R.append({'op': 'jump', 'x': lip - 20, 'tx': lip + 140, 'ty': ky + 20, 'dj': 1, 'dash': 0, 'crossing': 1})
    R.append({'op': 'jump', 'x': lip + 140, 'tx': lip + 465, 'ty': ky, 'dj': 1, 'dash': 1, 'crossing': 1})
    R.append({'op': 'hook', 'x': lip + 465, 'rx': far - 50, 'ry': ky - 160, 'tx': far + 40, 'ty': hi})
    p.meta['checkpoints'].append({'id': 'cp_s5_end', 'x': far + 60, 'y': hi})
    w.x, w.y, w.pts = far, hi, [(far, hi)]
    w.flat(140).down(38).down(40).down(36).down(36)                # the far lip (140: room to land off the swing), then four uneven drops (each under R9's 48 px) back to the walk line
    w.flat(130)                                                    # (l's pillar then clears the 8960 chunk cut by 48+ px)
    l0 = w.x
    w.flat(40)
    w.end()
    a, b = l0 + 40, l0 + 540                                       # the basin
    px0, px1 = a + 220, a + 280                                     # the rock pillar (from the basin's floor up to the walk line)
    p.island([(a, 320), (b, 320)])
    p.island([(px0, ky), (px1, ky - 4)])
    p.pit_stairs(a, ky, 320, 'left')
    p.pit_stairs(px1, ky, 320, 'left')
    p.pits.append((a, px0, 320, ky))
    p.pits.append((px1, b, 320, ky))
    p.meta['lights'].append({'kind': 'ichor', 'x': (a + px0) // 2, 'y': 312, 'w': px0 - a})
    p.meta['lights'].append({'kind': 'ichor', 'x': (px1 + b) // 2, 'y': 312, 'w': b - px1})
    for x0_, x1_ in ((a, px0), (px1, b)):
        n = 3
        wd = (x1_ - x0_) // n
        for i in range(n):
            p.item('thin_ice', x0_ + wd * i, ky, w=wd if i < n - 1 else (x1_ - x0_) - wd * (n - 1))
    R.append({'op': 'walk', 'x': b + 40})                          # across: plate, pillar, plate (a careful player waits on the pillar, never on the ice)
    w.x, w.y, w.pts = b, ky, [(b, ky)]
    return l0, b

def exam_yard_r41(p, w, RW):
    """Run 41 A (the lead approved, E's asks in docs/goal41/ITER_A.md): S5 n THE EXAM YARD, x 9600-10560 (960 px, the ridge's walk line y 130): the bowl before the mountain's mouth where E's three timed waves
    stand. A plain checkpoint post at the near end (x 9640: a checkpoint, no heal), an 840 px LEVEL floor (the ram's stake needs 330 px of level floor: 9880-10240 is 360), two rock LEES (flat top 65 px
    over the floor, 120 wide, both faces soffits: an overhang nothing can stand on or climb, so a cub can not walk up them) one at each third (x 9760-9880 and 10240-10360), and at the far end a shelf
    40 px up (x 10440-10560, y 90) with the rest LANTERN; the room's exit is its right edge: the mouth is ahead in the far band. Nothing on thin ice: walkers keep to the ground."""
    ky = w.y
    p.level = getattr(p, 'level', []) + [(9600, 10440)]            # the shaper keeps the yard's whole floor nominal (E's spawns come from an overlay)
    p.meta['checkpoints'].append({'id': 'cp_s5_yard', 'x': 9640, 'y': ky, 'pass': False, 'r': 140})
    w.flat(840)                                                   # 9600 -> 10440, level
    for lx in (9760, 10240):
        p.island([(lx, ky - 65), (lx + 120, ky - 65)])            # the lee's top (the caps are soffits down to the floor line: p.under)
        p.under = getattr(p, 'under', []) + [(lx, ky, 24, 'l'), (lx + 120, ky, 24, 'r')]
    w.up(40)                                                      # the shelf (a jump)
    w.flat(120)
    sy = w.y
    p.item('lantern', 10500, sy, id='s5_yard')
    p.meta['lights'].append({'kind': 'lantern', 'x': 10500, 'y': sy - 44})
    p.item('pole', 10540, sy)
    p.meta['drifts'] += [[9700, 9900], [10300, 10450]]


def stair_clearance_r40(p, gap=34):
    """Run 40 B (build-1 Snow walk: stuck 3 s at (4093, 281), wedged between a pit's wall and its first stair plank): Run 39's tiered faces jut up to 16 px into a pit, so
    snowlib.pit_stairs' planks 4 px from the wall sit under the overhang. Every stair plank at its pit's wall moves `gap` px out (the zig-zag keeps one jump a step)."""
    moved = 0
    for (x0, x1, floor, lip) in p.pits:
        for i, (x, y, w) in enumerate(p.plats):
            if abs(x - (x0 + 4)) <= 1 and lip < y < floor and x0 + gap + w <= x1:
                p.plats[i] = (x0 + gap, y, w)
                moved += 1
    # a short block between two deep pits (<= 200 px of ground) has both its faces tiered down to the pit floors: they meet under it (a slot) and leave a perch under an overhang
    # (the build-1 walk's wedge at (4093, 281)): talus rooted 30 px into the block, its top 60 px over the floor, buries both
    ps = sorted(p.pits)
    for (a0, a1, af, al), (b0, b1, bf, bl) in zip(ps, ps[1:]):
        if 0 < b0 - a1 <= 200 and af == bf and af - al >= 150 and bf - bl >= 150:
            if R41_FLARE:  # Run 41 A: no talus ramp under tiered faces (it left a notch under an overhang where the walk's bot wedged): the block's faces FLARE outward to the floors (snowshape.flare_cap)
                p.flare = getattr(p, 'flare', []) + [(a1, b0, af, 70)]
            else:
                p.island([(a1 - 60, af), (a1 + 30, af - 60)])
                p.island([(b0 - 30, bf - 60), (b0 + 60, bf)])
    return moved


def waystation_r40(p):
    """Run 40 lane B (R38 only): S4 the Waystation as a REST with a reason to look (no enemies, no hazards). a: the falls' lip, the floor slopes down 22 px; b: the half-buried
    cart on the dip's floor (a hop), its lamp still lit, the leopard's tracks leading on (SL2); c: the fire (the rest lantern: heal + checkpoint) and the hut (SL3); d: the ruin on its
    mound: a watch-post's timber frame climbed plank to plank (58 up, 80 across) to a lookout over the ridge, optional, no reward but the view (the aurora, the ridge's crests, the
    mountain far off), then the drop back down. Returns the Walker at (1280, 320), the route walked (the careful player takes the climb)."""
    from snowlib import Walker
    w = Walker(p, 0, 320)
    w.flat(160).slope(180, 22).flat(120).slope(160, -22).flat(420)  # a, b: the lip slopes into a dip (the cart on its floor); c: the fire, the hut
    p.item('slot', 404, 342, id='SL2')
    p.item('slot', 700, 320, id='SL3')
    p.item('lantern', 700, 320, id='s4_fire')
    p.meta['slots'] += [{'id': 'SL2', 'sub': 's4', 'x': 404, 'y': 342}, {'id': 'SL3', 'sub': 's4', 'x': 700, 'y': 320}]
    p.meta['lights'] += [{'kind': 'fire', 'x': 700, 'y': 290}, {'kind': 'window', 'x': 900, 'y': 250}, {'kind': 'lantern', 'x': 439, 'y': 322}]  # the cart's lamp, still lit (the cart is a prop drawn on the dip's floor: tools/r40b/s4_props.py)
    p.meta['checkpoints'] += [{'id': 'cp_s4_0', 'x': 100, 'y': 320}]
    w.slope(70, -24).flat(80)                                        # d: the ruin's mound, its top 1110..1190 at y 296
    mx, my = w.x - 40, w.y
    R = p.route
    if R and R[-1]['op'] == 'walk':
        R[-1]['x'] = mx
    cx = mx
    for (lx, ly, lw) in [(1100, my - 58, 70), (1180, my - 116, 70), (1100, my - 174, 70), (1180, my - 232, 70), (1090, my - 290, 160)]:  # the last plank is the lookout
        p.plat(lx, ly, lw)
        tx = lx + (lw // 2 if lw < 100 else 40)
        R.append({'op': 'jump', 'x': cx, 'tx': tx, 'ty': ly, 'dj': 0, 'dash': 0})
        cx = tx
    R.append({'op': 'drop', 'x': cx, 'tx': 1310, 'ty': 320})           # off the lookout's far end, down to the hut's far side
    w.slope(70, 24).flat(20)
    for i, (a, b, ask) in enumerate([(0, 340, 'arrive: the falls behind, the floor slopes down, dusk turns to night'), (340, 640, "the cart half-buried, its lamp still lit, a leopard's tracks leading on"),
                                     (640, 1040, 'rest: the fire (full heal), the hut'), (1040, 1280, "show: the ruin's watch-post: climb to the lookout (optional), the ridge and the mountain ahead")]):
        p.meta['beats'].append({'id': 's4_%s' % 'abcd'[i], 'sub': 's4', 'x0': a, 'x1': b, 'ask': ask})
    return w


def mountain():
    """S6 the Hollow Mountain: 2560 x 1440, world y -1080..360. A cut shaft inside the dead god's mountain: from the mouth (top left) DOWN a zig-zag of ledges to a cavern
    floor (y 320), then UP the far side ring to ring (chains) and plank to plank to the door platform (top right, y -760) where Rimefang's Shaft begins. Pairs only (E's six tested pairs): a Bell and
    a Pilgrim on the descent, the cub pair on the floor, a Bell and a Wisp on the climb, two Wardens before the door. Braziers (strike to light) are the shaft's own light."""
    p = Piece('mountain', 2560, -1080, 360, 420, (200, -760), nxt='res://rooms/snow/boss/rimefang_arena.tscn')
    p.meta['subs'] = [{'id': 's6', 'x0': 0, 'x1': 2560}]
    p.meta['bands'] = [{'sub': 'mountain', 'x0': 0, 'json': 'res://art/arenas/snow/mountain/layers%s.json' % ('_r38' if R38 else '')}]  # R39: the wall as strata and the rib as bone
    R = p.route
    p.island([(0, -760), (400, -760)])                             # the mouth: a ledge in the left wall (solid rock under it down to the floor)
    if not R38:
        p.island([(400, 320), (1500, 320)])                        # the cavern floor
    p.island([(2100, -760), (2560, -760)])                         # the door platform (rock under it)
    p.item('slot', 2140, -760, id='SL4')                           # her tracks into the shaft, before the door
    p.meta['slots'].append({'id': 'SL4', 'sub': 's6', 'x': 2140, 'y': -760})
    # the descent: eight ledges, 180 wide, 120 apart, zig-zagging (a drop from each to the next)
    ledges = []
    for i in range(8):
        lx = 470 if i % 2 == 0 else 700
        ly = -680 + 120 * i
        p.plat(lx, ly, 180)
        ledges.append((lx + 90, ly))
    R.append({'op': 'walk', 'x': 380})
    cx, cy = 380, -760
    for (tx, ty) in ledges:
        if ty > cy + 30:
            R.append({'op': 'drop', 'x': cx, 'tx': tx, 'ty': ty})   # down onto the next ledge: walk off toward it
        else:
            R.append({'op': 'jump', 'x': cx, 'tx': tx, 'ty': ty, 'dj': int(abs(tx - cx) > 150), 'dash': int(abs(tx - cx) > 250)})
        cx, cy = tx, ty
    R.append({'op': 'drop', 'x': cx, 'tx': cx + 250, 'ty': 320})
    p.item('spawn', ledges[3][0], ledges[3][1], kind='bell', id='s6_a')       # pairs: a Bell and a Pilgrim on the descent
    p.item('spawn', ledges[5][0], ledges[5][1], kind='pilgrim', id='s6_b')
    # the cavern floor: the cubs and a Wisp in the dark; a checkpoint
    p.item('spawn', 800, 320, kind='cub', id='s6_c')
    p.item('spawn', 900, 320, kind='cub', id='s6_d')
    if R38:  # Run 39 (E's request): the Votive Ram on the cavern floor's level run, after the cub pair, before the hook at x 1290; 200 px of level floor each side (the shaper keeps r 200 flat around a ram)
        p.item('spawn', 1160, 320, kind='ram', id='s6_ram')
    p.meta['checkpoints'] += [{'id': 'cp_s6_0', 'x': 200, 'y': -760, 'pass': False, 'r': 100}, {'id': 'cp_s6_bottom', 'x': 640, 'y': 320, 'pass': False, 'r': 160}]
    if R38:
        return mountain_climb_r40(p)
    R.append({'op': 'goto', 'x': 1290})
    # the ascent: chains (rings) up the far wall, planks between them; the god's rib is the painting behind
    rings = [(1400, 120), (1590, -50), (1780, -230), (1960, -420), (2110, -610)]
    for rx, ry in rings:
        p.item('ring', rx, ry)
    for px, py, pw in ((1560, 150, 110), (1720, -10, 110), (1890, -190, 110), (2000, -390, 160), (1960, -570, 110)):
        p.plat(px, py, pw)                                         # rests between the rings: a plank at each chain's foot (the hook is the quick way)
    R.append({'op': 'hook', 'x': 1290, 'rx': rings[0][0], 'ry': rings[0][1], 'more': [[rx, ry] for rx, ry in rings[1:]], 'tx': 2160, 'ty': -760})
    p.item('spawn', 2330, -760, kind='warden', id='s6_f')            # before the door: two Wardens on the platform (E's tested pair); a Bell and a Wisp on the plank over the way
    p.item('spawn', 2490, -760, kind='warden', id='s6_h')
    p.item('spawn', 2080, -390, kind='bell', id='s6_g')
    p.item('spawn', 2010, -390, kind='wisp', id='s6_e')
    p.item('lantern', 2180, -760, id='s6_door')
    p.meta['lights'] += [{'kind': 'lantern', 'x': 2180, 'y': -804}]
    p.meta['checkpoints'].append({'id': 'cp_s6_door', 'x': 2200, 'y': -760, 'pass': False, 'r': 120})
    p.item('brazier', 560, -680 + 0, id='b0')                        # braziers: struck, they light (a source the painting does not have)
    p.item('brazier', 800, 320, id='b1')
    p.item('brazier', 1460, 320, id='b2')
    p.item('brazier', 2060, -760, id='b3')
    for bx, by in ((560, -680), (800, 320), (1460, 320), (2060, -760)):
        p.meta['lights'].append({'kind': 'brazier', 'x': bx, 'y': by - 30})
    for x in range(500, 1400, 300):
        p.meta['lights'].append({'kind': 'ichor', 'x': x, 'y': 312, 'w': 260})
    R.append({'op': 'goto', 'x': 2480})
    p.meta['exit_rect'] = [2440, -900, 120, 140]
    p.meta['stages'] = [320, -760]
    for i, ask in enumerate(['the mouth: a ledge in the wall, the dark below', 'the descent: eight ledges, a Bell, a Pilgrim', 'the cavern floor: the cub pair in the dark',
                             'the climb: chains and planks up the god\'s rib', 'the door: two Wardens, a lantern, her tracks (a Bell and a Wisp over the way)']):
        p.meta['beats'].append({'id': 's6_%s' % 'abcde'[i], 'sub': 's6', 'x0': 0, 'x1': 2560, 'ask': ask})
    return p


def mountain_climb_r40(p):
    """Run 40 lane B (R38 only): the way back up S6 is a CLIMB, not one hook chain (Run 39: the bot hooked five rings in ~6 s). Four rooms stacked up the far side:
      d1 the buttress: the cavern floor ends in three rock shelves (56 / 62 / 58 up; jump), a brazier on its top (strike: it lights the climb);
      d1b the dash over the shaft: a 250 px gap from the buttress top to the shoulder at the column's foot (double jump + dash); a fall lands in a pit with a stair back up the buttress;
      d2 the chain swing: two rings over the open dark (hook, hook) to a rock shelf jutting from the column (a brazier, the mid checkpoint);
      d3 the ladder: four planks zig-zag up the column's face (jump) to the last ring (hook), then the column's top: the door, the Wardens."""
    from snowlib import Walker
    R = p.route
    w = Walker(p, 400, 320)
    w.flat(970)                                                    # the cavern floor (the cubs, the ram: level 200 px round its stake) to the buttress
    w.up(56).flat(66).up(62).flat(58).up(58).flat(240)             # d1: three rock shelves, each its own height and width (WORLD_RULES R2), a 240 px top (>= 200 level after its shoulders): the rest ledge
    bx_top, by_top = w.x, w.y                                       # (1734, 144) the buttress top
    p.item('brazier', bx_top - 205, by_top, id='b2')
    if R and R[-1]['op'] == 'walk':
        R[-1]['x'] = min(R[-1]['x'], bx_top - 30)
    w.end()
    ux0, uy = bx_top + 250, by_top - 40                             # d1b: the shoulder at the column's foot (1980, 104), a 250 px gap
    p.island([(ux0, uy), (2156, uy - 4)])                            # runs 50 px into the column (no sliver of dark between them: the lead's seam)
    R.append({'op': 'jump', 'x': bx_top - 24, 'tx': ux0 + 30, 'ty': uy, 'dj': 1, 'dash': 1, 'crossing': 1})
    p.island([(bx_top, 320), (ux0, 320)])                           # the shaft's floor: a fall is a detour (a stair back up the buttress), never out of the world
    p.pit_stairs(bx_top, by_top, 320, 'left')
    p.pits.append((bx_top, ux0, 320, by_top))
    r1, r2 = (ux0 - 69, uy - 199), (ux0 - 19, uy - 422)              # d2: two rings over the dark: (1915, -95), (1965, -318), <= 230 px apart (the hook's 240)
    for rx, ry in (r1, r2):
        p.item('ring', rx, ry)
    sy = r2[1] + 20                                                 # the shelf (rock, jutting from the column's face), 10 px over the second ring's hang (feet at ring + 30)
    p.ribbon([(ux0 + 10, sy), (2156, sy)], thick=36)               # its root 50 px inside the column
    R.append({'op': 'hook', 'x': ux0 + 66, 'rx': r1[0], 'ry': r1[1], 'more': [[r2[0], r2[1]]], 'tx': ux0 + 60, 'ty': sy})  # thrown walking LEFT, toward the first ring (the walk ran right past it: out of range)
    p.item('brazier', 2070, sy, id='b_mid')
    p.meta['checkpoints'].append({'id': 'cp_s6_mid', 'x': ux0 + 50, 'y': sy, 'pass': False, 'r': 90})
    ladder = [(2020, sy - 62), (1940, sy - 124), (2020, sy - 186), (1940, sy - 248)]  # d3: one jump a plank (62 up, 80 across), the column's face on the right
    cx, cy = ux0 + 60, sy
    for lx, ly in ladder:
        p.plat(lx, ly, 70)
        R.append({'op': 'jump', 'x': cx, 'tx': lx + 35, 'ty': ly, 'dj': 0, 'dash': 0})
        cx, cy = lx + 35, ly
    r3 = (2060, -770)                                               # the last ring: its hang's feet 20 px under the column's top, 40 px clear of its shoulder
    p.item('ring', r3[0], r3[1])
    R.append({'op': 'hook', 'x': cx, 'rx': r3[0], 'ry': r3[1], 'tx': 2160, 'ty': -760})
    p.item('spawn', 2330, -760, kind='warden', id='s6_f')            # before the door: two Wardens on the platform (E's tested pair)
    p.item('spawn', 2490, -760, kind='warden', id='s6_h')
    p.item('spawn', bx_top - 120, by_top, kind='bell', id='s6_g')     # E's Bell and Wisp: on the buttress top (a 214 px level rest ledge he reaches standing, off every hook line; E's rule)
    p.item('spawn', bx_top - 40, by_top - 40, kind='wisp', id='s6_e')
    p.item('lantern', 2180, -760, id='s6_door')
    p.meta['lights'] += [{'kind': 'lantern', 'x': 2180, 'y': -804}]
    p.meta['checkpoints'].append({'id': 'cp_s6_door', 'x': 2200, 'y': -760, 'pass': False, 'r': 120})
    p.item('brazier', 560, -680, id='b0')
    p.item('brazier', 800, 320, id='b1')
    p.item('brazier', 2130, -760, id='b3')
    for bx, by in ((560, -680), (800, 320), (bx_top - 205, by_top), (2070, sy), (2130, -760)):
        p.meta['lights'].append({'kind': 'brazier', 'x': bx, 'y': by - 30})
    for x in range(500, 1400, 300):
        p.meta['lights'].append({'kind': 'ichor', 'x': x, 'y': 312, 'w': 260})
    p.meta['lights'].append({'kind': 'ichor', 'x': (bx_top + ux0) // 2, 'y': 312, 'w': ux0 - bx_top})
    R.append({'op': 'goto', 'x': 2480})
    p.meta['exit_rect'] = [2440, -900, 120, 140]
    p.meta['stages'] = [320, sy, -760]
    stair_clearance_r40(p)
    for i, ask in enumerate(['the mouth: a ledge in the wall, the dark below', 'the descent: eight ledges, a Bell, a Pilgrim', 'the cavern floor: the cub pair in the dark',
                             'the climb: the buttress, a dash over the shaft, two chains to the shelf, a ladder up the column, the last chain',
                             'the door: two Wardens, a lantern, her tracks']):
        p.meta['beats'].append({'id': 's6_%s' % 'abcde'[i], 'sub': 's6', 'x0': 0, 'x1': 2560, 'ask': ask})
    return p


def join():
    """J the Rib Gate: 2 screens, 1280 x 360, y 0..360, walk only (0.5 min): the dead god's rib arches over the pass (its pillar is the line), the snow thins to ash
    stubble, the Fortress on its mesa far away. The floor keeps the Wasteland's join_snow line (y 320); the far edge hands the route back (SnowPass.done)."""
    p = Piece('join', 1280, 0, 360, 420, (100, 320), nxt='pass_end')
    p.meta['subs'] = [{'id': 'j', 'x0': 0, 'x1': 1280}]
    p.meta['bands'] = [{'sub': 'join', 'x0': 0, 'json': 'res://art/arenas/snow/join/layers.json'}]
    w = Walker_(p)
    p.item('slot', 640, 320, id='SL6')
    p.meta['slots'].append({'id': 'SL6', 'sub': 'j', 'x': 640, 'y': 320})
    p.meta['checkpoints'].append({'id': 'cp_j_0', 'x': 100, 'y': 320})
    p.item('pole', 260, 320)
    p.item('pole', 1000, 320)
    p.meta['drifts'] += [[300, 420]]
    p.meta['beats'].append({'id': 'j_a', 'sub': 'j', 'x0': 0, 'x1': 640, 'ask': 'the pass beyond: the last snow, the rib arching over'})
    p.meta['beats'].append({'id': 'j_b', 'sub': 'j', 'x0': 640, 'x1': 1280, 'ask': 'the Rib Gate: snow thins to ash, the Fortress far off'})
    return p


def Walker_(p):
    from snowlib import Walker
    w = Walker(p, 0, 320)
    if R38 and R41_RIBGATE:  # Run 41 A: the bank is a swell (70 px ramps), not a box with vertical ends (R1: a flat top over 160 px with square ends read as a block)
        w.flat(490).slope(70, -24).flat(230).slope(70, 24).flat(1280 - w.x)
        p.route[:] = [{'op': 'walk', 'x': 560}, {'op': 'walk', 'x': 790}, {'op': 'walk', 'x': 860}, {'op': 'walk', 'x': 1000}, {'op': 'walk', 'x': 1240}]  # walk only: the beats' stops (Run 37 had a jump and a drop here; r38_w_shape_test: the route is never shorter)
    else:
        w.flat(560).up(24).flat(300).down(24).flat(1280 - w.x)  # a snow bank and its far side: the only vertical in a walk-only piece
    p.route.append({'op': 'goto', 'x': 1250})
    w.end()
    return w


PIECES = [trail, falls, ridge, mountain, join]

R38 = False  # Run 38 W: the second pass writes the shaped layout (tag _r38) beside Run 37's, which stays byte for byte
R40_TAIL = True  # Run 40 B: S5's dash tail lands clear of the tower's ladder (R38 only: the block it sits in is R38's)
R41_YARD = True  # Run 41 A: S5 n the exam yard appended at the ridge's end (R38 only)
R41_RIBGATE = True  # Run 41 A: the Rib Gate's bank as a swell (R38 only)
R41_CP5 = True  # Run 41 A: the S3 lip's checkpoint (R38 only: the checkpoints list of the shaped file)
R41_LEDGE = True  # Run 41 A: the arena cub's ledge at S5 e (R38 only)
R41_FLARE = True  # Run 41 A: the wedge block's faces flare to the pit floors instead of talus ramps (R38 only; tools/r41a/clearance.py proves no pocket / lip end at x 4010-4110)
R40_END = True  # Run 40 B: two rooms appended at S5's end (R38 only), the ridge 9600 wide

if __name__ == '__main__':
    from snowshape import shape_piece
    for fn in PIECES:
        pc = fn()
        print(pc.pid, write(pc, ROOT), 'chunks')
        R38 = True
        pc2 = fn()
        pc2 = shape_piece(pc2)
        print(pc2.pid, write(pc2, ROOT, '_r38'), 'chunks (r38)')
        R38 = False
