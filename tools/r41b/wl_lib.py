# Run 41 B: the Wasteland's layout language = the Snow's (snowlib.py, copied: Piece, Walker, clipping) with its own writer below (chunks41, place41.json). World px, y down, the walk line of a horizontal piece at
# y 320 (docs/goal37/MAP.md). A piece is a list of GROUND polylines (the walk line: slopes and steps are its segments, closed down to `base`), solid
# rects (walls: cairns, pillars), ice walls, one-way platforms, and ITEMS (rings, lanterns, poles, shrine, slots, spawns, hazards). The writer cuts
# everything into 640 px chunk scenes (rooms/snow/chunks/<piece>_<n>.tscn, SnowChunk exports, chunk-local x, world y) and writes data/snow/<piece>.json.
import json, os

CH = 640


def fl(v):
    return '%s' % (float(v),)


class Piece:
    def __init__(self, pid, w, top, bottom, base, start, nxt=''):
        self.pid, self.w, self.top, self.bottom, self.base = pid, w, top, bottom, base
        self.start = start
        self.nxt = nxt
        self.ground = []      # polylines [(x, y), ...] x non-decreasing; vertical steps = equal x (Run 39: a tiered face may go back in x inside its own bounds, never across a chunk cut)
        self.caps = []        # Run 39: per polyline {'l': [...], 'r': [...]} the tiered face of a free end down to `base` (None = a vertical drop to the base), written by snowshape
        self.ribbons = []     # ([(x, y), ...], thickness)
        self.walls = []       # (x, y, w, h)
        self.ice = []         # (x, y, w, h)
        self.plats = []       # (x, y, w)
        self.items = []       # {'k':..., 'x':..., 'y':..., ...}
        self.meta = {'subs': [], 'checkpoints': [], 'beats': [], 'props': [], 'layers': [], 'enemy_scenes': []}
        self.pits = []        # (x0, x1, floor_y): for the length table and tests
        self.route = []       # SnowBot's steps: [{'op': walk|jump|hook|drop|wait, ...}] in play order (the layout's own proof: the bot has to be able to do it)

    def secret(self, sid, from_xy, planks, rest=False):
        """An optional side ledge (WORLD_RULES: length that is a choice): a chain of one-way planks from the walk line (from_xy = where the first jump starts) to an alcove with a
        lore-cairn slot (a marker: no text) and, with rest=True, a rest lantern. The chain keeps to one jump a step (<= 62 up, <= 140 across): the test reads data "secrets"."""
        fx, fy = from_xy
        for (x, y, w) in planks:
            self.plat(x, y, w)
        lx, ly, lw = planks[-1]
        self.item('slot', lx + lw // 2, ly, id=sid)
        self.meta['slots'].append({'id': sid, 'sub': '', 'x': lx + lw // 2, 'y': ly, 'lore': True})
        if rest:
            self.item('lantern', lx + lw - 14, ly, id=sid + '_rest')
        self.meta.setdefault('secrets', []).append({'id': sid, 'from': [fx, fy], 'planks': [list(q) for q in planks], 'rest': rest})

    # ---- ground helpers
    def island(self, pts):
        self.ground.append([(int(x), int(y)) for x, y in pts])

    def ribbon(self, pts, thick=40):
        """A thin ground band: the walk line `pts` with `thick` px of solid under it (open air below: a lower path can run under it)."""
        self.ribbons.append(([(int(x), int(y)) for x, y in pts], thick))

    def ground_y(self, x, pts=None):
        """The walk line's y at world x on the polyline `pts` (default: the first island)."""
        pts = pts or self.ground[0]
        for a, b in zip(pts, pts[1:]):
            if a[0] <= x <= b[0] and b[0] > a[0]:
                return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
        return pts[-1][1]

    def wall(self, x, y, w, h):
        self.walls.append((x, y, w, h))

    def plat(self, x, y, w):
        self.plats.append((x, y, w))

    def item(self, k, x, y, **kw):
        d = {'k': k, 'x': float(x), 'y': float(y)}
        d.update(kw)
        self.items.append(d)

    def pit_stairs(self, x_wall, y_lip, y_floor, side='left', w=64, gap=84):
        """Ledge stairs up a pit's wall (one-way planks, zigzag, never more than 60 px between two): the way out of a fall. side 'left' = the pit's left wall at
        x_wall (planks to its right)."""
        h = y_floor - y_lip
        n = max(2, -(-h // 60) - 1)
        xs = [x_wall + 4, x_wall + 4 + gap]
        for i in range(n):
            y = round(y_floor - h * (i + 1) / (n + 1))
            x = xs[i % 2] if side == 'left' else x_wall - 4 - w - (gap if i % 2 else 0)
            self.plat(x, y, w)


# ---- clipping
def clip_poly(pts, x0, x1):
    res = []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if max(a[0], b[0]) < x0 or min(a[0], b[0]) > x1:
            continue
        if a[0] == b[0]:
            seg = [a, b] if x0 <= a[0] <= x1 else []
        elif b[0] > a[0]:
            t0 = max(0.0, (x0 - a[0]) / (b[0] - a[0]))
            t1 = min(1.0, (x1 - a[0]) / (b[0] - a[0]))
            if t1 < t0:
                continue
            seg = [(round(a[0] + (b[0] - a[0]) * t0), round(a[1] + (b[1] - a[1]) * t0)), (round(a[0] + (b[0] - a[0]) * t1), round(a[1] + (b[1] - a[1]) * t1))]
        else:  # Run 39: a face that goes back (an overhang): the segment runs right to left
            t0 = max(0.0, (x1 - a[0]) / (b[0] - a[0]))
            t1 = min(1.0, (x0 - a[0]) / (b[0] - a[0]))
            if t1 < t0:
                continue
            seg = [(round(a[0] + (b[0] - a[0]) * t0), round(a[1] + (b[1] - a[1]) * t0)), (round(a[0] + (b[0] - a[0]) * t1), round(a[1] + (b[1] - a[1]) * t1))]
        for p in seg:
            if not res or res[-1] != p:
                res.append(p)
    return res


def clip_rect(r, x0, x1):
    x, y, w, h = r
    a, b = max(x, x0), min(x + w, x1)
    if b - a <= 0:
        return None
    return (a, y, b - a, h)


def v2a(pts):
    return 'PackedVector2Array(%s)' % ', '.join('%s, %s' % (fl(x), fl(y)) for x, y in pts)


def arr(kind, items, f):
    if not items:
        return 'Array[%s]([])' % kind
    return 'Array[%s]([%s])' % (kind, ', '.join(f(i) for i in items))


def dict_lit(d):
    parts = []
    for k, v in d.items():
        if isinstance(v, str):
            parts.append('"%s": "%s"' % (k, v))
        elif isinstance(v, bool):
            parts.append('"%s": %s' % (k, 'true' if v else 'false'))
        elif isinstance(v, int):
            parts.append('"%s": %d' % (k, v))
        else:
            parts.append('"%s": %s' % (k, fl(v)))
    return '{%s}' % ', '.join(parts)


ROOM_TSCN = '''[gd_scene load_steps=4 format=3]

[ext_resource type="Script" path="%s" id="1_room"]
[ext_resource type="PackedScene" path="res://game/actors/hero.tscn" id="2_hero"]
[ext_resource type="Script" path="res://game/world/pixel_camera.gd" id="3_cam"]

[node name="World" type="Node2D"]
script = ExtResource("1_room")
data_path = "%s"

[node name="Chunks" type="Node2D" parent="."]

[node name="LandSpot" type="Marker2D" parent="."]
position = Vector2(%d, 320)

[node name="Hero" parent="." instance=ExtResource("2_hero")]

[node name="Effects" type="Node2D" parent="." groups=["fx_layer"]]

[node name="Camera" type="Camera2D" parent="."]
script = ExtResource("3_cam")
target_path = NodePath("../Hero")
'''


def chunk_geometry(piece, i):
    """The chunk i's closed ground polygons, planks and items (chunk-local x, world y), as the Snow's writer cuts them."""
    x0, x1 = i * CH, min((i + 1) * CH, piece.w)
    grounds = []
    for gi, pl in enumerate(piece.ground):
        c = clip_poly(pl, x0, x1)
        if len(c) >= 2 and (c[-1][0] > c[0][0] or abs(c[-1][1] - c[0][1]) > 0):
            cap = piece.caps[gi] if gi < len(piece.caps) else None
            rcap = cap.get('r') if cap and tuple(c[-1]) == tuple(pl[-1]) else None
            lcap = cap.get('l') if cap and tuple(c[0]) == tuple(pl[0]) else None
            poly = [(x - x0, y) for x, y in c]
            poly += [(x - x0, y) for x, y in rcap] if rcap else [(c[-1][0] - x0, piece.base)]
            poly += [(x - x0, y) for x, y in reversed(lcap)] if lcap else [(c[0][0] - x0, piece.base)]
            if c[-1][0] > c[0][0]:
                grounds.append(poly)
    plats = []
    for p in piece.plats:
        c = clip_rect((p[0], p[1], p[2], 8), x0, x1)
        if c:
            plats.append((c[0] - x0, c[1], c[2], 8))
    walls = []
    for r in piece.walls:
        c = clip_rect(r, x0, x1)
        if c:
            walls.append((c[0] - x0, c[1], c[2], c[3]))
    its = []
    for it in piece.items:
        if x0 <= it['x'] < x1 or (i == (piece.w + CH - 1) // CH - 1 and it['x'] >= x1):
            d = dict(it)
            d['x'] = it['x'] - x0
            its.append(d)
    return grounds, plats, its, walls


def world_polys(piece):
    """Every ground polygon in WORLD coordinates (the polyline closed by its caps or down to the base): the painter and the tests read these."""
    out = []
    for gi, pl in enumerate(piece.ground):
        cap = piece.caps[gi] if gi < len(piece.caps) else None
        poly = [tuple(p) for p in pl]
        rcap = cap.get('r') if cap else None
        lcap = cap.get('l') if cap else None
        poly += [tuple(p) for p in rcap] if rcap else [(pl[-1][0], piece.base)]
        poly += [tuple(p) for p in reversed(lcap)] if lcap else [(pl[0][0], piece.base)]
        out.append(poly)
    return out


def write(piece, root, art_dir='art/arenas/wasteland/r41', tag='', chunk_dir='rooms/wasteland/chunks41', json_rel='rooms/wasteland/place41.json', scene_rel='rooms/wasteland/place41.tscn',
          script='res://game/world/wasteland/wasteland_room.gd', cprefix='p'):
    """Run 42 A: the paths are parameters (the Eye's arena is its own piece); the defaults write place41 exactly as Run 41 did."""
    os.makedirs(os.path.join(root, chunk_dir), exist_ok=True)
    os.makedirs(os.path.join(root, 'data/wasteland'), exist_ok=True)
    n = (piece.w + CH - 1) // CH
    rows = []
    for i in range(n):
        x0, x1 = i * CH, min((i + 1) * CH, piece.w)
        grounds, plats, its, walls = chunk_geometry(piece, i)
        name = '%s%02d' % (cprefix, i)
        play = os.path.join(art_dir, 'play_%02d.png' % i).replace('\\', '/')
        have = os.path.exists(os.path.join(root, play))
        ext = ['[ext_resource type="Script" path="res://game/world/wasteland/wasteland_chunk.gd" id="1_chunk"]']
        if have:
            ext.append('[ext_resource type="Texture2D" path="res://%s" id="2_play"]' % play)
        lines = ['[gd_scene load_steps=%d format=3]' % (len(ext) + 1), ''] + ext + ['', '[node name="%s" type="Node2D"]' % name.upper(), 'script = ExtResource("1_chunk")',
                 'width = %s' % fl(x1 - x0), 'bottom = %s' % fl(piece.base),
                 'ground = %s' % arr('PackedVector2Array', grounds, v2a),
                 'platforms = %s' % arr('Rect2', plats, lambda r: 'Rect2(%s, %s, %s, %s)' % tuple(fl(v) for v in r)),
                 'walls = %s' % arr('Rect2', walls, lambda r: 'Rect2(%s, %s, %s, %s)' % tuple(fl(v) for v in r)),
                 'items = %s' % arr('Dictionary', its, dict_lit), 'greybox = %s' % ('false' if have else 'true')]
        if have:
            lines += ['', '[node name="Play" type="Sprite2D" parent="."]', 'z_index = -10', 'texture = ExtResource("2_play")', 'centered = false', 'texture_filter = 1']
        open(os.path.join(root, chunk_dir, '%s.tscn' % name), 'w', newline='\n').write('\n'.join(lines) + '\n')
        rows.append({'id': name, 'path': 'res://%s/%s.tscn' % (chunk_dir, name), 'x0': x0, 'x1': x1})
    data = {'_about': 'Run 41 B: written by tools/r41b/wl_build.py (the layout lives there). World px, y down, the plain\'s walk line y 320.',
            'id': piece.pid, 'top': piece.top, 'bottom': piece.bottom, 'floor_y': 320, 'start_x': piece.start[0], 'start_y': piece.start[1],
            'exit_pad_px': 24, 'chunks': rows}
    if piece.nxt:
        data['next'] = piece.nxt
    data.update(piece.meta)
    data['pits'] = [list(p) for p in piece.pits]
    data['plats'] = [list(p) for p in piece.plats]
    data['walls'] = [list(r) for r in piece.walls]
    data['room_w'] = piece.w
    data['route'] = piece.route
    data['ground'] = [[list(pt) for pt in line] for line in piece.ground]
    if piece.caps:
        data['caps'] = [{k: ([list(pt) for pt in v] if v else None) for k, v in cp.items()} for cp in piece.caps]
    data['items'] = [dict(it) for it in piece.items]
    json.dump(data, open(os.path.join(root, json_rel), 'w', newline='\n'), indent=1)
    open(os.path.join(root, scene_rel), 'w', newline='\n').write(ROOM_TSCN % (script, 'res://' + json_rel, piece.start[0]))
    return len(rows)


# ---- the walker: draws the walk line and writes the route that proves it
# Reach (measured, rooms/snow/_build/snow_probe.gd --reach=1): a running jump 172 px across / 80 up; + double jump 292 / 143 up; + dash 260 / 80; both 384 / 142.
# The layout keeps to: one jump <= 150 across and <= 66 up; a double jump <= 250 across and <= 125 up; dash too <= 340 across; wider = a ring (the hook).
class Walker:
    def __init__(self, piece, x, y):
        self.p, self.x, self.y = piece, x, y
        self.pts = [(x, y)]

    def _go(self, nx, ny):
        self.x, self.y = nx, ny
        self.pts.append((nx, ny))

    def _walk(self):
        if self.p.route and self.p.route[-1]['op'] == 'walk':
            self.p.route[-1]['x'] = self.x
        else:
            self.p.route.append({'op': 'walk', 'x': self.x})

    def flat(self, w):
        self._go(self.x + w, self.y)
        self._walk()
        return self

    def slope(self, w, dy):
        self._go(self.x + w, self.y + dy)
        self._walk()
        return self

    def _jump(self, lx, ly, tx, ty, crossing=False):
        dx, up = abs(tx - lx), ly - ty
        assert up <= 125 and dx <= 340, 'unreachable jump %s' % ((lx, ly, tx, ty),)
        st = {'op': 'jump', 'x': lx, 'tx': tx, 'ty': ty, 'dj': int(up > 66 or dx > 150), 'dash': int(dx > 250)}
        if crossing:
            st['crossing'] = 1  # over a drop: not tried in a gust (the bot waits in a lee for the clear window)
        self.p.route.append(st)

    def _stop_before(self, x):
        """The walk before a jump ends at x (short of the wall: he cannot walk into it)."""
        if self.p.route and self.p.route[-1]['op'] == 'walk':
            self.p.route[-1]['x'] = min(self.p.route[-1]['x'], x)

    def up(self, h):
        """A vertical step up of h (a bank, a stair tread): a jump on to it."""
        if h > 12:
            self._stop_before(self.x - 40)
            self._jump(self.x - 26, self.y, self.x + 34, self.y - h)
        self._go(self.x, self.y - h)
        return self

    def down(self, d):
        """A vertical drop of d (the edge of a bank): he runs off it and lands below."""
        self._go(self.x, self.y + d)
        if d > 12:
            self.p.route.append({'op': 'drop', 'x': self.x + 24, 'ty': self.y})
        self._go(self.x + (40 if d < 100 else int(60 + 0.4 * d)), self.y)  # a long fall carries him on: the landing is as long as the fall asks
        return self

    def stair_up(self, n, rise, tread=64):
        for _ in range(n):
            self.flat(tread).up(rise)
        return self

    def stair_down(self, n, drop, tread=64):
        for _ in range(n):
            self.down(drop).flat(tread - 40)
        return self

    def climb(self, h, plank_w=70):
        """A wall of height h across the path with a zig-zag of one-way planks up its left face (<= 62 px apart): the way over. The last plank is on the wall's side."""
        n = max(1, -(-h // 62) - 1)
        step = h / (n + 1)
        x_w, y_f = self.x, self.y
        self._stop_before(x_w - 150)
        cx, cy = x_w - 130, y_f
        for i in range(n):
            py = round(y_f - step * (i + 1))
            px = x_w - 92 if (n - 1 - i) % 2 == 0 else x_w - 170
            self.p.plat(px, py, plank_w)
            tx = px + plank_w // 2
            self._jump(cx, cy, tx, py)
            cx, cy = tx, py
        self._jump(cx, cy, x_w + 36, y_f - h)
        self._go(x_w, y_f - h)
        return self

    def gap(self, w, dy=0, ring=None, floor_pit=None):
        """The walk line stops and starts again w px on (dy lower): a jump, or the hook when it is too wide. `floor_pit` = the pit's floor y (a slab and a
        stair of planks out of it are added)."""
        x0, y0 = self.x, self.y
        self._stop_before(x0 - 34)  # the walk ends short of the lip: the jump or the hook starts from a run-up, never from the edge
        self.end()
        self.x, self.y = x0 + w, y0 + dy
        self.pts = [(self.x, self.y)]
        if ring is not None:
            rx, ry = ring
            self.p.item('ring', rx, ry)
            self.p.route.append({'op': 'hook', 'x': x0 - 16, 'rx': rx, 'ry': ry, 'tx': self.x + 30, 'ty': self.y})
        else:
            self._jump(x0 - 20, y0, self.x + 30, self.y, crossing=True)
        if floor_pit is not None:
            self.p.island([(x0, floor_pit), (self.x, floor_pit)])
            self.p.pit_stairs(x0, min(y0, self.y), floor_pit, 'left')
            self.p.pits.append((x0, self.x, floor_pit, min(y0, self.y)))
        return self

    def ledges(self, specs):
        """Floating one-way ledges (x, y, w) the route jumps along (the caller makes the gap/pit around them)."""
        cx, cy = self.x, self.y
        for (lx, ly, lw) in specs:
            self.p.plat(lx, ly, lw)
            self._jump(cx, cy, lx + lw // 2, ly)
            cx, cy = lx + lw // 2, ly
        return cx, cy

    def chasm(self, w, ledges, pit_floor=320):
        """A chasm w wide crossed on floating ledges [(dx, y, width)] (dx from the near lip): a pit floor with a stair of planks out of it."""
        x0, y0 = self.x, self.y
        self._stop_before(x0 - 34)
        self.end()
        specs = [(x0 + dx, y, lw) for dx, y, lw in ledges]
        cx, cy = self.ledges_from(x0, y0, specs)
        self.x, self.y = x0 + w, y0
        self.pts = [(self.x, self.y)]
        self._jump(cx, cy, self.x + 30, self.y, crossing=True)
        self.p.island([(x0, pit_floor), (self.x, pit_floor)])
        self.p.pit_stairs(x0, y0, pit_floor, 'left')
        self.p.pits.append((x0, self.x, pit_floor, y0))
        return self

    def ledges_from(self, x0, y0, specs):
        cx, cy = x0 - 20, y0
        for (lx, ly, lw) in specs:
            self.p.plat(lx, ly, lw)
            self._jump(cx, cy, lx + lw // 2, ly, crossing=True)
            cx, cy = lx + lw // 2, ly
        return cx, cy

    def end(self):
        if len(self.pts) >= 2:
            self.p.island(self.pts)
        self.pts = []
