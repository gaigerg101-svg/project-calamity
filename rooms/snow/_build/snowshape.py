# Run 38 W: the profile pass (docs/goal38/WORLD_RULES.md R1/R2). GG, 20 Nov: "platforming in area is too square looking ... going up vertically and horizontally ... not more natural or curved
# or uneven". Run 37's Walker writes every riser as an equal-x step and every run as a flat line; this pass turns a Piece's ground polylines into shaped ones BEFORE the writer clips them into chunks,
# so the collision polygon (SnowChunk._solid_poly) and the painted picture (tools/r37a/snow_play.py reads the same polygons) are one shape:
#   - a rise (the face to a higher block) gets a concave foot flare, a leaning face with a little unevenness, and a rounded shoulder (top corner) instead of a vertical edge and a square top;
#   - a drop gets a rounded shoulder and a face that flares outward toward its foot;
#   - tall faces (>= 150) get one inward ledge (the block tapers);
#   - a flat run >= 160 px gets swells (a rise or dip of 5-12 px, slopes <= 8 degrees), kept away from anything a route or an item stands on;
#   - every free polyline end (the lips of a pit) gets a rounded shoulder.
# Nothing the route reads changes: x of every riser stays the face's top line (+-16), y of every landing is the nominal y (swells are kept out of jump and item ranges).
import copy
import math
import zlib


def _hf(*a):
    """A deterministic 0..1 value from its arguments."""
    return (zlib.crc32(('|'.join(str(v) for v in a)).encode()) % 10007) / 10007.0


def keepouts(piece):
    """x ranges where the walk line must stay exactly nominal: items, walls, every route jump's origin and landing, hooks, drops, pit and gap edges."""
    ks = []
    for it in piece.items:
        if it['k'] in ('spawn', 'lantern', 'shrine', 'brazier', 'crumble', 'thin_ice', 'icicle', 'pole'):
            r = 36 if it['k'] == 'pole' else 52
            if it['k'] == 'spawn' and it.get('kind') in ('ram', 'stump'):
                r = 200 if it.get('kind') == 'ram' else 150  # the ram's chain is a flat-ground line (110 px + horns 40 each side); the stump's parry lesson needs a level floor
            ks.append((it['x'] - r, it['x'] + r + (it.get('w', 0) if it['k'] in ('thin_ice', 'crumble') else 0)))
    for (x, y, w, h) in piece.walls:
        ks.append((x - 36, x + w + 36))
    ks += [tuple(r) for r in getattr(piece, 'level', [])]  # Run 41 A: ranges the layout asks to stay dead level (the exam yard's floor: E's spawns are added from an overlay, not items)
    for st in piece.route:
        op = st['op']
        if op == 'shaft':
            ks.append((st['x'] - 110, st['x'] + 110))  # the wall-jump shafts hang their pillars 50 px over the floor: the floor under them stays level
        if op in ('jump', 'hook', 'drop', 'wait'):
            ks.append((st.get('x', 0) - 56, st.get('x', 0) + 56))
            if 'tx' in st:
                ks.append((st['tx'] - 64, st['tx'] + 64))
    return ks


def _free(x, ks, r=0.0):
    for a, b in ks:
        if a - r <= x <= b + r:
            return False
    return True


def _mono(pts):
    """x strictly increasing (the polygon's top edge is a function of x); ints."""
    out = []
    for x, y in pts:
        x, y = int(round(x)), int(round(y))
        if out and x <= out[-1][0]:
            x = out[-1][0] + 1
        out.append((x, y))
    return out


def face_up(x, yb, yt, L, tag, room_right):
    """The face of a rise at x (foot yb below the top yt): foot flare, a leaning face, the shoulder. Points from the foot to the shoulder's end (x increasing)."""
    h = yb - yt
    pts = []
    ts = [0.0, 0.10, 0.26, 0.44, 0.62, 0.78, 0.90]
    for i, t in enumerate(ts):
        dx = -L * (1.0 - t) ** 1.8 + (_hf(tag, i, 'u') - 0.5) * (2.0 if i else 0.0)
        pts.append((x + dx, yb - h * t))
    sh = min(11.0, 0.16 * h)
    sw = min(18.0, room_right)
    pts += [(x + 0.5, yt + sh * 0.55), (x + sw * 0.3, yt + sh * 0.2), (x + sw * 0.62, yt + 1), (x + sw, yt)]
    return pts


def face_down(x, yt, yb, L, tag, room_right):
    """The face of a drop at x (top yt, foot yb), going right: the shoulder, a face that flares outward toward its foot."""
    h = yb - yt
    sw = 16.0
    pts = [(x - sw, yt), (x - sw * 0.55, yt + 1), (x - 3, yt + min(10.0, 0.16 * h) * 0.55), (x, yt + min(10.0, 0.16 * h))]
    ts = [0.22, 0.4, 0.58, 0.74, 0.88, 1.0]
    for i, t in enumerate(ts):
        dx = L * t ** 1.8 + (_hf(tag, i, 'd') - 0.5) * 2.0
        pts.append((x + dx, yt + h * t))
    return pts


def notch(pts, tag):
    """A tall face (the polyline's rise run) gets one inward ledge: the face stops at its middle, a 12-14 px shelf that slopes a little, then the upper face goes on: the block tapers."""
    return pts


def process(pts, ks, room_w, seed):
    """One ground polyline -> the shaped polyline."""
    out = []
    n = len(pts)
    i = 0
    while i < n:
        x, y = pts[i]
        nxt = pts[i + 1] if i + 1 < n else None
        if nxt is not None and nxt[0] == x and abs(nxt[1] - y) >= 24:
            prev = out[-1] if out else None
            after = pts[i + 2] if i + 2 < n else None
            tag = '%s_%d_%d' % (seed, x, y)
            h = abs(nxt[1] - y)
            if nxt[1] < y:  # a rise: y is the foot, nxt the top
                L = min(0.2 * h, 30.0 if h >= 200 else 22.0)
                if prev is not None:
                    L = min(L, x - prev[0] - 6)
                if L < 6:
                    L = 0.0
                room_right = (after[0] - x - 6) if after is not None else 18.0
                room_right = max(4.0, room_right)
                seg = face_up(x, y, nxt[1], L, tag, room_right)
                if L == 0.0:
                    seg = seg[0:1] + seg[1:]
                out.extend(seg)
                i += 2
                # the top point of the original run continues from (x, nxt[1]): the shoulder ended at x + sw, so the next original point (after) follows
                continue
            else:  # a drop: y is the top, nxt the foot
                L = min(0.16 * h, 24.0)
                if after is not None:
                    L = min(L, after[0] - x - 8)
                L = max(0.0, L)
                seg = face_down(x, y, nxt[1], L, tag, 16)
                if prev is not None and out:
                    # the shoulder starts 16 px before x: keep it after the previous point
                    if seg[0][0] <= prev[0] + 1:
                        seg = [(max(sx, prev[0] + 2 + k), sy) for k, (sx, sy) in enumerate(seg)]
                out.extend(seg)
                i += 2
                continue
        out.append((x, y))
        i += 1
    out = _mono(out)
    out = swells(out, ks, seed)
    out = lips(out, room_w)
    return _mono(out)


def _soft(x, ks, ramp):
    """0 inside a keepout, rising to 1 over `ramp` px outside it."""
    f = 1.0
    for a, b in ks:
        d = 0.0 if a <= x <= b else min(abs(x - a), abs(x - b))
        f = min(f, d / ramp)
    return max(0.0, min(1.0, f))


def swells(pts, ks, seed):
    """Maximal level runs >= 160 px (across the original points: a lantern and a pole inside one run do not cut it): vertices every ~36 px with y raised/dipped by a smooth bump that
    fades to 0 at the run's ends and inside every keepout (a ramp of 64-72 px, so slopes stay <= ~15 degrees); a long run (>= 420) gets 10-24 px hills."""
    res = []
    i = 0
    n = len(pts)
    while i < n:
        j = i
        while j + 1 < n and pts[j + 1][1] == pts[i][1] and pts[j + 1][0] > pts[j][0]:
            j += 1
        x0, x1, y0 = pts[i][0], pts[j][0], pts[i][1]
        if x1 - x0 >= 160:
            span = x1 - x0
            big = span >= 420
            A = (10.0 + 14.0 * _hf(seed, x0, 'A')) if big else (5.0 + 7.0 * _hf(seed, x0, 'A'))
            wl = (260.0 + 160.0 * _hf(seed, x0, 'w')) if big else (150.0 + 110.0 * _hf(seed, x0, 'w'))
            ph = 6.283 * _hf(seed, x0, 'p')
            ramp = 70.0 if big else 56.0
            xs = sorted(set([q[0] for q in pts[i:j + 1]] + list(range(x0 + 36, x1 - 20, 36))))
            for x in xs:
                if x == x0 or x == x1:
                    res.append((x, y0))
                    continue
                fade = max(0.0, min(1.0, (x - x0) / ramp, (x1 - x) / ramp)) * _soft(x, ks, ramp)
                bump = A * 0.5 * (1.0 + math.sin(6.283 * (x - x0) / wl + ph))
                res.append((x, y0 - int(round(bump * fade * fade))))
        else:
            res.extend(pts[i:j + 1])
        i = j + 1
    dedup = [res[0]]
    for p in res[1:]:
        if p[0] > dedup[-1][0] or (p[0] == dedup[-1][0] and p[1] != dedup[-1][1]):
            dedup.append(p)
    return dedup


def lips(pts, room_w):
    """Both free ends of a polyline (the lips of a pit, the end of an island) get a rounded shoulder (not at the room's own edges)."""
    if len(pts) < 2:
        return pts
    out = list(pts)
    x, y = out[0]
    if x > 4 and out[1][0] - x > 24 and out[1][1] == y:
        out[0:1] = [(x, y + 9), (x + 3, y + 4), (x + 9, y + 1), (x + 18, y)]
    x, y = out[-1]
    if x < room_w - 4 and x - out[-2][0] > 24 and out[-2][1] == y:
        out[-1:] = [(x - 18, y), (x - 9, y + 1), (x - 3, y + 4), (x, y + 9)]
    return out


# ---- Run 39 W (docs/goal38/WORLD_RULES.md R9): tall faces are never one wall. GG: "too square ... just going up vertically and horizontally".
# A face taller than 48 px is cut into tiers (<= 44 px each) joined by short shelves (5-14 px, sloped 0-3 px): a tread (outward) or a soffit (inward, an overhang). The polyline may go back in x ONLY
# inside the bounds given (never across a 640 px chunk cut), so a face is a function of y: it can not cross itself. The free ends of a polyline (a pit's walls, a slab's end) get the same tiered
# face down to the base through `caps` (the writer closes the chunk polygon with them), undercut so the lip overhangs.
CH = 640
RUN = 44.0


def _zig(x0, y0, y1, tag, lo, hi, end_x=None, p_in=0.5, inward=-1.0):
    """A tiered face from (x0, y0) to y1 (y monotone, up or down); x stays in [lo, hi]; ends exactly at (end_x, y1) when end_x is given. `inward` = the sign of x that is 'into the rock'
    (used with p_in, the chance a step goes in). Every tier face leans (never an axis-aligned wall), every step between two tiers is a sloped shelf (3-9 px down, 5-15 px across): an angular
    rock face, not a stack of rectangles (the first cut read as Lego). Returns the points after the first."""
    sgn = 1.0 if y1 > y0 else -1.0
    x, y = float(x0), float(y0)
    pts = []
    k = 0
    while abs(y1 - y) > 0.5 and k < 400:
        rem = abs(y1 - y)
        r1, r2, r3, r4, r5, r6 = (_hf(tag, k, c) for c in 'abcdef')
        e = 0.0 if rem <= 16.0 else float(int(round(3.0 + 6.0 * r2)))
        face = rem - e
        dy = min(face, 16.0 + 30.0 * r1)
        if face - dy < 16.0:
            dy = face if face <= RUN else face - 16.0
        # the tier face leans 8-30 percent of its height, toward the middle of the room it has (or the way r6 says)
        lean = dy * (0.08 + 0.22 * r4)
        sl = inward if r6 < 0.5 else -inward
        nx = x + sl * lean
        if nx > hi or nx < lo:
            nx = x - sl * lean
        nx = min(hi, max(lo, nx))
        y += sgn * dy
        pts.append((nx, y))
        x = nx
        if abs(y1 - y) < 0.5 and e == 0.0:
            break
        w = 5.0 + 10.0 * r5
        s = inward if r3 < p_in else -inward
        nx = x + s * w
        if nx > hi or nx < lo:  # no room that way: the other way, with what room there is
            nx = x - s * w
            if nx > hi or nx < lo:
                nx = min(hi, max(lo, x + s * w))
        if abs(nx - x) < 4.5:  # a step under 4.5 px does not break the run: take it on whichever side has the room (or none)
            nx = x + 4.5 if (x + 4.5) <= hi else (x - 4.5 if (x - 4.5) >= lo else x)
        y += sgn * e
        pts.append((nx, y))
        x = nx
        k += 1
    if end_x is not None:
        if pts and abs(pts[-1][1] - y1) < 0.5:
            pts[-1] = (end_x, y1)
        else:
            pts.append((end_x, y1))
    return pts


def _chunk_room(x):
    """(left room, right room) to the 640 px chunk cuts around world x (a face never crosses one)."""
    b0 = (int(x) // CH) * CH
    return x - b0 - 3, b0 + CH - x - 3


def _steep_runs(pts):
    """[(i, j)] index ranges of consecutive steep edges (|dy| >= 1.5 |dx|) whose rise is over 40 px."""
    runs = []
    i, n = 0, len(pts)
    while i < n - 1:
        if abs(pts[i + 1][1] - pts[i][1]) >= 1.5 * abs(pts[i + 1][0] - pts[i][0]) and abs(pts[i + 1][1] - pts[i][1]) > 0.5:
            j = i
            while j + 1 < n and abs(pts[j + 1][1] - pts[j][1]) >= 1.5 * abs(pts[j + 1][0] - pts[j][0]) and abs(pts[j + 1][1] - pts[j][1]) > 0.5 and (pts[j + 1][1] - pts[j][1]) * (pts[i + 1][1] - pts[i][1]) > 0:
                j += 1
            if abs(pts[j][1] - pts[i][1]) > 40.0:
                runs.append((i, j))
            i = j
        else:
            i += 1
    return runs


def _cuts_ok(seq):
    """A face may cross a 640 px chunk cut at most once (and only once if its two ends are on different sides): a face that goes back across it makes the clipped chunk polygon fold over itself.
    No point sits exactly on a cut."""
    xs = [p[0] for p in seq]
    lo, hi = min(xs), max(xs)
    b = (int(lo) // CH) * CH
    while b <= hi + 1:
        if lo - 1 <= b <= hi + 1:
            if any(abs(x - b) < 1.5 for x in xs):
                return False
            side = [x > b for x in xs]
            flips = sum(1 for k in range(len(side) - 1) if side[k] != side[k + 1])
            if flips != (1 if side[0] != side[-1] else 0):
                return False
        b += CH
    return True


def _retry(make, tag, P0):
    """The first of up to 60 variants of a face whose cuts are clean; if none is, the face is left as the profile pass drew it (`None`) and the test names it."""
    for n in range(60):
        z = make('%s_v%d' % (tag, n))
        if _cuts_ok([P0] + list(z)):
            return z
    return None


def retier(pts, seed):
    """Replace every steep run over 40 px of a shaped polyline by a tiered face (rises lean and step in, drops are undercut), keeping its two end points' y and (nearly) x."""
    out = []
    runs = _steep_runs(pts)
    i = 0
    n = len(pts)
    ri = 0
    while i < n:
        if ri < len(runs) and runs[ri][0] == i:
            a, b = runs[ri]
            P0, P1 = pts[a], pts[b]
            tag = '%s_r39_%d_%d' % (seed, P0[0], P0[1])
            h = abs(P1[1] - P0[1])
            rise = P1[1] < P0[1]
            lc, rc = _chunk_room(P0[0])
            lc1, rc1 = _chunk_room(P1[0])
            if rise:  # solid on the right: the foot flare, then leans and treads to the top; a tall one may lean out 8 px over its foot
                lo = min(P0[0] - 4.0, P1[0] - (8.0 if h >= 100 else 0.0))
                hi = P1[0] + 12.0
                lo = max(lo, P0[0] - lc + 0.0, P1[0] - lc1)
                hi = min(hi, P1[0] + rc1)
                lo = min(lo, P0[0], P1[0])
                hi = max(hi, P1[0], P0[0])
                z = _retry(lambda t: _zig(P0[0], P0[1], P1[1], t, lo, hi, end_x=P1[0], p_in=0.62, inward=1.0), tag, P0)
            else:  # a drop, solid on the left: undercut by up to 18 px under the lip, never past x + 12 into the landing
                lo = max(P0[0] - 18.0, P0[0] - lc)
                hi = min(P0[0] + 12.0, P0[0] + rc)
                end_x = min(max(P1[0], lo), hi)
                lo = min(lo, end_x)
                hi = max(hi, end_x)
                z = _retry(lambda t: _zig(P0[0], P0[1], P1[1], t, lo, hi, end_x=end_x, p_in=0.6, inward=-1.0), tag, P0)
            if z is None:  # no clean variant: keep the profile pass's own run
                out.extend(pts[a:b + 1])
            else:
                out.append(P0)
                out.extend((int(round(x)), int(round(y))) for x, y in z)
            i = b + 1
            ri += 1
            continue
        out.append(pts[i])
        i += 1
    return out


def make_cap(pl, side, base, seed, room_w):
    """The face of a free end down to `base`: [(x, y), ...] from the lip (the polyline's end point, excluded) to (x, base). side 'r' = right end (solid on the left), 'l' = left end.
    Undercut up to 46 px (never across a chunk cut, never more than a third of the island), bulging at most 3 px; None where there is no free end (the room's own edge)."""
    if len(pl) < 2:
        return None
    if side == 'r':
        x, y = pl[-1]
        if x >= room_w - 4:
            return None
        width = x - pl[0][0]
        rl, rr = _chunk_room(x)
        lo = x - min(46.0, rl, 0.34 * width)
        hi = x + min(3.0, rr)
        z = _zig(x, y, base, '%s_cr_%d_%d' % (seed, x, y), lo, hi, end_x=None, p_in=0.64, inward=-1.0)
    else:
        x, y = pl[0]
        if x <= 4:
            return None
        width = pl[-1][0] - x
        rl, rr = _chunk_room(x)
        lo = x - min(3.0, rl)
        hi = x + min(46.0, rr, 0.34 * width)
        z = _zig(x, y, base, '%s_cl_%d_%d' % (seed, x, y), lo, hi, end_x=None, p_in=0.64, inward=1.0)
    return [(int(round(px)), int(round(py))) for px, py in z]


def flare_cap(pl, side, base, seed, floor_y, out):
    """Run 41 A (the S5 wedge): the face of a short block between two deep pits that only ever steps OUTWARD going down (a talus-like buttress: no lip, no overhang, so no notch where a
    ramp used to meet an undercut tier). From the polyline's end point (x, y) the face runs down to `base` in tiers 18-40 px tall that lean 8-22 percent and meet in sloped treads 4-9 px across /
    3-6 px down, never inward; scaled so the face has moved `out` px outward at the floor line `floor_y` (the floors cover everything below it). Same vocabulary as _zig (R9: no run over 48 px is vertical)."""
    sgn = 1.0 if side == 'r' else -1.0
    x0, y0 = pl[-1] if side == 'r' else pl[0]
    tiers = []
    raw = []
    yy = float(y0)
    k = 0
    while base - yy > 1.0 and k < 80:
        sd = 3.0 + 3.0 * _hf(seed + 'fd', k, 'a')
        h = min(base - yy, 18.0 + 22.0 * _hf(seed + 'fh', k, 'a'))
        last = base - yy - h - sd < 14.0
        if last:
            h = base - yy
        tiers.append(h)
        raw.append((h * (0.08 + 0.14 * _hf(seed + 'fl', k, 'a')), 0.0 if last else 4.0 + 5.0 * _hf(seed + 'ft', k, 'a'), 0.0 if last else sd))
        yy += h + (0.0 if last else sd)
        k += 1
        if last:
            break
    # the offset at the floor line (first tier end at or below it)
    off, y = 0.0, float(y0)
    at_floor = None
    for i, h in enumerate(tiers):
        off += raw[i][0]
        y += h
        if at_floor is None and y >= floor_y - 0.5:
            at_floor = off
            break
        off += raw[i][1]
        y += raw[i][2]
        if at_floor is None and y >= floor_y - 0.5:
            at_floor = off
            break
    sc = out / max(at_floor or off, 1.0)
    pts = []
    x, y = float(x0), float(y0)
    for i, h in enumerate(tiers):
        lean, tread, sd = raw[i]
        x += sgn * lean * sc
        y += h
        pts.append((x, y))
        if tread > 0.0:
            x += sgn * tread * sc
            y += sd
            pts.append((x, y))
    pts[-1] = (pts[-1][0], float(base))
    return [(int(round(px)), int(round(py))) for px, py in pts]


def under_cap(pl, base, seed, drop_y, inward, side='r'):
    """Run 41 A (E's cub ledge): the right-end face of a rock ledge over a pit. From the lip (the polyline's last point) to `drop_y` the face only ever steps INWARD going down (every shelf is a
    soffit: an overhang the cub can not stand on or land on; tiers 18-40 px, each leaning back 8-16 percent), `inward` px in all; below `drop_y` the ordinary tiered face (_zig) to the base."""
    x, y = pl[-1] if side == 'r' else pl[0]
    x, y = float(x), float(y)
    sg = -1.0 if side == 'r' else 1.0  # the way INTO the rock: left of a right end, right of a left end
    tiers = []
    raw = []
    tot = 0.0
    yy = y
    k = 0
    while drop_y - yy > 1.0 and k < 30:
        sh_y = 2.0
        h = min(drop_y - yy, 24.0 + 16.0 * _hf(seed + 'uh', k, 'a'))
        last = drop_y - yy - h - sh_y < 16.0
        if last:
            h = drop_y - yy
        tiers.append(h)
        lean = h * (0.08 + 0.08 * _hf(seed + 'ul', k, 'a'))
        sh = 0.0 if last else 3.0 + 3.0 * _hf(seed + 'us', k, 'a')
        raw.append((lean, sh, 0.0 if last else sh_y))
        tot += lean + sh
        yy += h + (0.0 if last else sh_y)
        k += 1
        if last:
            break
    sc = inward / max(tot, 1.0)
    pts = []
    for i, h in enumerate(tiers):
        lean, sh, sy = raw[i]
        x += sg * lean * sc
        y += h
        pts.append((x, y))
        if sh > 0.0:
            x += sg * sh * sc
            y += sy
            pts.append((x, y))
    if pts:
        pts[-1] = (pts[-1][0], float(drop_y))
    lo, hi = (x - 30.0, x + 3.0) if side == 'r' else (x - 3.0, x + 30.0)
    rest = _zig(x, float(drop_y), base, seed + '_ur', lo, hi, end_x=None, p_in=0.64, inward=sg)
    return [(int(round(px)), int(round(py))) for px, py in pts + list(rest)]


def shape_piece(piece):
    """A deep copy of `piece` with shaped ground (collision and paint read this)."""
    q = copy.deepcopy(piece)
    ks = keepouts(piece)
    q.ground = [retier(process(pl, ks, piece.w, '%s%d' % (piece.pid, k)), '%s%d' % (piece.pid, k)) for k, pl in enumerate(piece.ground)]
    q.caps = [{'l': make_cap(pl, 'l', piece.base, '%s%d' % (piece.pid, k), piece.w), 'r': make_cap(pl, 'r', piece.base, '%s%d' % (piece.pid, k), piece.w)} for k, pl in enumerate(q.ground)]
    for (fx0, fx1, floor_y, out) in getattr(piece, 'flare', []):  # Run 41 A: the block's two faces flare outward to the pit floors (see flare_cap)
        for k, pl in enumerate(q.ground):
            if abs(pl[0][0] - fx0) <= 8 and abs(pl[-1][0] - fx1) <= 8:
                q.caps[k] = {'l': flare_cap(pl, 'l', piece.base, '%s%d' % (piece.pid, k), floor_y, out), 'r': flare_cap(pl, 'r', piece.base, '%s%d' % (piece.pid, k), floor_y, out)}
    for ent in getattr(piece, 'under', []):  # Run 41 A: a ledge's end face is all soffits down to drop_y (see under_cap); (x_end, drop_y, inward[, 'l'|'r'])
        ux, drop_y, inward = ent[0], ent[1], ent[2]
        sd = ent[3] if len(ent) > 3 else 'r'
        for k, pl in enumerate(q.ground):
            if abs((pl[-1][0] if sd == 'r' else pl[0][0]) - ux) <= 8:
                q.caps[k][sd] = under_cap(pl, piece.base, '%s%d' % (piece.pid, k), drop_y, inward, sd)
    return q
