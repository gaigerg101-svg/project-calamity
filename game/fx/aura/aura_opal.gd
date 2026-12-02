class_name AuraOpal
extends RefCounted
## Run 15 lane C (GG, 11 Nov after Run 14: "the aura is not the colour I wanted": white-silver with an opalescent, iridescent hint, a soft sheen like
## an opal or the edge of a soap bubble; not a rainbow, not grey smoke, not lavender, never flashing, no hue cycle, no chromatic split).
## The OPAL aura HUGS his silhouette a few px wide (a near-white core ring, a white-silver ring, a dithered silver outer ring that carries the
## sheen), never rises off his head (above his head it is one ring thin), trails wisps behind him when he moves (the follow GG likes), stays calm at
## rest and streams on a dash. The sheen: four pale tints (pink, gold, mint, sky) on the OUTER ring only, in bands that drift slowly round him
## (a full turn takes about 40 s); how far the outer ring leans toward them is the SHEEN strength (F2 FX > AURA SHEEN 1-4, default 2).
## Drawn by Aura (z behind both body layers), whole pixels, opaque colours, thinning by ordered dither only (alpha 0/255).

const PAD: int = 7
const MAXD: int = 6  ## the distance field reaches this far (px) outside him
const WHITE_CORE: Color = Color("f4f4f1")  ## near-white, a hair warm so it never reads blue
const SILVER_HI: Color = Color("e2e3e4")
const SILVER: Color = Color("c9cacc")  ## silver mids: light and neutral (no grey cast, no lavender)
const SHEEN: Array[Color] = [Color("ffb8d2"), Color("ffe9b0"), Color("aef0d2"), Color("b2dcff")]  ## pale pink, gold, mint, sky
const CONTOUR: Color = Color("8f8f93")  ## Run 15 C session 3: a darker neutral silver, the outer pixel on a pale ground (the wasteland) so the white still reads
const STRENGTHS: Array[float] = [0.3, 0.5, 0.7, 0.9]  ## SHEEN 1..4: how far the rim leans from white-silver toward the tint (lead pass 3: 1-2 were invisible)
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const DRIFT: float = 0.0026  ## rad per tick the sheen bands turn round him (about 40 s a turn): a drift, never a cycle you can see
const MAX_WISPS: int = 40
const SHIN_PX: float = 16.0  ## the lowest 16 px of him (shins, boots): no aura
const FAST: float = 330.0

static var _field_cache: Dictionary = {}  ## "<frames id>|<anim>|<frame>" -> PackedInt32Array: x | y << 8 | d10 << 16 | above << 28
static var field_builds: int = 0  ## tests

var sheen: int = 2  ## 1..4
var contour: bool = false  ## a pale ground: the outermost pixel is CONTOUR, the sheen moves one pixel in
var t: int = 0
var drawn_px: int = 0  ## tests
var tinted_px: int = 0  ## tests: pixels that carry a sheen tint
var above_px: int = 0  ## tests: aura pixels above the top of his head
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _feet: Vector2 = Vector2.ZERO
var _face: int = 1
var _hv: Vector2 = Vector2.ZERO
var _speed: float = 0.0
var _dash: bool = false
var _stream: float = 0.0  ## 0 at rest .. 1 on a dash (eased, so a stop settles over a few ticks)
var _band: Dictionary = {}  ## Vector2i world px -> min distance (tenths of a px) and the above flag
var _top: float = -44.0
var _center: Vector2 = Vector2.ZERO
var _back: PackedVector2Array = PackedVector2Array()  ## outer-ring points on his trailing side (wisp roots)
var _built: bool = false
var _last: Dictionary = {}
var _wp: PackedVector2Array = PackedVector2Array()
var _wv: PackedVector2Array = PackedVector2Array()
var _wage: PackedInt32Array = PackedInt32Array()
var _wlife: PackedInt32Array = PackedInt32Array()
var _wr: PackedFloat32Array = PackedFloat32Array()
var _won: PackedByteArray = PackedByteArray()


func _init() -> void:
	_rng.seed = 1515
	_wp.resize(MAX_WISPS)
	_wv.resize(MAX_WISPS)
	_wage.resize(MAX_WISPS)
	_wlife.resize(MAX_WISPS)
	_wr.resize(MAX_WISPS)
	_won.resize(MAX_WISPS)


func clear() -> void:
	_won.fill(0)
	_band.clear()
	_back.clear()


func wisps() -> int:
	return _won.count(1)


# ---------------------------------------------------------------- the distance field round one drawing (cached per drawing)
static func field_of(s: AnimatedSprite2D) -> PackedInt32Array:
	var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
	if _field_cache.has(key):
		return _field_cache[key] as PackedInt32Array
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
		var w: int = r.size.x + PAD * 2
		var h: int = r.size.y + PAD * 2
		var big: int = 1 << 20
		var dist: PackedInt32Array = PackedInt32Array()
		dist.resize(w * h)
		dist.fill(big)
		var coltop: PackedInt32Array = PackedInt32Array()
		coltop.resize(w)
		coltop.fill(big)
		for y: int in r.size.y:
			var row: int = ((r.position.y + y) * iw + r.position.x) * 4 + 3
			for x: int in r.size.x:
				if data[row + x * 4] > 127:
					dist[(y + PAD) * w + x + PAD] = 0
					if coltop[x + PAD] == big:
						coltop[x + PAD] = y + PAD
		# chamfer 10 / 14 (two passes): distances in tenths of a pixel
		for y2: int in h:
			for x2: int in w:
				var i: int = y2 * w + x2
				var d: int = dist[i]
				if d == 0:
					continue
				if x2 > 0:
					d = mini(d, dist[i - 1] + 10)
				if y2 > 0:
					d = mini(d, dist[i - w] + 10)
					if x2 > 0:
						d = mini(d, dist[i - w - 1] + 14)
					if x2 < w - 1:
						d = mini(d, dist[i - w + 1] + 14)
				dist[i] = d
		for y3: int in range(h - 1, -1, -1):
			for x3: int in range(w - 1, -1, -1):
				var j: int = y3 * w + x3
				var e: int = dist[j]
				if e == 0:
					continue
				if x3 < w - 1:
					e = mini(e, dist[j + 1] + 10)
				if y3 < h - 1:
					e = mini(e, dist[j + w] + 10)
					if x3 < w - 1:
						e = mini(e, dist[j + w + 1] + 14)
					if x3 > 0:
						e = mini(e, dist[j + w - 1] + 14)
				dist[j] = e
		var top_all: int = big
		for c: int in coltop:
			top_all = mini(top_all, c)
		for y4: int in h:
			for x4: int in w:
				var dd: int = dist[y4 * w + x4]
				if dd == 0 or dd > MAXD * 10:
					continue
				var above: int = 1 if (y4 < coltop[x4] and y4 < top_all + 3) else 0  # over his head (not beside his shoulders)
				out.append(x4 | (y4 << 8) | (dd << 16) | (above << 28))
	if _field_cache.size() > 500:
		_field_cache.clear()
	_field_cache[key] = out
	field_builds += 1
	return out


# ---------------------------------------------------------------- each tick
func step(a: Aura, hv: Vector2, face: int, _delta: float) -> void:
	t += 1
	_hv = hv
	_face = face
	_speed = hv.length()
	_feet = a.hero.global_position
	_dash = a.hero.get(&"state") == &"dash"
	var want: float = 1.0 if (_dash or _speed > FAST) else clampf((_speed - 40.0) / 260.0, 0.0, 0.6)
	_stream = lerpf(_stream, want, 0.35 if want > _stream else 0.08)
	_built = false
	_band.clear()
	var top: float = 0.0
	var n: int = 0
	var sum: Vector2 = Vector2.ZERO
	for s: AnimatedSprite2D in a._layers():
		var tex: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame)
		if tex == null:
			continue
		var key: String = "%d|%s|%d" % [s.sprite_frames.get_instance_id(), String(s.animation), s.frame]
		var id: int = s.get_instance_id()
		var f: PackedInt32Array
		if _field_cache.has(key) or not _built or not _last.has(id):
			_built = _built or not _field_cache.has(key)  # at most one new drawing a tick: no hitch
			f = field_of(s)
			_last[id] = f
		else:
			f = _last[id] as PackedInt32Array
		var sz: Vector2 = tex.get_size()
		var tl: Vector2 = (s.global_position + s.offset - (sz * 0.5 if s.centered else Vector2.ZERO)).round() - Vector2(PAD, PAD)
		var w: int = int(sz.x) + PAD * 2
		for c: int in f:
			var ix: int = c & 255
			var iy: int = (c >> 8) & 255
			var d: int = (c >> 16) & 4095
			var ab: int = (c >> 28) & 1
			var wx: int = int(tl.x) + (w - 1 - ix if s.flip_h else ix)
			var wy: int = int(tl.y) + iy
			var k: Vector2i = Vector2i(wx, wy)
			var prev: int = int(_band.get(k, 4095))
			var pd: int = prev & 4095
			if d < pd:
				_band[k] = d | (ab << 12)
			elif d == pd and ab == 0:
				_band[k] = prev & 4095
			if d <= 12:
				top = minf(top, float(wy) - _feet.y)
				sum += Vector2(wx, wy)
				n += 1
	_top = top if top < -8.0 else -44.0
	_center = sum / float(n) if n > 0 else _feet + Vector2(0.0, -22.0)
	# the wisps: calm at rest (one small one now and then off his back), a few on a run, a stream on a dash
	_back.clear()
	var trail: Vector2 = Vector2(-signf(hv.x) if absf(hv.x) > 20.0 else -float(face), 0.0)
	for k2: Vector2i in _band:
		var v: int = int(_band[k2])
		if (v & 4095) >= 20 and (v & 4095) <= 30 and ((v >> 12) & 1) == 0:
			var rel: Vector2 = Vector2(k2) - _center
			if rel.x * trail.x > 2.0:
				_back.append(Vector2(k2))
	var every: int = 90
	if _stream > 0.85:
		every = 1
	elif _stream > 0.05:
		every = 5
	if t % every == 0 and _back.size() > 0:
		_spawn(_back[_rng.randi_range(0, _back.size() - 1)], trail)
		if _stream > 0.85:
			_spawn(_back[_rng.randi_range(0, _back.size() - 1)], trail)
	for i: int in MAX_WISPS:
		if _won[i] == 0:
			continue
		_wage[i] += 1
		if _wage[i] >= _wlife[i]:
			_won[i] = 0
			continue
		_wv[i] = _wv[i] * 0.93
		_wp[i] = _wp[i] + _wv[i] / 60.0


## Pass 3 (lead: "wisps should be clumps that peel off behind him, not an even speckle"): one spawn is a CLUMP of 2-3 overlapping solid blobs that
## share one drift, so it reads as a piece of the aura tearing away, then shrinks away (no speckle).
func _spawn(at: Vector2, trail: Vector2) -> void:
	var fast: bool = _stream > 0.85
	var life: int = _rng.randi_range(22, 32) if fast else (_rng.randi_range(18, 26) if _stream > 0.05 else _rng.randi_range(40, 56))
	var vel: Vector2
	if _stream > 0.05:  # left behind: it keeps a little of his speed, so it hangs back off him like a trail (never ahead, never up like smoke)
		vel = _hv * 0.55 + Vector2(trail.x * _rng.randf_range(8.0, 20.0), _rng.randf_range(-5.0, 3.0))
	else:  # at rest: peels back slowly and barely rises
		vel = Vector2(trail.x * _rng.randf_range(5.0, 8.0), -_rng.randf_range(1.0, 3.0))
	var n: int = 3 if fast else 2
	for j: int in n:
		var i: int = _won.find(0)
		if i < 0:
			return
		_won[i] = 1
		_wage[i] = j * 2  # the clump's tail blobs are a touch older: it tapers
		_wlife[i] = life
		_wr[i] = (_rng.randf_range(2.4, 3.4) if fast else _rng.randf_range(1.9, 2.6)) * (1.0 - 0.18 * float(j))
		_wp[i] = at + Vector2(trail.x * float(j) * 2.2, _rng.randf_range(-1.0, 1.0))
		_wv[i] = vel * (1.0 + 0.08 * float(j))


# ---------------------------------------------------------------- drawing
## The sheen tint for a pixel on the outer ring: four pale bands round him that drift slowly. Hard band edges are broken by the ordered dither.
func _tint(p: Vector2i, base: Color, amt: float) -> Color:
	var ang: float = atan2(float(p.y) - _center.y, float(p.x) - _center.x) + float(t) * DRIFT
	var u: float = fposmod(ang / TAU * 4.0, 4.0)  # four bands
	var hi: int = int(u)
	var frac: float = u - float(hi)
	var b: int = BAYER4[(p.y & 3) * 4 + (p.x & 3)]
	if frac > 0.7 and float(b) / 16.0 < (frac - 0.7) / 0.3:  # the band's last 30 % dithers into the next tint
		hi = (hi + 1) % 4
	return base.lerp(SHEEN[hi], amt)


func draw(a: Aura) -> void:
	drawn_px = 0
	tinted_px = 0
	above_px = 0
	var amt: float = STRENGTHS[clampi(sheen, 1, 4) - 1]
	var trail_x: float = -signf(_hv.x) if absf(_hv.x) > 20.0 else -float(_face)
	var breath: float = sin(float(t) * 0.035) * 0.2  # calm: the edge breathes by a fifth of a pixel
	var ft: float = float(t)
	var foot_y: int = int(_feet.y)
	# Pass 3 (lead at 3x: "a dithered white outline with sparkle noise"): the hug is SOLID now, a calm 1-3 px near-white band whose width swells and
	# thins in slow lumps (more on his back and shoulders, thin at his front and shins). No ordered dither inside it: its outermost pixel layer carries
	# the opal sheen instead, so the edge reads as a soft tinted rim. Dither is kept only for the far tail of a dash stream.
	for k: Vector2i in _band:
		if k.y > foot_y:
			continue  # nothing under his soles: no glowing line on the floor
		var v: int = int(_band[k])
		var d: float = float(v & 4095) / 10.0
		var above: bool = ((v >> 12) & 1) == 1
		var rel: Vector2 = Vector2(k) - _center
		var behind: float = clampf(rel.x * trail_x / 10.0, 0.0, 1.0)  # 0 in front of him .. 1 well behind
		var front: float = clampf(-rel.x * trail_x / 8.0, 0.0, 1.0)
		var lump: float = sin(float(k.x) * 0.37 + float(k.y) * 0.19 + ft * 0.018) * sin(float(k.y) * 0.23 - ft * 0.013 + 1.3)
		var low: float = clampf((float(k.y) - (_feet.y - 10.0)) / 10.0, 0.0, 1.0)  # his shins and feet: thinner
		# Build 2 critic (in game at 1x: "still a white dithered rim all round him"): nothing at all at his front or his shins. The hug lives on his
		# back, shoulders and the back of his head only; the wisps still trail.
		var u: float = rel.x * trail_x  # px behind his centre line (negative: in front of it)
		if u < -2.0 or float(k.y) > _feet.y - SHIN_PX:
			continue
		# Build 1 critic (at 1x: "an even white outline"): it thins out and breaks into patches at his front and his shins, and stays fuller on his
		# back and shoulders. Only his back keeps an unbroken pixel.
		var reach: float = 1.8 + breath + 1.1 * lump + 0.9 * behind - 1.2 * front - 1.3 * low + _stream * behind * 3.4
		if behind > 0.3:
			reach = maxf(reach, 1.0)
		if above:
			reach = minf(reach, 1.2)  # never rises off his head like smoke
		if u < 2.0:  # session 6 (lead: "a hard end at his centre line when he stands still"): it tapers to nothing over 4 px round the line
			reach = minf(reach, 0.35 * (u + 2.0))
		if d > reach + 0.45:
			continue
		var col: Color
		if d > 3.6:  # only a dash's stream tail thins, by a checker
			if (k.x + k.y) % 2 == 0:
				continue
		if contour and d > reach - 0.55:  # a pale ground: a darker silver line outside the white, so it reads
			col = CONTOUR
		elif d > reach - (1.55 if contour else 0.55) and (d > 1.0 or not contour):  # the opal rim (one pixel in when there is a contour)
			col = _tint(k, SILVER_HI, amt)
			tinted_px += 1
		elif d <= 1.0:
			col = WHITE_CORE
		else:
			col = SILVER_HI if lump > -0.2 else SILVER
		if above:
			above_px += 1
		a.draw_rect(Rect2(k.x, k.y, 1, 1), col)
		drawn_px += 1
	for i: int in MAX_WISPS:  # the wisps: solid clumps that shrink away; an opal rim on their outside
		if _won[i] == 0:
			continue
		var q: float = float(_wage[i]) / float(_wlife[i])
		var r: float = _wr[i] * (1.0 - 0.7 * smoothstep(0.3, 1.0, q))
		if r < 0.7:
			continue
		var c0: Vector2 = _wp[i].round()
		var nr: int = int(ceilf(r))
		for dy: int in range(-nr, nr + 1):
			for dx: int in range(-nr, nr + 1):
				var e: float = (float(dx * dx) + float(dy * dy) * 1.5) / (r * r)
				if e > 1.0:
					continue
				var p: Vector2i = Vector2i(int(c0.x) + dx, int(c0.y) + dy)
				var col2: Color = WHITE_CORE if e < 0.3 else (SILVER_HI if e < 0.62 else (CONTOUR if contour and e > 0.8 else _tint(p, SILVER_HI, amt)))
				a.draw_rect(Rect2(p.x, p.y, 1, 1), col2)
				drawn_px += 1
