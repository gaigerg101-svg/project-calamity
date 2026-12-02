class_name AuraSpecter
extends RefCounted
## Run 14 lane C (GG, 11 Nov: "he likes that it follows him; he doesn't like how it looks. Not engulfing the whole body, and not faint little streaks
## either. White-silvery, like a specter. Not chromatic, not a rainbow, no flashing colours"). The spectral aura is SMOKE WITH VOLUME: rounded puffs
## 3-6 px thick in three values (a near-white core, a silver body, a pale grey ordered-dither fringe) that touch him in places, billow, tear off and
## thin out. Never a line: no outline or rim along his silhouette, no speed lines, no copies of his body, no flame shapes; he is never dimmed.
## Drawn by Aura (z behind both body layers: his body always covers it), in whole pixels, opaque palette colours, thinning by ordered dither only.
##   style 0 PLUME   four wisps off his shoulders, back and head that rise 12-18 px above him, swaying
##   style 1 TALL    three thinner, longer, slower wisps (18-26 px)
##   style 2 DENSE   six short thick wisps: a low crown of smoke
## On a dash he sheds a few larger puffs that hang where he was and dissolve.

const PAD: int = 2
const TONES: Array[Color] = [Color("766c98"), Color("8f8aa0"), Color("b5b4d0"), Color("f8f2e0")]  ## palette lavender, belltower_10, steel, white
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const MAX_PUFFS: int = 44
const MAX_TONGUES: int = 7
## The three plumes: wisps, length range (px), root radius, sway (px), how far down him the roots go (0 = crown, 1 = feet).
const PLUMES: Array[Array] = [
	[4, Vector2(13.0, 19.0), 4.3, 3.0, 0.34],  # 0 PLUME: four wisps, 12-18 px above him
	[3, Vector2(19.0, 27.0), 3.7, 4.2, 0.26],  # 1 TALL: three thinner, longer, slower wisps
	[6, Vector2(10.0, 14.0), 4.5, 2.4, 0.42],  # 2 DENSE: six short thick wisps, a low crown of smoke
]
const FAST: float = 330.0  ## px/s: above the run, so a dash (and a fast fall) sheds the big puffs

static var _band_cache: Dictionary = {}  ## "<frames id>|<anim>|<frame>" -> PackedInt32Array of x | y << 8 (image pixels + PAD): the pixels just outside the drawing
static var band_builds: int = 0  ## tests

var style: int = 0
var t: int = 0
var drawn_px: int = 0  ## smoke pixels drawn last frame (tests)
var touch_share: float = 0.0  ## the share of his outline that smoke touches (tests: 0.2-0.35 is the aim)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _kind: PackedByteArray = PackedByteArray()  ## 0 dead, 1 puff, 2 mote
var _p: PackedVector2Array = PackedVector2Array()
var _off: PackedVector2Array = PackedVector2Array()  ## while it clings: its place in his own frame (x along his facing)
var _v: PackedVector2Array = PackedVector2Array()
var _age: PackedInt32Array = PackedInt32Array()
var _life: PackedInt32Array = PackedInt32Array()
var _hold: PackedInt32Array = PackedInt32Array()  ## ticks it clings to him before it lets go
var _r: PackedFloat32Array = PackedFloat32Array()
var _flat: PackedFloat32Array = PackedFloat32Array()  ## height / width
var _seed: PackedFloat32Array = PackedFloat32Array()
var _tg_on: PackedByteArray = PackedByteArray()
var _tg_off: PackedVector2Array = PackedVector2Array()
var _tg_age: PackedInt32Array = PackedInt32Array()
var _tg_life: PackedInt32Array = PackedInt32Array()
var _tg_len: PackedFloat32Array = PackedFloat32Array()
var _tg_seed: PackedFloat32Array = PackedFloat32Array()
var _tg_lean: PackedVector2Array = PackedVector2Array()  ## where it points now (eased, so it swings round, never snaps)
var _last_band: Dictionary = {}
var _built_this_tick: bool = false
var _layers: Array = []  ## [top-left, flip, width, band] per layer
var _feet: Vector2 = Vector2.ZERO
var _face: int = 1
var _speed: float = 0.0
var _hv: Vector2 = Vector2.ZERO
var _top: float = -44.0  ## the top of the drawing, from his feet (negative)
var _discs: Array[PackedFloat32Array] = []  ## this frame: cx, cy, rx, ry, keep, stage, seed


func _init() -> void:
	_rng.seed = 1411
	_kind.resize(MAX_PUFFS)
	_p.resize(MAX_PUFFS)
	_off.resize(MAX_PUFFS)
	_v.resize(MAX_PUFFS)
	_age.resize(MAX_PUFFS)
	_life.resize(MAX_PUFFS)
	_hold.resize(MAX_PUFFS)
	_r.resize(MAX_PUFFS)
	_flat.resize(MAX_PUFFS)
	_seed.resize(MAX_PUFFS)
	_tg_on.resize(MAX_TONGUES)
	_tg_off.resize(MAX_TONGUES)
	_tg_age.resize(MAX_TONGUES)
	_tg_life.resize(MAX_TONGUES)
	_tg_len.resize(MAX_TONGUES)
	_tg_seed.resize(MAX_TONGUES)
	_tg_lean.resize(MAX_TONGUES)


func clear() -> void:
	_kind.fill(0)
	_tg_on.fill(0)
	_layers.clear()
	_discs.clear()


func puffs() -> int:
	return _kind.count(1)


func motes() -> int:
	return _kind.count(2)


func tongues() -> int:
	return _tg_on.count(1)


# ---------------------------------------------------------------- the pixels just outside a drawing (where smoke may touch him)
static func band_of(s: AnimatedSprite2D) -> PackedInt32Array:
	var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
	if _band_cache.has(key):
		return _band_cache[key] as PackedInt32Array
	var out: PackedInt32Array = PackedInt32Array()
	var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
	var img: Image = HeroWarmup.frame_image(tex)
	if img != null and not img.is_empty():
		if img.get_format() != Image.FORMAT_RGBA8:
			img = img.duplicate() as Image
			img.convert(Image.FORMAT_RGBA8)
		var at: AtlasTexture = tex as AtlasTexture
		var r: Rect2i = Rect2i(at.region) if at != null and at.atlas != null and Vector2(img.get_size()) == at.atlas.get_size() else Rect2i(Vector2i.ZERO, img.get_size())
		var data: PackedByteArray = img.get_data()
		var iw: int = img.get_width()
		for y: int in r.size.y:  # the first and the last opaque pixel of each row: the row's two outside neighbours
			var row: int = ((r.position.y + y) * iw + r.position.x) * 4 + 3
			var first: int = -1
			var last: int = -1
			for x: int in r.size.x:
				if data[row + x * 4] > 127:
					if first < 0:
						first = x
					last = x
			if first >= 0:
				out.append((first - 1 + PAD) | ((y + PAD) << 8))
				out.append((last + 1 + PAD) | ((y + PAD) << 8))
	if _band_cache.size() > 700:
		_band_cache.clear()
	_band_cache[key] = out
	band_builds += 1
	return out


# ---------------------------------------------------------------- each tick
func step(a: Aura, hv: Vector2, face: int, delta: float) -> void:
	t += 1
	_hv = hv
	_face = face
	_speed = hv.length()
	_feet = a.hero.global_position
	_built_this_tick = false
	_layers.clear()
	var top: float = 0.0
	a.edge_count = 0
	for s: AnimatedSprite2D in a._layers():
		var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
		if tex == null:
			continue
		var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
		var id: int = s.get_instance_id()
		var band: PackedInt32Array
		if _band_cache.has(key) or not _built_this_tick or not _last_band.has(id):
			_built_this_tick = _built_this_tick or not _band_cache.has(key)  # at most one new drawing a tick: no hitch
			band = band_of(s)
			_last_band[id] = band
		else:
			band = _last_band[id] as PackedInt32Array
		var sz: Vector2 = tex.get_size()
		var tl: Vector2 = (s.global_position + s.offset - (sz * 0.5 if s.centered else Vector2.ZERO)).round()
		_layers.append([tl, s.flip_h, int(sz.x), band])
		a.edge_count += band.size()
		if band.size() > 0:
			top = minf(top, tl.y + float(((band[0] >> 8) & 255) - PAD) - _feet.y)
	_top = top if top < -8.0 else -44.0
	var moving: bool = _speed > 40.0
	var fast: bool = _speed > FAST or a.hero.get(&"state") == &"dash"  # a dash sheds 3-5 larger puffs along its path
	# Run 14 C, after the critic ("not spectral: popcorn puffs trailing the run, foot dust"): every style is ONE family now, a rising plume. Soft wisps
	# leave his shoulders, back and head and rise above him, swaying, thinning to dither (breath on a cold night). On a run they lean back and shorten;
	# nothing is left along the ground. Only a dash sheds a few puffs, high up, where he was.
	var prm: Array = PLUMES[clampi(style, 0, 2)]
	if tongues() < int(prm[0]) and t % 7 == 0:
		_birth_tongue()
	if fast and t % 2 == 0:
		_shed(_rng.randf_range(3.2, 4.6), 0.85)
	_step_tongues()
	var away: float = -signf(hv.x) if absf(hv.x) > 20.0 else -float(face)
	for i: int in MAX_PUFFS:
		if _kind[i] == 0:
			continue
		_age[i] += 1
		if _age[i] >= _life[i]:
			_kind[i] = 0
			continue
		if _age[i] < _hold[i] and not fast:  # (fast is this function's own flag, set above)
			_off[i] = _off[i] + Vector2(-1.6, -2.2) * delta  # it billows back and up while it clings
			_p[i] = _feet + Vector2(_off[i].x * float(face), _off[i].y)
			if _age[i] == _hold[i] - 1:
				_v[i] = Vector2(away * _rng.randf_range(3.0, 8.0), -_rng.randf_range(9.0, 16.0)) + hv * 0.82  # it leaves him slowly: a plume close behind, not debris along his path
				if moving:
					_life[i] = _hold[i] + _rng.randi_range(18, 25)
			continue
		if _age[i] < _hold[i]:  # a dash tears it off at once
			_hold[i] = 0
			_v[i] = Vector2(away * 4.0, -6.0)
		_v[i] = _v[i] * 0.965
		if _kind[i] == 1 and style != 2:
			_v[i].x += sin(float(_age[i]) * 0.07 + _seed[i]) * 0.45  # the curl
		_p[i] = _p[i] + _v[i] * delta


func _free() -> int:
	return _kind.find(0)


## A point on his back edge (the side away from where he faces), `lo`..`hi` of the way down him (0 = crown, 1 = feet), in his own frame.
func _back_point(lo: float, hi: float) -> Vector2:
	var best: Dictionary = {}  ## y -> the backmost x
	for row: Array in _layers:
		var tl: Vector2 = row[0] as Vector2
		var flip: bool = bool(row[1])
		var w: int = int(row[2])
		for c: int in (row[3] as PackedInt32Array):
			var ix: int = (c & 255) - PAD
			var x: float = tl.x + float(w - 1 - ix if flip else ix) - _feet.x
			var y: float = tl.y + float(((c >> 8) & 255) - PAD) - _feet.y
			var q: float = 1.0 - y / _top
			if q < lo or q > hi:
				continue
			if not best.has(y) or (x < float(best[y])) == (_face > 0):
				best[y] = x
	if best.is_empty():
		return Vector2(-6.0, _top * (1.0 - (lo + hi) * 0.5))
	var ys: Array = best.keys()
	var y2: float = float(ys[_rng.randi_range(0, ys.size() - 1)])
	return Vector2(float(best[y2]) * float(_face), y2)


## A puff that swells where it touches his back, clings for `hold` ticks, then lets go.
func _cling(lo: float, hi: float, r: float, hold: int, flat: float) -> void:
	var i: int = _free()
	if i < 0:
		return
	var at: Vector2 = _back_point(lo, hi)
	_kind[i] = 1
	_age[i] = 0
	_hold[i] = hold
	_life[i] = hold + _rng.randi_range(26, 42)
	_r[i] = r
	_flat[i] = flat
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_off[i] = at + Vector2(-r * 0.45, 0.0)  # its near side overlaps his edge: it touches him, no gap, no line
	_p[i] = _feet + Vector2(_off[i].x * float(_face), _off[i].y)
	_v[i] = Vector2.ZERO


## A dash: a larger puff left hanging where he was.
func _shed(r: float, flat: float) -> void:
	var i: int = _free()
	if i < 0:
		return
	_kind[i] = 1
	_age[i] = 0
	_hold[i] = 0
	_life[i] = _rng.randi_range(28, 36)
	_r[i] = r
	_flat[i] = flat
	_seed[i] = _rng.randf_range(0.0, 100.0)
	var low: bool = style == 2
	_p[i] = _feet + Vector2(-float(_face) * _rng.randf_range(2.0, 8.0), _top * (_rng.randf_range(0.08, 0.34) if low else _rng.randf_range(0.3, 0.8)))
	_v[i] = Vector2(_hv.x * 0.06, -_rng.randf_range(2.0, 7.0))


func _low_puff() -> void:
	var i: int = _free()
	if i < 0:
		return
	var side: float = -float(_face) if _rng.randf() < 0.68 else float(_face)
	if absf(_hv.x) > 20.0:
		side = -signf(_hv.x)
	_kind[i] = 1
	_age[i] = 0
	_hold[i] = 0
	_life[i] = _rng.randi_range(48, 72)
	_r[i] = _rng.randf_range(4.6, 7.2)
	_flat[i] = _rng.randf_range(0.45, 0.6)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	var up: float = _rng.randf()
	_p[i] = _feet + Vector2(side * _rng.randf_range(1.0, 8.0), _top * 0.5 * up * up - 3.0)  # most at his feet, some up to his waist
	_v[i] = Vector2(side * _rng.randf_range(1.5, 5.0), -_rng.randf_range(0.5, 3.0)) + _hv * 0.7
	if absf(_hv.x) > 20.0:
		_life[i] = _rng.randi_range(26, 36)


func _mote() -> void:
	var i: int = _free()
	if i < 0:
		return
	_kind[i] = 2
	_age[i] = 0
	_hold[i] = 0
	_life[i] = _rng.randi_range(64, 96)
	_seed[i] = _rng.randf_range(0.0, 100.0)
	_p[i] = _feet + Vector2(_rng.randf_range(-12.0, 12.0), _top * _rng.randf_range(0.05, 0.4))
	_v[i] = Vector2(_rng.randf_range(-2.0, 2.0), -_rng.randf_range(8.0, 13.0))


# ---- style 1: tongues. Rooted on his back for their whole life; the body of each is a row of overlapping puffs along a slowly waving line.
func _birth_tongue() -> void:
	var i: int = _tg_on.find(0)
	if i < 0:
		return
	_tg_on[i] = 1
	_tg_age[i] = 0
	_tg_life[i] = _rng.randi_range(110, 190)
	var prm: Array = PLUMES[clampi(style, 0, 2)]
	var lr: Vector2 = prm[1] as Vector2
	_tg_len[i] = _rng.randf_range(lr.x, lr.y)
	_tg_seed[i] = _rng.randf_range(0.0, 100.0)
	_tg_off[i] = _back_point(0.0, float(prm[4])) + Vector2(1.0, 0.0)  # head, shoulders, upper back; a pixel inside his edge so it grows out of him
	_tg_lean[i] = Vector2(-float(_face) * 0.22, -0.975)


func _step_tongues() -> void:
	for i: int in MAX_TONGUES:
		if _tg_on[i] == 0:
			continue
		_tg_age[i] += 1
		if _tg_age[i] >= _tg_life[i]:
			_tg_on[i] = 0
			continue
		var want: Vector2 = Vector2(-float(_face) * 0.22, -0.975)  # straight up, a touch behind him
		if _speed > 40.0:  # it leans back as he moves, and against a fall or a jump
			want = (Vector2((-signf(_hv.x) if absf(_hv.x) > 20.0 else -float(_face)) * 0.95, -0.6) - Vector2(0.0, clampf(_hv.y / 400.0, -0.6, 0.6))).normalized()
		_tg_lean[i] = _tg_lean[i].lerp(want, 0.08).normalized()
		if _tg_age[i] % 34 == 33 and _tg_age[i] < _tg_life[i] - 20 and _speed < 40.0:  # its tip tears off and drifts away
			var k: int = _free()
			if k >= 0:
				_kind[k] = 1
				_age[k] = 0
				_hold[k] = 0
				_life[k] = _rng.randi_range(24, 36)
				_r[k] = 2.0
				_flat[k] = 1.0
				_seed[k] = _rng.randf_range(0.0, 100.0)
				_p[k] = _tongue_point(i, _tg_len[i])
				_v[k] = _tg_lean[i] * 9.0


func _tongue_point(i: int, s: float) -> Vector2:
	var root: Vector2 = _feet + Vector2(_tg_off[i].x * float(_face), _tg_off[i].y)
	var dir: Vector2 = _tg_lean[i]
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var u: float = s / _tg_len[i]
	return root + dir * s + perp * sin(s * 0.3 - float(_tg_age[i]) * 0.045 + _tg_seed[i]) * float(PLUMES[clampi(style, 0, 2)][3]) * u


# ---------------------------------------------------------------- drawing
func _disc(c: Vector2, rx: float, ry: float, keep: float, stage: float, seed: float, solid: float = 0.0) -> void:
	_discs.append(PackedFloat32Array([roundf(c.x), roundf(c.y), rx, ry, keep, stage, seed, solid]))


func draw(a: Aura) -> void:
	_discs.clear()
	for i: int in MAX_PUFFS:
		if _kind[i] != 1:
			continue
		var q: float = float(_age[i]) / float(_life[i])
		var swell: float = 0.5 + 0.5 * smoothstep(0.0, 0.22, q)
		var r: float = _r[i] * swell * (1.0 + 0.4 * q) * (1.0 - 0.5 * smoothstep(0.6, 1.0, q))  # it thins by shrinking first, by dither last
		var keep: float = 1.0 - smoothstep(0.72, 1.0, q) * 0.8
		_disc(_p[i], r, r * _flat[i], keep, 2.0 if q < 0.42 else (1.0 if q < 0.72 else 0.0), _seed[i])
	for i2: int in MAX_TONGUES:
		if _tg_on[i2] == 0:
			continue
		var q2: float = float(_tg_age[i2]) / float(_tg_life[i2])
		var run: bool = _speed > 40.0
		var grow: float = smoothstep(0.0, 0.16, q2) * (0.62 if run else 1.0)  # shorter on a run
		var keep2: float = 1.0 - smoothstep(0.82, 1.0, q2)
		var r0: float = float(PLUMES[clampi(style, 0, 2)][2])
		var s: float = 0.0
		var ln: float = _tg_len[i2] * grow
		while s <= ln:
			var u: float = s / maxf(ln, 1.0)
			var r2: float = r0 * (1.0 - 0.62 * u) + 0.25
			_disc(_tongue_point(i2, s), r2, r2, keep2 * (1.0 - 0.4 * u * u), 2.0 if u < 0.45 else (1.0 if u < 0.85 else 0.0), _tg_seed[i2] + s, 1.0 if u < 0.7 else 0.0)
			s += 2.0
	drawn_px = 0
	var heart: Vector2 = _feet + Vector2(0.0, _top * 0.55)
	var core_c: Color = TONES[3].lerp(TONES[2], 0.5)  # silver-white: the palette's white alone reads cream next to grey
	var ph: float = float(t) * 0.035
	for d0: PackedFloat32Array in _discs:  # a 1 px darker underside under every wisp: it separates from a pale ground (the wasteland's fog)
		var n0: int = int(ceilf(d0[2]))
		for dx0: int in range(-n0, n0 + 1):
			var hgt: float = d0[3] * sqrt(maxf(0.0, 1.0 - float(dx0 * dx0) / (d0[2] * d0[2])))
			if hgt >= 1.0 and d0[4] > 0.5:
				a.draw_rect(Rect2(d0[0] + float(dx0), d0[1] + floorf(hgt * 0.9), 1.0, 2.0), TONES[0])
	for pass_i: int in 3:  # every fringe, then every body, then every core: overlapping puffs read as one mass
		for d: PackedFloat32Array in _discs:
			if d[5] < float(pass_i):
				continue
			var cx: float = d[0]
			var cy: float = d[1]
			var rx: float = d[2]
			var ry: float = maxf(d[3], 1.0)
			var keep3: int = int(d[4] * 16.0)
			var sc: float = 1.0 if pass_i == 0 else (0.8 if pass_i == 1 else 0.45)
			if pass_i == 2:  # the core sits on the side that touches him
				var to: Vector2 = (heart - Vector2(cx, cy)).normalized()
				cx = roundf(cx + to.x * rx * 0.3)
				cy = roundf(cy + to.y * ry * 0.3)
				if rx < 2.2:
					continue
			var nx: int = int(ceilf(rx * sc))
			var ny: int = int(ceilf(ry * sc))
			for dy: int in range(-ny, ny + 1):
				for dx: int in range(-nx, nx + 1):
					var ang: float = atan2(float(dy), float(dx))
					var lump: float = 0.9 + 0.07 * sin(ang * 2.0 + d[6] + ph) + 0.05 * sin(ang * 5.0 - d[6] * 1.7)
					var e: float = float(dx * dx) / (rx * rx * sc * sc) + float(dy * dy) / (ry * ry * sc * sc)
					if e > lump * lump:
						continue
					var x: int = int(cx) + dx
					var y: int = int(cy) + dy
					var b: int = BAYER4[(y & 3) * 4 + (x & 3)]
					if b >= keep3:
						continue
					if pass_i == 0 and e > 0.72 and (b & 1) == 1 and d[7] < 0.5:
						continue  # the fringe is always a dither
					a.draw_rect(Rect2(x, y, 1, 1), TONES[1] if pass_i == 0 else (TONES[2] if pass_i == 1 else core_c))
					drawn_px += 1
	for m: int in MAX_PUFFS:  # motes: 2x2, slow, few
		if _kind[m] != 2:
			continue
		var qm: float = float(_age[m]) / float(_life[m])
		var pm: Vector2 = (_p[m] + Vector2(sin(float(_age[m]) * 0.05 + _seed[m]) * 2.0, 0.0)).round()
		if qm > 0.8 and (int(pm.x) + int(pm.y)) % 2 == 0:
			continue
		a.draw_rect(Rect2(pm.x, pm.y, 2.0, 2.0), TONES[3] if qm < 0.35 else (TONES[2] if qm < 0.7 else TONES[1]))
	_measure_touch()


## The share of his outline pixels that lie inside a puff (the aim: 20-35%, mostly his back and shoulders).
func _measure_touch() -> void:
	if t % 6 != 0:
		return
	var n: int = 0
	var hit: int = 0
	for row: Array in _layers:
		var tl: Vector2 = row[0] as Vector2
		var flip: bool = bool(row[1])
		var w: int = int(row[2])
		for c: int in (row[3] as PackedInt32Array):
			var ix: int = (c & 255) - PAD
			var px: float = tl.x + float(w - 1 - ix if flip else ix)
			var py: float = tl.y + float(((c >> 8) & 255) - PAD)
			n += 1
			for d: PackedFloat32Array in _discs:
				var ex: float = (px - d[0]) / d[2]
				var ey: float = (py - d[1]) / maxf(d[3], 1.0)
				if ex * ex + ey * ey <= 0.8 and d[4] > 0.4:
					hit += 1
					break
	touch_share = float(hit) / float(maxi(n, 1))
