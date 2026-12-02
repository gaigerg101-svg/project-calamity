class_name ChaseShot
extends CinemaShot
## Run 20 lane C (GG, R2: "phase 2 to 3 should be a cutscene where both run to the right, then the fall"; the edge + drag was "too
## harsh"): a DRAWN chase along the Cloister's walkway, played the moment the phase-2 blow lands (finale_t2's closeup "chase"). The world is
## hidden under it; the room's tilt and the drawn drop into the Fall follow it.
##   0 BLOW   (2x) the blow has landed: it reels (its hurt drawings), the deck cracks under it, it wheels to the right
##   1 BOLT   (1x wide) the walkway breaks away from the left, bay by bay; it bounds off, he breaks into his run (run_start -> run)
##   2 CHASE  (1x tracking) the deck streams under them, the collapse at his heels, rubble from above, two lightning strikes
##   3 CLOSE  (2x) on him sprinting, rain across
##   4 END    (1x) the walkway's broken end; its approach is timed so the LEAP lands on a downbeat of the music
##   5 LEAP   both off the end; the view tilts down past the deck into the storm; the quiet section starts (BeginRun reads `leaping`)
## Desire's bound and leap: the Run 20 pipeline (tools/rig/gallop.py + leap.py curves drawn by PixelLab's skeleton tool,
## docs/design/ANIM_PIPELINE.md). His drawings: his own run cycle. Every number below is whole pixels; the 2x is the authored smash.
## Always on (Run 21: its F2 row and the edge + drag are retired).

const LENGTHS: Array[int] = [70, 84, 230, 60, 90, 22]  ## Run 20 C (critic B1: picture edges in the tilt): the drawn drop takes over 22 ticks after the leap
# R63Z begin
## Run 63 Z (Z2, GG 1 Dec: "the citscene for phase 3 as it jumps off building needs to be pilsihed"; STORY > R63 LAST FIGHT ON): the film
## per tick (proofs/r63/z/chase_before, tools/r63z/chase_audit.py) named three weak spans: (1) BLOW ticks 6-52, a near-still 2x of it crouched
## and him standing (41 of 70 ticks change under 1 % of the frame); (2) CHASE 154-383, 230 ticks of one unchanging composition after its first
## second; (3) END: the same wide again, the approach timed to a downbeat (in game the beat ran 684 ticks, 11.4 s). Cut: the blow's recoil,
## crack and wheel in 40 ticks (the wheel at 26), the wide's hold 24 -> 12, the tracking 230 -> 130, the close 60 -> 54, the approach at
## 6.2 px a tick and never past 72 ticks (no waiting for a far downbeat). Same drawings, same order. OFF: Run 62's timing exactly.
const R63Z_LENGTHS: Array[int] = [40, 70, 130, 54, 90, 22]
var _z: bool = false
# R63Z end
const GROUND: float = 272.0  ## the deck's top on the stage
const BAY_W: int = 58
const END_LEAD: float = 330.0  ## the walkway's end is placed this far ahead of it when the END shot starts (just out of view until then)
const BAR_F: int = 100  ## one bar of the theme at 144 BPM (4 beats)
const D_SHEET: String = "res://assets/cutscenes/chase/desire_bound.png"
const D_LEAP: String = "res://assets/cutscenes/chase/desire_leap.png"
const D_CELL: Vector2i = Vector2i(192, 160)
const D_ANCHOR: Vector2i = Vector2i(96, 150)
const DESIRE_SHEET: String = "res://assets/bosses/desire_r15/desire.png"
const HERO_DIR: String = "res://assets/approved/hero_pl/"
const PIECES: String = "res://art/arenas/ledge/pieces/"
const TOWERS_FAR: String = "res://art/arenas/ledge/s0/mid_far.png"
const TOWERS_NEAR: String = "res://art/arenas/ledge/s2/mid_near.png"
const CLOUDS: String = "res://art/arenas/fall/clouds/"
const SEA: Array[String] = ["res://art/arenas/ride/dawn/10_sea_far.png", "res://art/arenas/ride/dawn/20_sea_near.png"]
const STORM: Array[Color] = [Color("0d1024"), Color("131833"), Color("1a2142"), Color("222b54"), Color("2c3764"), Color("394572"),
	Color("4a577f")]
const RAIN: Color = Color("767f9e")
const RAIN_HI: Color = Color("a8949c")
const BOLT: Color = Color("e8e4f4")
const BOLT_RIM: Color = Color("9a8fc8")
const DUST: Array[Color] = [Color("4a4166"), Color("766c98"), Color("2e2742")]
const CRACK: Color = Color("0b0912")

static var running: bool = false  ## a chase is on screen (FinaleScenes skips the grab and the haul; BeginRun keeps phase 2's music)
static var leaping: bool = false  ## they are off the end: the quiet section (BeginRun)

## positions on the stage (feet)
var dx: float = 372.0
var dy: float = GROUND
var hx: float = 300.0
var hy: float = GROUND
var dvx: float = 0.0
var dvy: float = 0.0
var hvx: float = 0.0
var hvy: float = 0.0
var d_mode: StringName = &"hurt"  ## hurt, crouch, bound, leap, air
var h_mode: StringName = &"idle"  ## idle, start, run, jump, air
var d_t: int = 0
var h_t: int = 0
var d_face: int = -1
var collapse_x: float = -120.0
var crack_k: float = 0.0  ## 0..1: the crack under it at the blow
var flash_f: int = 0
var bolt_x: float = 0.0
var bolt_seed: int = 0
var end_b: int = 9999  ## the last bay (broken); set when the END shot starts
var end_x: float = 1.0e9  ## the walkway's broken end: 40 px into the last bay
var leap_at: int = -1  ## ticks into shot 4 when it leaps
var _approach_v: float = 5.4

var desire: Sprite2D = null
var desire_hurt: Sprite2D = null
var hero: Sprite2D = null
var _hero_tex: Dictionary[StringName, Texture2D] = {}
var _deck: Texture2D = null
var _bal: Texture2D = null
var _rubble: Array[Texture2D] = []
var _stub: Texture2D = null
var _far: Texture2D = null
var _near: Texture2D = null
var _clouds: Array[Texture2D] = []
var _sea: Array[Texture2D] = []
var _world: Control = null  ## parallax layers + the deck, drawn in screen space from `cam`
var _mat: ShaderMaterial = null
var _hurt_cells: PackedInt32Array = PackedInt32Array()
var _crouch_cells: PackedInt32Array = PackedInt32Array()
var _sheet_cols: int = 16
## falling pieces: {x, y, vy, tex, land}
var _falls: Array[Dictionary] = []
## dust puffs: {x, y, t}
var _puffs: Array[Dictionary] = []
var _bay_drop: Dictionary[int, float] = {}  ## bay index -> how far it has fallen (px)


## Run 21 lead (RETIRE_LIST R21-3): the chase always plays; F2 FINALE > PHASE 2 TO 3: THE CHASE and its OFF side (Run 16-19's edge and
## drag) are retired (GG 13 Nov: "too harsh"). The drag's helpers in finale_scenes.gd (c3_hand, the grab) no longer run under the chase.
static func on() -> bool:
	return true


static func register_f2() -> void:
	pass


static func play(tree: SceneTree) -> ChaseShot:
	if not on() or tree == null:
		return null
	var s: ChaseShot = ChaseShot.new()
	s.id = &"chase"
	tree.root.add_child(s)
	return s


func _exit_tree() -> void:
	running = false  # `leaping` stays set: the quiet section keeps playing through the drop (the next chase resets it)


func _build() -> void:
	running = true
	leaping = false
	free_on_finish = false  # its last frame stays up until the drawn drop has taken over (no frame of the world between them)
	shots = PackedInt32Array(LENGTHS)
	# R63Z begin
	_z = R63ZLast.row()
	if _z:
		shots = PackedInt32Array(R63Z_LENGTHS)
	# R63Z end
	var sh: Shader = load("res://game/story/rim_light.gdshader") as Shader
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter(&"rim_col", Color("a8949c"))
	_mat.set_shader_parameter(&"light_dir", Vector2(0.3, -1.0))
	_mat.set_shader_parameter(&"tint", Color("394572"))
	_mat.set_shader_parameter(&"tint_k", 0.1)
	_deck = load(PIECES + "deck.png") as Texture2D
	_bal = load(PIECES + "balustrade.png") as Texture2D
	_stub = load(PIECES + "stub.png") as Texture2D
	for n: String in ["rubble_a", "rubble_b", "rubble_c", "rubble_d"]:
		_rubble.append(load(PIECES + n + ".png") as Texture2D)
	_far = load(TOWERS_FAR) as Texture2D
	_near = load(TOWERS_NEAR) as Texture2D
	for d: int in 3:
		_clouds.append(load(CLOUDS + "c%d_0.png" % d) as Texture2D)
		_clouds.append(load(CLOUDS + "c%d_1.png" % d) as Texture2D)
	for p: String in SEA:
		if ResourceLoader.exists(p):
			_sea.append(load(p) as Texture2D)
	_world = _layer_control("World")
	_world.draw.connect(_draw_world)
	frame.move_child(_world, stage.get_index())
	# its reel and crouch: the Hunger's own drawings on the fight sheet
	var meta: Dictionary = DesireVisual.meta()
	_sheet_cols = int(meta.get("atlas_cols", 16))
	var anims: Dictionary = meta.get("animations", {}) as Dictionary
	_hurt_cells = _cells(anims, "m_hurt")
	_crouch_cells = _cells(anims, "m_idle")
	var cell: Vector2i = Vector2i(int((meta.get("cell", [160, 128]) as Array)[0]), int((meta.get("cell", [160, 128]) as Array)[1]))
	var an: Vector2i = Vector2i(int((meta.get("anchor", [79, 122]) as Array)[0]), int((meta.get("anchor", [79, 122]) as Array)[1]))
	desire_hurt = CinemaShot.strip_sprite(load(DESIRE_SHEET) as Texture2D, cell, an)
	desire_hurt.material = _mat
	stage.add_child(desire_hurt)
	desire = CinemaShot.strip_sprite(load(D_SHEET) as Texture2D, D_CELL, D_ANCHOR)
	desire.material = _mat
	desire.visible = false
	stage.add_child(desire)
	for n: String in ["idle", "run_start", "run", "jump_rise", "jump_fall", "fall_reel"]:
		_hero_tex[StringName(n)] = load(HERO_DIR + n + ".png") as Texture2D
	hero = CinemaShot.strip_sprite(_hero_tex[&"idle"], Vector2i(64, 64), Vector2i(32, 60))
	hero.material = _mat
	stage.add_child(hero)
	cam = Vector2(316.0, 228.0)


static func _cells(anims: Dictionary, clip: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if anims.has(clip):
		for v: Variant in ((anims[clip] as Dictionary)["tick_to_frame"] as Array):
			if out.is_empty() or out[out.size() - 1] != int(v):
				out.append(int(v))
	return out


func _on_shot(n: int) -> void:
	smash = 2 if n == 0 or n == 3 else 1
	if n == 4:
		_plan_leap()
	if n == 5:
		leaping = true
	_shot_tick(n, 0)


## Shot 4: its approach to the end is timed so the leap lands on a downbeat (>= 40 ticks away); without the conductor at its own pace.
func _plan_leap() -> void:
	end_b = int(floorf((dx + END_LEAD) / float(BAY_W)))
	end_x = float(end_b * BAY_W) + 40.0
	var dist: float = maxf(40.0, end_x - 60.0 - dx)
	var m: Node = CinemaShot.music()
	var tt: int = int(roundf(dist / 5.6))
	if m != null and m.has_method(&"ticks_to_next_downbeat") and m.has_method(&"conductor_playing") and bool(m.call(&"conductor_playing")):
		var d: int = int(m.call(&"ticks_to_next_downbeat"))
		if d > 0:
			tt = d
			while float(dist) / float(tt) > 7.5:
				tt += BAR_F
			while tt - BAR_F >= 40 and float(dist) / float(tt - BAR_F) <= 7.5:
				tt -= BAR_F
			if float(dist) / float(tt) < 3.6:
				tt = int(roundf(dist / 3.6))  # never a crawl: a late downbeat is let go
	leap_at = maxi(20, tt)
	# R63Z begin
	if _z:  # Z2: never a long wait for a far downbeat: at least 6.2 px a tick's pace, at most 72 ticks, never over 7.5 px a tick
		leap_at = clampi(mini(leap_at, int(roundf(dist / 6.2))), int(ceilf(dist / 7.5)), 72)
	# R63Z end
	_approach_v = dist / float(leap_at)
	shots[4] = leap_at + 18  # the leap's first frames, then the cut into the drop


func _shot_tick(n: int, s: int) -> void:
	_move(n, s)
	_animate()
	_frame_cam(n, s)
	_tick_world(n, s)
	_world.queue_redraw()


# ------------------------------------------------------------------ the two of them
func _move(n: int, s: int) -> void:
	match n:
		0:
			# it reels from the blow (facing him), the deck cracks under it, then it wheels to the right
			crack_k = clampf(float(s - 18) / 24.0, 0.0, 1.0)
			# R63Z begin
			if _z:
				crack_k = clampf(float(s - 6) / 18.0, 0.0, 1.0)  # Z2: the crack runs at once, under the recoil
			if s == (8 if _z else 20):
			# R63Z end
				_puff(dx - 10.0, GROUND)
				_puff(dx + 24.0, GROUND)
			# the blow's recoil: knocked back 8 px over 6 ticks, then it settles, crouched (the Hunger's own crouch drawings)
			d_mode = &"crouch"
			if s < 6:
				dx += 8.0 / 6.0
			if s >= 2 and s < 8:
				hx -= 0.5  # his follow-through steps him back a hair
			# R63Z begin
			if s == (26 if _z else 52):
			# R63Z end
				d_face = 1  # it wheels away
			h_mode = &"idle"
		1:
			if s == 0:
				d_mode = &"bound"
				d_t = 0
				collapse_x = -60.0
			dvx = minf(6.2, dvx + 0.4)
			if s == 10:
				h_mode = &"start"
				h_t = 0
			if s >= 10:
				hvx = minf(5.6, hvx + 0.35)
		2, 3:
			# he gains on it through the chase (the gap closes from ~150 px to ~90: both fit the close)
			dvx = lerpf(dvx, 5.9, 0.05)
			var gap: float = dx - hx
			hvx = lerpf(hvx, 6.2 if gap > 92.0 else 5.9, 0.05)
			if h_mode == &"start" and h_t >= 24:
				h_mode = &"run"
				h_t = 0
		4:
			if s < leap_at:
				dvx = lerpf(dvx, _approach_v, 0.2)
				hvx = lerpf(hvx, _approach_v * 0.98, 0.2)
				if h_mode == &"start":
					h_mode = &"run"
			if s == leap_at - 6:
				d_mode = &"gather"
				d_t = 0
			if s == leap_at:
				d_mode = &"leap"
				d_t = 0
				dvy = -5.4
				dvx = 6.4
			if s == leap_at + 12:
				h_mode = &"jump"
				h_t = 0
				hvy = -5.6
				hvx = 6.0
		5:
			pass
	if h_mode == &"start" and h_t >= 24:
		h_mode = &"run"
		h_t = 0
	# the walkway ends: a body past it falls
	var g: float = 0.26
	dx += dvx
	if d_mode == &"leap" or d_mode == &"air":
		dvy = minf(dvy + g, 3.4)
		dy += dvy
		if d_mode == &"leap" and d_t >= 30:
			d_mode = &"air"
	hx += hvx
	if h_mode == &"jump" or h_mode == &"air":
		hvy = minf(hvy + g, 3.4)
		hy += hvy
		if h_mode == &"jump" and h_t >= 20:
			h_mode = &"air"
	elif hx > end_x + 4.0:
		h_mode = &"air"  # a safety: off the end he falls
	# the collapse front: it starts at the left edge of the first wide, then keeps a stride behind his heels
	if n >= 1:
		var want: float = hx - 150.0 if n >= 2 else hx - 210.0
		collapse_x = minf(maxf(collapse_x + 4.6, want), end_x)


func _animate() -> void:
	d_t += 1
	h_t += 1
	var flip: bool = d_face < 0
	match d_mode:
		&"hurt", &"crouch":
			desire_hurt.visible = true
			desire.visible = false
			var cells: PackedInt32Array = _crouch_cells if not _crouch_cells.is_empty() else _hurt_cells
			if not cells.is_empty():
				CinemaShot.show_cell(desire_hurt, cells[(d_t / 5) % cells.size()], flip, _sheet_cols)
			desire_hurt.position = Vector2(roundf(dx), roundf(dy))
		_:
			desire_hurt.visible = false
			desire.visible = true
			if d_mode == &"bound":
				_show_desire(desire, D_SHEET, (d_t / 4) % 8)
			elif d_mode == &"gather":
				_show_desire(desire, D_LEAP, 0)
			elif d_mode == &"leap":
				_show_desire(desire, D_LEAP, mini(1 + d_t / 6, 5))
			else:
				_show_desire(desire, D_LEAP, 4 if (d_t / 6) % 2 == 0 else 5)  # the dive breathes between its last two drawings
			desire.position = Vector2(roundf(dx), roundf(dy))
	var key: StringName = &"idle"
	var cell: int = 0
	match h_mode:
		&"idle":
			key = &"idle"
			cell = (h_t / 8) % 8
		&"start":
			key = &"run_start"
			cell = mini(h_t / 3, 7)
		&"run":
			key = &"run"
			cell = (h_t / 4) % 8
		&"jump":
			key = &"jump_rise"
			cell = mini(h_t / 4, 4)
		&"air":
			key = &"jump_fall" if hvy < 3.0 else &"fall_reel"
			cell = (h_t / 5) % (4 if key == &"jump_fall" else 3)
	if hero.texture != _hero_tex[key]:
		hero.texture = _hero_tex[key]
	CinemaShot.show_cell(hero, cell)
	hero.position = Vector2(roundf(hx), roundf(hy))


var _d_tex: Dictionary[String, Texture2D] = {}


func _show_desire(s: Sprite2D, path: String, i: int) -> void:
	if not _d_tex.has(path):
		_d_tex[path] = load(path) as Texture2D
	if s.texture != _d_tex[path]:
		s.texture = _d_tex[path]
	CinemaShot.show_cell(s, i)


# ------------------------------------------------------------------ the camera
func _frame_cam(n: int, s: int) -> void:
	var mid: Vector2 = Vector2((dx + hx) * 0.5, GROUND - 44.0)
	match n:
		0:
			cam = Vector2(roundf((dx + hx) * 0.5 - 4.0), GROUND - 46.0)
		1:
			# the wide: held for a beat on the breaking walkway, then it starts to follow them
			# R63Z begin
			var k: float = CinemaShot.ease_k(float(s - (12 if _z else 24)), 44.0 if _z else 50.0)  # Z2: the wide holds 12 ticks, not 24
			# R63Z end
			cam = Vector2(lerpf(320.0, mid.x + 70.0, k), lerpf(200.0, GROUND - 72.0, k))
		2, 4:
			var lead: float = 80.0
			var tx: float = minf(mid.x + lead, end_x - 140.0)
			if d_mode == &"leap" or d_mode == &"air":
				tx = dx * 0.6 + hx * 0.4 + 40.0  # off the end: the view goes with it
			cam = Vector2(lerpf(cam.x, tx, 0.12), lerpf(cam.y, GROUND - 72.0, 0.1))
		3:
			cam = Vector2(roundf((dx + hx) * 0.5 + 6.0), GROUND - 40.0)  # 2x on the two of them: he is closing on it
		5:
			# the view tilts down after them: it follows their middle, eased, never ahead of them
			var tx5: float = dx * 0.6 + hx * 0.4 + 30.0
			var ty5: float = clampf((dy + hy) * 0.5 - 10.0, GROUND - 72.0, GROUND - 40.0)  # a short tilt that stays inside the art (critic B1); the drawn drop takes the rest
			cam = Vector2(lerpf(cam.x, tx5, 0.1), lerpf(cam.y, ty5, 0.12))
	if flash_f > 0:
		flash_f -= 1


# ------------------------------------------------------------------ the world: collapse, rubble, lightning
func _tick_world(n: int, s: int) -> void:
	# bays behind the collapse front drop away, the nearest first
	var b0: int = int(floorf((cam.x - 400.0) / float(BAY_W)))
	var b1: int = int(floorf(collapse_x / float(BAY_W)))
	for b: int in range(maxi(b0, -8), b1 + 1):
		if not _bay_drop.has(b):
			_bay_drop[b] = 0.0
			if b % 2 == 0:
				_falls.append({"x": float(b * BAY_W + 10), "y": GROUND - 18.0, "vy": -1.5, "tex": _rubble[posmod(b, 4)], "land": false, "flip": b % 3 == 0})
			if b % 3 == 0:
				_puff(float(b * BAY_W + BAY_W / 2), GROUND)
	for b: int in _bay_drop.keys():
		_bay_drop[b] = _bay_drop[b] + 1.0 + _bay_drop[b] * 0.09
	# rubble from above, ahead of them, during the chase
	# R63Z begin
	var rub: Array[int] = [40, 96, 150, 196]
	var bolts: Array[int] = [58, 172]
	if _z:  # Z2: the same four falls and two strikes inside the shorter run
		rub = [16, 46, 76, 104]
		bolts = [30, 96]
	if n == 2 and s in rub:
	# R63Z end
		var ax: float = cam.x + 120.0 + float((s * 37) % 140)
		_falls.append({"x": ax, "y": cam.y - 220.0, "vy": 2.0, "tex": _rubble[s % 4], "land": true, "flip": s % 2 == 0})
	# R63Z begin
	if n == 2 and s in bolts:
	# R63Z end
		flash_f = 7
		bolt_x = cam.x + (-120.0 if s == bolts[0] else 170.0)
		bolt_seed = s
	if n == 5 and s == 30:
		flash_f = 6
		bolt_x = cam.x + 140.0
		bolt_seed = 99
	for f: Dictionary in _falls:
		f["vy"] = float(f["vy"]) + 0.34
		f["y"] = float(f["y"]) + float(f["vy"])
		if bool(f["land"]) and float(f["y"]) >= GROUND - 30.0 and _deck_at(float(f["x"]) + 24.0):
			_puff(float(f["x"]) + 24.0, GROUND)
			f["y"] = 99999.0
	_falls = _falls.filter(func(f: Dictionary) -> bool: return float(f["y"]) < cam.y + 400.0)
	for p: Dictionary in _puffs:
		p["t"] = int(p["t"]) + 1
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return int(p["t"]) < 24)


func _deck_at(x: float) -> bool:
	return x < end_x and x > collapse_x


func _puff(x: float, y: float) -> void:
	_puffs.append({"x": x, "y": y, "t": 0})


# ------------------------------------------------------------------ drawing
func _draw_back() -> void:
	var cols: Array[Color] = []
	for i: int in STORM.size():
		cols.append(STORM[mini(i + (2 if flash_f > 2 else 0), STORM.size() - 1)])
	var lift: float = (cam.y - (GROUND - 72.0)) * 0.25
	CinemaShot.bands(back, cols, lift, 300.0 - lift)
	# drifting storm clouds, two depths
	for i: int in 6:
		var near: bool = i % 2 == 0
		var par: float = 0.18 if near else 0.08
		var tex: Texture2D = _clouds[i]
		var x: float = fposmod(float(i) * 260.0 - cam.x * par - float(t) * (0.6 if near else 0.3), 1100.0) - 300.0
		var y: float = float(10 + (i * 37) % 90) - (cam.y - (GROUND - 72.0)) * (0.3 if near else 0.15)
		back.draw_texture(tex, Vector2(roundf(x), roundf(y)), Color(1.25, 1.25, 1.4, 1.0) if flash_f > 2 else Color.WHITE)
	if flash_f > 0:
		_draw_bolt(back, bolt_x - cam.x + float(W) * 0.5, bolt_seed)


## A forked lightning bolt in whole pixels: a bright core, a violet rim, from the top of the frame to the far towers.
func _draw_bolt(c: CanvasItem, x0: float, seed: int) -> void:
	var x: int = int(roundf(x0))
	var y: int = 0
	var r: int = seed * 7919 + 13
	while y < 190:
		r = (r * 1103515245 + 12345) & 0x7fffffff
		var step: int = 6 + (r >> 8) % 10
		var nx: int = x + ((r >> 4) % 13) - 6
		c.draw_line(Vector2(x + 1, y), Vector2(nx + 1, y + step), BOLT_RIM)
		c.draw_line(Vector2(x, y), Vector2(nx, y + step), BOLT)
		if (r >> 12) % 5 == 0:
			c.draw_line(Vector2(nx, y + step), Vector2(nx + ((r >> 3) % 2) * 18 - 9, y + step + 14), BOLT_RIM)
		x = nx
		y += step


func _draw_world() -> void:
	var ox: float = cam.x - float(W) * 0.5
	var oy: float = cam.y - float(H) * 0.5
	var dim: Color = Color(1.3, 1.3, 1.45, 1.0) if flash_f > 2 else Color.WHITE
	# the far and near towers (the Cloister's own skyline), parallax, tiled
	var tilt: float = maxf(0.0, cam.y - (GROUND - 72.0))  # how far the view has tilted down past the deck
	var oy0: float = oy - tilt
	# the skyline stands on the walkway's own level: cut at the deck line, so where the deck has fallen away (or ended) the eye goes down
	# past it to the cloud sea far below, never to the layers' painted ground band
	var cut: float = roundf(GROUND - oy + 10.0)
	_tile(_far, ox * 0.25, roundf(GROUND - 340.0 - oy0 * 0.35 - tilt * 0.8), dim, cut)
	_tile(_near, ox * 0.5, roundf(GROUND - 400.0 - oy0 * 0.6 - tilt * 0.9), dim, cut)
	# the cloud sea far below: under the deck line, rising toward them as the view tilts down
	if not _sea.is_empty():
		for i: int in _sea.size():
			var tex: Texture2D = _sea[i]
			var sy: float = cut + 6.0 + float(i) * 26.0 - tilt * (0.35 + 0.15 * float(i))
			if sy < float(H) + 10.0:
				_tile(tex, ox * (0.3 + 0.2 * float(i)) + float(t) * (0.5 + float(i)), roundf(sy), Color(0.8, 0.8, 0.95, 1.0))
	# the deck: bays from the collapse to the end; the dropped bays fall away
	var b0: int = int(floorf(ox / float(BAY_W))) - 1
	var b1: int = int(floorf((ox + float(W)) / float(BAY_W))) + 1
	for b: int in range(b0, b1 + 1):
		if b > end_b:
			continue
		var drop: float = float(_bay_drop.get(b, 0.0))
		if drop > 400.0:
			continue
		var bx: float = roundf(float(b * BAY_W) - ox)
		var by: float = roundf(GROUND - oy + drop)
		if b == end_b:
			_broken_bay(bx, by)
			continue
		_world.draw_texture(_deck, Vector2(bx, by))
		if b % 2 == 0:
			_world.draw_texture(_bal, Vector2(bx + 11.0, by - float(_bal.get_height())))
	# the crack under it at the blow
	if crack_k > 0.0:
		var cx0: float = roundf(380.0 - ox - 52.0)
		var n: int = int(roundf(92.0 * crack_k))
		var yy: int = int(roundf(GROUND - oy))
		for i: int in n:
			var j: int = int(roundf(2.0 * sin(float(i) * 0.7) + sin(float(i) * 1.9)))
			_world.draw_rect(Rect2(cx0 + float(i), float(yy + 1 + absi(j)), 1.0, 2.0), CRACK)
	# falling stones and rubble
	for f: Dictionary in _falls:
		var tex2: Texture2D = f["tex"] as Texture2D
		var rx: float = roundf(float(f["x"]) - ox)
		var ry: float = roundf(float(f["y"]) - oy)
		if bool(f["flip"]) and int(float(f["y"])) / 10 % 2 == 0:
			_world.draw_texture_rect(tex2, Rect2(rx + float(tex2.get_width()), ry, -float(tex2.get_width()), float(tex2.get_height())), false)
		else:
			_world.draw_texture(tex2, Vector2(rx, ry))
	# dust puffs: whole-pixel clumps that rise and thin
	for p: Dictionary in _puffs:
		var k: int = int(p["t"])
		var px: float = roundf(float(p["x"]) - ox)
		var py: float = roundf(float(p["y"]) - oy)
		for q: int in 7:
			var a: float = float(q) * 0.9 + float(int(p["x"]) % 7)
			var rr: float = 3.0 + float(k) * 0.9
			var qx: float = roundf(px + cos(a) * rr * 1.4)
			var qy: float = roundf(py - 2.0 - absf(sin(a)) * rr - float(k) * 0.4)
			var sz: float = 3.0 if k < 10 else (2.0 if k < 18 else 1.0)
			_world.draw_rect(Rect2(qx, qy, sz, sz), DUST[q % 3])


## The walkway's last bay, broken: each 4-px band of the stone stops at a ragged length (the deck's top runs furthest), inked at the
## break, and a stub of the balustrade; past it, the sky.
func _broken_bay(bx: float, by: float) -> void:
	var hh: int = _deck.get_height()
	var y: int = 0
	var i: int = 0
	while y < hh:
		var band: int = mini(4, hh - y)
		var w: int = 40 - (i * 5) % 11 - (i / 3) * 2
		if y < 8:
			w = 40
		w = clampi(w, 6, BAY_W)
		_world.draw_texture_rect_region(_deck, Rect2(bx, by + float(y), float(w), float(band)), Rect2(0.0, float(y), float(w), float(band)))
		_world.draw_rect(Rect2(bx + float(w) - 1.0, by + float(y), 1.0, float(band)), CRACK)
		y += band
		i += 1
	_world.draw_texture(_stub, Vector2(bx + 6.0, by - float(_stub.get_height())))


func _tile(tex: Texture2D, scroll: float, y: float, mod: Color, cut: float = 1.0e9) -> void:
	if tex == null:
		return
	var w: float = float(tex.get_width())
	var h: float = minf(float(tex.get_height()), cut - y)  # rows below `cut` are not drawn
	if h <= 0.0:
		return
	var x: float = -fposmod(scroll, w)
	while x < float(W):
		_world.draw_texture_rect_region(tex, Rect2(roundf(x), y, w, h), Rect2(0.0, 0.0, w, h), mod)
		x += w


func _draw_front() -> void:
	# rain across the frame, slanted by their run (whole pixels)
	var slant: int = 3 if shot >= 1 and shot <= 4 else 1
	for r: int in 80:
		var rx: int = posmod(r * 97 - t * slant * 2, W + 20) - 10
		var ry: int = posmod(r * 53 + t * 11, H + 40) - 20
		front.draw_line(Vector2(rx, ry), Vector2(rx - slant, ry + 9), RAIN_HI if r % 6 == 0 else RAIN)


func _on_skip() -> void:
	leaping = true
	dx = end_x + 200.0
	hx = end_x + 120.0
	dy = GROUND + 300.0
	hy = GROUND + 240.0


func _on_finish() -> void:
	running = false
	# the beat starts the drawn drop on this tick or the next: the last frame stays up until then
	get_tree().create_timer(0.12, true, true).timeout.connect(queue_free)
