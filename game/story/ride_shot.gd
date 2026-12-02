class_name RideShot
extends CinemaShot
## Run 19 lane B: THE RIDE DOWN (GG: "the final thing where the player's on top of the boss ... fully animated and beautiful and very
## cinematic"; his 07_ride_cutscene.png: a pasted, stiff hero on a limp body). A drawn shot (CinemaShot) of five shots, every cut on a beat:
##   0 WIDE      dawn bands, the cloud sea far below; Desire's true form flies level to the right, beating its wings (12 drawings: up -> down
##               -> up, assets/cutscenes/ride/desire_fly.png); he crouches on its shoulders, fists in its hair, his coat tails and hair
##               rippling in the wind (hero_ride_a, 6 drawings); the camera eases across them: they slide from the left third to the right.
##   1 REVERSE   the camera has gone round them: they fly left; it folds its wings (desire_fold, 7) and tips into the dive (desire_dive, 4);
##               he flattens, braced, one arm back (hero_ride_b); the view eases in toward them.
##   2 CLOSE     an instant 2x smash on the two of them, held: the wind streaks rush up past them, the dawn light climbs (their rim light
##               steps violet -> rose -> gold).
##   3 PLUNGE    1x: the cloud sea rushes up to meet them; the near clouds slide up over them.
##   4 CLOUD     inside the cloud: dithered fog bands slide up; they show through its gaps; then the Bottom (EndingShot) takes over.
## Light: their rim and a lean of their colours toward the moment's light (rim_light.gdshader), stepped per shot, never a gradient.
## F2 FINALE > RIDE DOWN (DRAWN) (ON).

const ROW: StringName = &"r19b_ride_drawn"
const DIR: String = "res://assets/cutscenes/ride/"
const CLOUDS: String = "res://art/arenas/fall/clouds/"
const LENGTHS: Array[int] = [130, 130, 160, 110, 96, 44]
const FLY_F: int = 5  ## ticks a wingbeat drawing holds (12 drawings: a beat of 60 ticks)
const HERO_F: int = 4  ## ticks a rippling coat drawing holds
const FOLD_AT: int = 56  ## shot 1: the fold starts
const FOLD_F: int = 5
const DIVE_F: int = 4
## The dawn sky (palette: the yard biome's ramp, night violet to gold), top to horizon.
const SKY: Array[Color] = [Color("17122b"), Color("221a3d"), Color("31244f"), Color("443060"), Color("5b3d6e"), Color("774a78"),
	Color("94587a"), Color("b0687a"), Color("c97f6e"), Color("dc9a64"), Color("e8b66c")]
const RIM: Array[Color] = [Color("9a8cb8"), Color("9a8cb8"), Color("cdb2c0"), Color("f0cf8c"), Color("f6e2ae"), Color("f6e2ae")]  ## per shot
const TINT: Array[Color] = [Color("8173a6"), Color("8173a6"), Color("b0687a"), Color("dc9a64"), Color("e8b66c"), Color("cdb2c0")]
const TINT_K: Array[float] = [0.1, 0.1, 0.12, 0.16, 0.18, 0.1]
const STREAK_HI: Color = Color("e0b8a0")
const STREAK: Color = Color("9a8cb8")
const CLOUD_LIT: Array[Color] = [Color("685b94"), Color("685b94"), Color("8173a6"), Color("94587a"), Color("b0687a"), Color("9a8cb8")]  ## the cloud sea leans to these as the dawn climbs
const NEAR_BODY: Color = Color("774a78")
const INSIDE_BODY: Color = Color("94587a")
const SEA_BODY: Array[Color] = [Color("5b3d6e"), Color("5b3d6e"), Color("685b94")]  ## below the cloud tops (the pieces' own darkest body)
const BAYER4: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _meta: Dictionary = {}

var desire: Sprite2D = null
var rider: Sprite2D = null
var pair: Vector2 = Vector2.ZERO  ## the pair's place on the stage (Desire's cell middle)
var facing: int = 1  ## 1 flying right, -1 left
var d_strip: StringName = &"fly"  ## fly / fold / dive: the drawing set on screen (tests)
var d_i: int = 0
var h_strip: StringName = &"a"
var h_i: int = 0
var dawn: float = 0.0  ## 0 night .. 1 sun: the sky's horizon glow climbs with it
var _fly_x: float = 0.0  ## how far they have flown (the backdrop streams back by it, each layer by its parallax)
const FLY_PX: float = 9.0
const TWO_X_LIFT: float = 110.0  ## px of `rise` the 2x shots add (each layer by its own rise factor: the near sea most)
var sea_y: float = 250.0  ## the cloud sea's top on the screen (rises toward them in the plunge)
var near_y: float = 400.0  ## the near cloud rows' extra offset (they slide up over the pair in the plunge)
var sea: Control = null
var near_sea: Control = null
var near_body: Control = null
var _mat_c: ShaderMaterial = null
var holds: Dictionary = {}  ## tests: drawing key -> the longest run it was held
var _last_key: String = ""
var _run: int = 0
var _tex: Dictionary = {}
var _clouds: Array[Texture2D] = []
var _mat_d: ShaderMaterial = null
var _mat_h: ShaderMaterial = null
var _fold_t: int = -1
## Run 19 B (the lead, B1): the backdrop is a swappable layer set: lane C's painted ride sky + cloud sea (art/arenas/ride/) replaces the
## drawn bands and the cloud-piece sea as soon as its folder has layers (game/story/cinema_backdrop.gd).
const BACKDROP: Array[String] = ["res://art/arenas/ride/dawn", "res://art/arenas/ride"]
var _bd: CinemaBackdrop = null


static func on() -> bool:
	return F2Tunables.get_b(ROW, true)


static func register_f2() -> void:
	F2Tunables.add_toggle("FINALE", ROW, "RIDE DOWN (DRAWN)", "ON (Run 19, GG: the ride must be fully animated and cinematic): when the dive connects, a drawn ride down: it beats its wings, folds them and dives, he crouches on its shoulders with his coat whipping, the camera goes round them, a 2x close, the dawn climbs, they punch into the cloud sea. OFF: Run 18's ride shot in the world", true)


static func meta() -> Dictionary:
	if _meta.is_empty():
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ride.json"))
		_meta = p as Dictionary if p is Dictionary else {}
	return _meta


static var _prepared: RideShot = null


## Build the ride ahead (the Fall's last stage): held, warmed behind the world, hidden.
static func prepare(tree: SceneTree) -> void:
	if is_instance_valid(_prepared) or tree == null:
		return
	_prepared = RideShot.new()
	_prepared.id = &"ride"
	_prepared.held = true
	tree.root.add_child(_prepared)


static func play(tree: SceneTree) -> RideShot:
	if is_instance_valid(_prepared) and _prepared.held:
		var p: RideShot = _prepared
		_prepared = null
		p.skippable = bool(CinemaShot.seen.get(p.id, false))
		p.release()
		return p
	var s: RideShot = RideShot.new()
	s.id = &"ride"
	tree.root.add_child(s)
	return s


func _build() -> void:
	shots = PackedInt32Array(LENGTHS)
	for n: String in ["desire_fly", "desire_fold", "desire_dive", "hero_ride_a", "hero_ride_b"]:
		_tex[n] = load(DIR + n + ".png") as Texture2D
	for d: int in 3:
		for k: int in 3:
			_clouds.append(load(CLOUDS + "c%d_%d.png" % [d, k]) as Texture2D)
	var sh: Shader = load("res://game/story/rim_light.gdshader") as Shader
	_mat_d = ShaderMaterial.new()
	_mat_d.shader = sh
	_mat_h = ShaderMaterial.new()
	_mat_h.shader = sh
	_mat_c = ShaderMaterial.new()
	_mat_c.shader = sh
	_mat_c.set_shader_parameter(&"light_dir", Vector2(0.0, -1.0))
	_mat_c.set_shader_parameter(&"lean_flat", 1.0)
	_bd = CinemaBackdrop.load_first(BACKDROP)
	sea = _sea_layer("Sea", false)
	sea.visible = _bd == null
	frame.move_child(sea, stage.get_index())
	near_body = _layer_control("NearBody")
	near_body.draw.connect(_draw_near_body)
	frame.move_child(near_body, stage.get_index() + 1)
	near_sea = _sea_layer("NearSea", true)
	frame.move_child(near_sea, near_body.get_index() + 1)
	desire = CinemaShot.strip_sprite(_tex["desire_fly"] as Texture2D, Vector2i(160, 160), Vector2i(80, 80))
	desire.material = _mat_d
	stage.add_child(desire)
	rider = CinemaShot.strip_sprite(_tex["hero_ride_a"] as Texture2D, Vector2i(64, 64), Vector2i(30, 56))
	rider.material = _mat_h
	stage.add_child(rider)
	# the music: lane C's BeginRun plays the "ride" section from the room's freeze stage (MUSIC_PLAN 3:32-3:42)


func _sea_layer(n: String, near: bool) -> Control:
	var c: Control = _layer_control(n)
	c.material = _mat_c
	c.draw.connect(func() -> void: _draw_sea(c, near))
	return c


func _on_shot(n: int) -> void:
	match n:
		0:
			facing = 1
			pair = Vector2(0.0, 0.0)
			smash = 1
		1:
			facing = 1
			smash = 2  # the medium shot: an instant 2x
		2:
			facing = -1  # the reverse angle: the camera has gone round them
			pair = Vector2(0.0, 0.0)
			smash = 1
		3:
			smash = 2
		4:
			smash = 1
		5:
			smash = 1
	_light(n)
	_shot_tick(n, 0)  # the new shot's first frame is on screen the tick it cuts (no stale pose)


func _light(n: int) -> void:
	_mat_c.set_shader_parameter(&"rim_col", RIM[n])
	_mat_c.set_shader_parameter(&"tint", CLOUD_LIT[n])
	_mat_c.set_shader_parameter(&"tint_k", 0.5)
	for m: ShaderMaterial in [_mat_d, _mat_h]:
		m.set_shader_parameter(&"rim_col", RIM[n])
		m.set_shader_parameter(&"tint", TINT[n])
		m.set_shader_parameter(&"tint_k", TINT_K[n])
		# the light comes from the dawn on the horizon ahead of them: in front and a little below
		m.set_shader_parameter(&"light_dir", Vector2(float(facing), 0.0))


func _shot_tick(n: int, s: int) -> void:
	var L: float = float(shots[n])
	_fly_x += FLY_PX if n < 3 else FLY_PX * 1.6
	var hero_strip: StringName = &"a"
	var dset: StringName = &"fly"
	var di: int = (t / FLY_F) % 12
	var bob: float = 0.0
	match n:
		0:
			# the camera eases across them: from ahead of them to behind (they slide from the left third to the right)
			var k: float = CinemaShot.ease_k(float(s), L)
			cam = Vector2(lerpf(110.0, -90.0, k), lerpf(6.0, -4.0, k) - 14.0 * sin(PI * k))  # an eased arc over them, not a slide
			bob = 3.0 * sin(float(t) * TAU / float(FLY_F * 12))  # the body lifts on the downstroke
			dawn = lerpf(0.0, 0.2, k)
		1:  # MEDIUM (the lead, B1: "he's too small to read on its back"): an instant 2x on the pair in level flight, the view eases along
			var km: float = CinemaShot.ease_k(float(s), L)
			cam = pair + Vector2(lerpf(-26.0, 4.0, km), -34.0)
			bob = 3.0 * sin(float(t) * TAU / float(FLY_F * 12))
			dawn = lerpf(0.2, 0.3, km)
		2:
			var k1: float = CinemaShot.ease_k(float(s), L)
			cam = Vector2(lerpf(-80.0, 10.0, k1), lerpf(-20.0, 4.0, k1) + 12.0 * sin(PI * k1))  # the camera swings under them as they fold
			dawn = lerpf(0.3, 0.45, k1)
			if s >= FOLD_AT:
				var f: int = (s - FOLD_AT) / FOLD_F
				hero_strip = &"b"
				if f < 7:
					dset = &"fold"
					di = f
				else:
					dset = &"dive"
					di = ((s - FOLD_AT - 7 * FOLD_F) / DIVE_F) % 4
				pair.y = minf(0.08 * float((s - FOLD_AT) * (s - FOLD_AT)) / 10.0, 40.0)  # it starts to drop (eased in, never out of frame)
			else:
				bob = 3.0 * sin(float(t) * TAU / float(FLY_F * 12))
			pair.x = -0.0
		3:
			hero_strip = &"b"
			# its wings flutter against the rush (the fold's last drawings and the dive's, ping-pong, 3 ticks each: nothing held long)
			var fl: Array = [[&"fold", 4], [&"fold", 5], [&"fold", 6], [&"dive", 0], [&"dive", 1], [&"dive", 2], [&"dive", 3], [&"dive", 2], [&"dive", 1], [&"dive", 0], [&"fold", 6], [&"fold", 5]]
			var fe: Array = fl[(s / 3) % fl.size()] as Array
			dset = fe[0] as StringName
			di = int(fe[1])
			bob = float((t / 2) % 2)  # a 1 px judder: the speed
			var k2: float = CinemaShot.ease_k(float(s), L)
			cam = pair + Vector2(lerpf(-14.0, -6.0, k2), lerpf(-24.0, -18.0, k2))  # on HIM (the 2x frame: 320 x 180 of the stage)
			dawn = lerpf(0.45, 0.8, k2)
			if s == int(L * 0.5):
				_light_step(4)
		4:
			hero_strip = &"b"
			dset = &"dive"
			di = (s / DIVE_F) % 4
			var k3: float = CinemaShot.ease_k(float(s), L)
			pair.y = lerpf(0.0, 60.0, k3 * k3)
			cam = Vector2(0.0, lerpf(0.0, 30.0, k3))
			sea_y = lerpf(270.0, 150.0, k3)
			var kk: float = clampf((float(s) - L * 0.3) / (L * 0.7), 0.0, 1.0)
			near_y = lerpf(420.0, -330.0, kk * kk)  # the near wall comes up from below and swallows them
			dawn = lerpf(0.8, 1.0, k3)
		5:
			hero_strip = &"b"
			dset = &"dive"
			di = (s / DIVE_F) % 4
			sea_y = 150.0
			near_y = -330.0
	_show_pair(dset, di, hero_strip, (t / HERO_F) % 6, bob)
	sea.queue_redraw()
	near_sea.queue_redraw()
	near_body.queue_redraw()


func _light_step(i: int) -> void:
	for m: ShaderMaterial in [_mat_d, _mat_h]:
		m.set_shader_parameter(&"rim_col", RIM[i])
		m.set_shader_parameter(&"tint", TINT[i])
		m.set_shader_parameter(&"tint_k", TINT_K[i])


func _show_pair(dset: StringName, di: int, hs: StringName, hi: int, bob: float) -> void:
	d_strip = dset
	d_i = di
	h_strip = hs
	h_i = hi
	var flip: bool = facing < 0
	desire.texture = _tex["desire_" + String(dset)] as Texture2D
	CinemaShot.show_cell(desire, di, flip)
	var at: Vector2 = (pair + Vector2(0.0, roundf(bob))).round()
	desire.position = at
	# his feet on its shoulders: the seat of this drawing (tools/r19b/ride_assets.py), mirrored with it
	var seats: Array = meta().get(String(dset), []) as Array
	var seat: Vector2 = Vector2(109.0, 100.0)
	if di < seats.size():
		var sa: Array = seats[di] as Array
		seat = Vector2(float(sa[0]), float(sa[1]))
	var off: Vector2 = seat - Vector2(80.0, 80.0)
	if flip:
		off.x = -off.x - 1.0
	rider.texture = _tex["hero_ride_" + String(hs)] as Texture2D
	rider.set_meta(&"anchor", Vector2i(30, 56) if hs == &"a" else Vector2i(28, 59))
	CinemaShot.show_cell(rider, hi, flip)
	rider.position = at + off
	for m: ShaderMaterial in [_mat_d, _mat_h]:
		m.set_shader_parameter(&"light_dir", Vector2(float(facing), -1.0))  # the dawn ahead and above: the leading edges and the tops catch it
	var key: String = "%s%d" % [dset, di]
	_run = _run + 1 if key == _last_key else 1
	_last_key = key
	holds[key] = maxi(int(holds.get(key, 0)), _run)


func _on_skip() -> void:
	_shot_tick(shots.size() - 1, shots[shots.size() - 1] - 1)


# ------------------------------------------------------------------ the sky (screen space, parallax by hand)
func _draw_back() -> void:
	if _bd != null:  # lane C's painted dawn sky and cloud sea (the CinemaBackdrop contract); the plunge raises it by `rise`
		# Run 19 B (B2 critic: "the clouds never rush past"): the world streams back past them as they fly (FLY_PX a tick, more in the dive);
		# every layer moves by its parallax, so the near sea rushes and the sky barely turns
		# Run 19 B (the lead, ride20: the 2x close sat on the empty dark top of the sky): under the 2x the seas are lifted into the 2x
		# window (screen y 90-270), so the lit cloud tops stream past below and behind them
		var lift: float = TWO_X_LIFT if smash > 1 else 0.0
		_bd.draw(back, cam, t, 270.0 - sea_y + lift, W, H, float(facing), Color.WHITE, "", "", false, _fly_x * float(facing))
		if shot == 3:
			_draw_close_sky()
		return
	# the dawn bands: the horizon glow climbs with `dawn`; each edge is 9 rows of stepped ordered dither, never a gradient
	var horizon: float = 300.0 - 50.0 * dawn
	var top_shift: float = 80.0 * dawn
	var n: int = SKY.size()
	var y0: int = 0
	for i: int in n:
		var y1: int = int(roundf(lerpf(-top_shift, horizon, float(i + 1) / float(n))))
		if i == n - 1:
			y1 = H
		if y1 > y0:
			back.draw_rect(Rect2(0.0, float(y0), float(W), float(y1 - y0)), SKY[i])
		if i + 1 < n and y1 < H and y1 > 0:
			CinemaShot.seam(back, y1, SKY[i + 1], float(i))
		y0 = maxi(y0, y1)
	# the sun's rim just over the horizon ahead of them (once the dawn is up); the cloud sea covers its lower half
	if dawn > 0.45:
		var sx: float = 500.0 if facing > 0 else 140.0
		var r: float = 10.0 + 16.0 * (dawn - 0.45)
		var sy: float = sea_y + 4.0
		back.draw_circle(Vector2(sx, sy), r + 3.0, Color("f0cf8c"))
		back.draw_circle(Vector2(sx, sy), r, Color("fff08a"))
	# the sea's body under the cloud tops (no light shader on it: one flat colour per depth)
	var by: float = roundf(sea_y + 110.0)
	if by < float(H):
		back.draw_rect(Rect2(0.0, by, float(W), float(H) - by), SEA_BODY[0])
		CinemaShot.seam(back, int(by), SEA_BODY[0], 1.7)


## Run 20 C (R1: "the ride's 2x close-up sits on an empty sky"; the brief: "a living sky: clouds rushing in layers, dawn light rising"):
## in the close (the 2x frame shows the middle 320 x 180 of this layer) the dawn's warm bands climb behind them in solid steps, and the
## storm's cloud pieces rush UP past them in two depths (they are diving): the far ones slow and small in the gaps, the near ones fast.
const CLOSE_DAWN: Array[Color] = [Color("94587a"), Color("b0687a"), Color("c97f6e"), Color("dc9a64")]


func _draw_close_sky() -> void:
	var s3: float = float(st) / maxf(1.0, float(shots[3]))
	# the dawn rising: four warm bands from the bottom of the 2x window, each a step higher as the shot goes on
	var base: float = 274.0 - 70.0 * s3
	for i: int in CLOSE_DAWN.size():
		var y: float = roundf(base + float(i) * 14.0)
		back.draw_rect(Rect2(140.0, y, 360.0, 300.0), CLOSE_DAWN[i])
		CinemaShot.seam(back, int(y), CLOSE_DAWN[i], float(i) * 1.3)
	# the clouds rushing up past them (whole pixels; each its own hashed place, speed and piece)
	for i: int in 10:
		var near: bool = i % 3 == 0
		var hsh: int = (i * 7919 + 31337) % 9973
		var tex: Texture2D = _clouds[(3 if near else 0) + hsh % 3]
		var spd: float = (11.0 if near else 5.0) + float(hsh % 3)
		var x: float = 120.0 + float((hsh * 37) % 360) - float(tex.get_width()) * 0.5
		var y: float = fposmod(float(hsh % 400) - float(t) * spd, 420.0) + 40.0
		back.draw_texture(tex, Vector2(roundf(x), roundf(y)))  # their own colours (no tint: palette kept)


## The cloud sea (its own layer, lit by the dawn through rim_light: gold tops): the Fall's own cloud pieces in three depths, packed, over
## a solid body, so below its top there is only cloud. It rises toward them as they dive (sea_y), and the near rows pass in front of them.
func _bd_seas() -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if _bd != null:
		for L: Dictionary in _bd.layers:
			if String(L.get("file", "")).begins_with("10_") or String(L.get("file", "")).begins_with("20_"):
				out.append(L["tex"] as Texture2D)
	return out


func _bd_near() -> Dictionary:
	if _bd == null:
		return {}
	for L: Dictionary in _bd.layers:
		if String(L.get("file", "")).begins_with("20_"):
			return L
	return {}


var _inside_c: Color = Color(0, 0, 0, 0)


## The cloud's body colour: lane C's near sea's own (its bottom row's middle), else ours.
func _inside_col() -> Color:
	if _inside_c.a > 0.0:
		return _inside_c
	_inside_c = INSIDE_BODY
	var L: Dictionary = _bd_near()
	if not L.is_empty():
		var img: Image = (L["tex"] as Texture2D).get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			_inside_c = img.get_pixel(img.get_width() / 2, img.get_height() - 1)
			_inside_c.a = 1.0
	return _inside_c


func _draw_sea(c: Control, near: bool) -> void:
	if near and shot == 5:
		if _bd == null:
			_draw_inside_tufts(c)  # the cloud's tufts streaming up past them, lit by the cloud material
		return
	if near and _bd != null:
		return  # lane C's near sea is the wall (drawn by the near body layer)
	var scroll: float = float(t) * 0.5
	var depths: Array = [2] if near else [0, 1]
	for dv: Variant in depths:
		var depth: int = int(dv)
		var par: float = [0.25, 0.5, 1.4][depth]
		var top: float = sea_y + float(depth) * 26.0 + (near_y if near else 0.0)
		var cx: float = -cam.x * par - scroll * par * float(facing)
		var body_y: float = top + 40.0
		for row: int in 5:
			var tex: Texture2D = _clouds[depth * 3 + row % 3]
			var y: float = top + float(row) * 22.0 - 150.0
			var x: float = fposmod(cx + float(row) * 410.0, 1280.0) - 1280.0
			while x < float(W):
				c.draw_texture(tex, Vector2(roundf(x), roundf(y)))
				x += 1280.0


## The near cloud wall's body: it sweeps up over the pair behind its lit top (they punch into the sea).
func _draw_near_body() -> void:
	if shot == 5:
		if _bd != null and not _bd_seas().is_empty():
			# inside the cloud (the B1 critic: a flat frame is a hard fail): lane C's cloud sea bands stacked, streaming UP past them
			var seas: Array[Texture2D] = _bd_seas()
			var band_h: float = float(seas[seas.size() - 1].get_height()) * 0.55
			near_body.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), _inside_col())  # B2 critic: a band's flat lower edge showed through the gaps of the next: the body colour under them all
			var y0: float = -fposmod(float(t) * 7.0, band_h * 2.0) - band_h
			var k3: int = 0
			while y0 < float(H) + 10.0:
				var tex: Texture2D = seas[k3 % seas.size()]
				var x0: float = fposmod(-float(t) * float(1 + k3 % 3) + float(k3 * 173), float(tex.get_width())) - float(tex.get_width())  # each band its own phase (no repeating tile)
				while x0 < float(W):
					near_body.draw_texture(tex, Vector2(x0, roundf(y0)))
					x0 += float(tex.get_width())
				y0 += band_h
				k3 += 1
		else:
			near_body.draw_rect(Rect2(0.0, 0.0, float(W), float(H)), _inside_col())  # inside the cloud: its soft body
		return
	if _bd != null:
		# lane C's near cloud sea is the wall that comes up and swallows them (its own colours, so it is the same sea)
		var L: Dictionary = _bd_near()
		if not L.is_empty():
			var tex: Texture2D = L["tex"] as Texture2D
			var top2: float = roundf(sea_y + near_y + 40.0)
			if top2 < float(H):
				var x0: float = fposmod(-float(t) * 2.0 * float(facing), float(tex.get_width())) - float(tex.get_width())
				while x0 < float(W):
					near_body.draw_texture(tex, Vector2(x0, top2))
					x0 += float(tex.get_width())
				var below: float = top2 + float(tex.get_height())
				if below < float(H):
					near_body.draw_rect(Rect2(0.0, below, float(W), float(H) - below), _inside_col())
					# under the wall's lit top: more of C's sea bands, packed (ride10: a flat block filled the lower half as it swallowed them)
					var seas: Array[Texture2D] = _bd_seas()
					if not seas.is_empty():
						var band_h: float = float(seas[seas.size() - 1].get_height()) * 0.55
						var y1: float = below - band_h * 0.5
						var k4: int = 0
						while y1 < float(H) + 10.0:
							var tx: Texture2D = seas[k4 % seas.size()]
							var x1: float = fposmod(-float(t) * float(2 + k4 % 3) * float(facing), float(tx.get_width())) - float(tx.get_width())
							while x1 < float(W):
								near_body.draw_texture(tx, Vector2(x1, roundf(y1)))
								x1 += float(tx.get_width())
							y1 += band_h
							k4 += 1
		return
	var top: float = roundf(sea_y + 52.0 + near_y + 60.0)
	if top < float(H):
		near_body.draw_rect(Rect2(0.0, maxf(0.0, top), float(W), float(H) - maxf(0.0, top)), NEAR_BODY)
		CinemaShot.seam(near_body, int(top), NEAR_BODY, 2.3)


# ------------------------------------------------------------------ the wind (screen space, in front)
func _draw_front() -> void:
	var count: int = 26 if shot < 3 else (48 if shot == 3 else 36)
	for i: int in count:
		# Run 19 B (the lead: six evenly stepped dashes read as a dotted row): every streak has its own hashed place, speed and length
		var hsh: int = (i * 7919 + 104729) % 9973
		var seed_x: int = (hsh * 37) % W
		var seed_y: int = (hsh * 53) % (H - 80) + 40
		var near: bool = hsh % 3 == 0
		var col: Color = STREAK_HI if near else STREAK
		var length: int = (12 + hsh % 14 if near else 6 + hsh % 7) + (10 if shot == 3 else 0)
		if shot <= 2:
			# level flight: the streaks run back past them (opposite to their flight), a little up (they sink)
			var spd: int = (8 if near else 4) + hsh % 3
			var x: int = posmod(seed_x - t * spd * facing, W + 60) - 30
			var y: int = posmod(seed_y - t / (2 + hsh % 3), H - 80) + 40
			front.draw_rect(Rect2(float(mini(x, x + (length - 1) * facing)), float(y), float(length * 2 / 3), 1.0), col)  # a solid streak ...
			front.draw_rect(Rect2(float(mini(x + length * 2 / 3 * facing, x + (length - 1) * facing)), float(y), float(length - length * 2 / 3), 1.0), STREAK)  # ... its tail a step darker (no dotted tail)
		else:
			# the dive: the air rushes UP past them
			var spd2: int = (12 if near else 7) + hsh % 4
			var x2: int = seed_x
			var y2: int = posmod(seed_y - t * spd2, H + 60) - 30
			front.draw_rect(Rect2(float(x2), float(y2), 1.0, float(length * 2 / 3)), col)
			front.draw_rect(Rect2(float(x2), float(y2 + length * 2 / 3), 1.0, float(length - length * 2 / 3)), STREAK)


## Inside the cloud (the walkthrough: "a flat pink screen with dotted stripes"): its soft body, and cloud tufts (the Fall's own cloud pieces,
## lit by the dawn through the cloud material) streaming UP past them at speed in two depths, the near ones faster and bigger; the pair
## shows through the gaps for the first ticks. Solid pixels only.
func _draw_inside_tufts(c: Control) -> void:
	for i: int in 7:
		var near: bool = i % 2 == 0
		var tex: Texture2D = _clouds[(3 if near else 6) + i % 3]
		var spd: float = 14.0 if near else 8.0
		var y: float = fposmod(float(i) * 97.0 - float(t) * spd, 600.0) - 240.0
		var x: float = fposmod(float(i) * 263.0 + float(t) * 0.5, 900.0) - 640.0
		c.draw_texture(tex, Vector2(roundf(x), roundf(y)))
