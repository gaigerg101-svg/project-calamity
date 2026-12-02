class_name RimefangR45
extends Rimefang
## Run 45 lane B (GG, 22 Nov: "the ice boss needs to be completely overhauled, it's awful and there's no fluid animation"): Rimefang on a NEW BODY, 190 px of slate-blue fur and ice with
## Ichor cracks, drawn by the method (the rig's motion, PixelLab `animate_with_skeleton_v3` on it, tools/r45b/), behind F2 `r45b_rimefang_new` (OFF = Run 44's Rimefang exactly).
## It is the Run 37 fight (the same state machine, the same rules S1-S8, the same data shape in data/bosses/rimefang_r45.json) with:
##   * clips instead of stills: `_show(name)` keeps every old pose name and turns it into a frame of a strip by the move's own tick (the wind-up is 5 drawings over its 36 ticks, the strike 3,
##     the recovery 4 in the pant that follows); a pose with no new drawing yet falls back to the old art (so the class never shows a hole);
##   * 6 attacks and a projectile vocabulary: claw_rake (the parry lesson, kept), ember_roll (the curled ball), flame_pounce (the leap, baked at 11 angles), icicle_shake (a roof slam), and
##     two new ones: ice_lances (a roar, then 3-5 thin fast lances aimed at him, the aim locked 12 ticks before) and ground_wave (a rear and a slam that sends a low ice crest along the floor),
##     wall_leap stays (it reaches the faces and the shaft); frost_breath is cut (its cone read as a debug shape);
##   * anti-camping: high on a platform or the chain for 2.5 s, or far away for 3 s, makes the next move a REACH move (lances, leap, wave), and a far hero is stalked at a run;
##   * its death is the one system's (BossDeath), and it never stands after 0 hp: the plea is the lying drawing (jaw shut, eye out, dimmed); the blow is the last roar (head up, jaw open, the cracks
##     flared), then the head sinks, the body flattens and the jaw shuts (4 different drawings), then the dither into Ichor; the spare gets up through three of them and leaves beaten.

const NEW_ROW: StringName = &"r45b_rimefang_new"
const R45_DATA: String = "res://data/bosses/rimefang_r45.json"
const R45_ART: String = "res://assets/bosses/rimefang_r45/"
const CELL_W: int = 224
const CELL_H: int = 200
const GROUND_Y: int = 195  ## the feet line inside a cell
const ANCHOR_X: int = 111  ## the body's middle inside a cell
const WALK_HOLD: int = 5  ## ticks a walk drawing shows (the stride's speed in data "speed")
const IDLE_HOLD: int = 7  ## ticks a breathing drawing shows (8 drawings back and forth: a 98-tick breath)
const PANT_HOLD: int = 4  ## the pant breathes more than twice as fast
const LEAP_CELL: Vector2i = Vector2i(256, 192)
const BALL_CELL: Vector2i = Vector2i(160, 160)

static var _strips: Dictionary[String, Texture2D] = {}

var _prev_x: float = 0.0
var _moved: bool = false
var _high_f: int = 0
var _far_f: int = 0
var _camp_next: StringName = &""
var _lances_made: int = 0
var _waves_made: int = 0
var _cur_clip: String = ""
var _cur_frame: int = 0
## The tumble, one turn in 24 ticks (a ball of 42 px radius at 8-9 px a tick turns about once in 30): four tight balls held 4 ticks each, and between them the body flung open for 2 ticks (belly up, on its back, tail swinging).
const TUMBLE_SEQ: Array[int] = [3, 3, 3, 3, 4, 4, 5, 5, 5, 5, 6, 6, 7, 7, 7, 7, 8, 8, 9, 9, 9, 9, 10, 10]
const REV_BALLS: Array[int] = [3, 5, 7, 9]  ## the four tight balls (the spin-dash rev in the tell)
var _rev_acc: float = 0.0
var _trail_fx: Sprite2D = null  ## the roll's pixelfx trail (assets/bosses/rimefang_r45/fx/roll_trail_<red|gold>.png): embers flung up and back from the floor + a short speed smear
var _crouch_n: int = 0  ## ticks the crouch has been shown (the roll's curl-in plays over them)
var _roll_t: int = 0  ## ticks of the tumble


# ------------------------------------------------------------------ switch, factory, art
static func register_r45() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	F2Tunables.add_toggle(TAB, NEW_ROW, "R45 RIMEFANG NEW BODY", "ON (Run 45 B, GG 'completely overhauled'): Rimefang on a new 190 px body with real animation (walk, claw rake, rear-up, leap, curl, collapse), six attacks incl. ice lances and a ground wave, and anti-camping (high or far for long = a reach move). OFF: Run 44's Rimefang exactly", true)


static func on() -> bool:
	return F2Tunables.get_b(NEW_ROW, true)


## The arena's one-line hook: the boss the room builds.
static func make() -> Rimefang:
	register_r45()
	return RimefangR45.new() if on() else Rimefang.new()


static func strip(name: String) -> Texture2D:
	if _strips.has(name):
		return _strips[name]
	var path: String = R45_ART + name + ".png"
	var t: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_strips[name] = t
	return t


static func frames_of(name: String) -> int:
	var t: Texture2D = strip(name)
	return 0 if t == null else maxi(1, t.get_width() / CELL_W)


func _data_path() -> String:
	return R45_DATA


func _ready() -> void:
	super._ready()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


# ------------------------------------------------------------------ the tick: movement and camping bookkeeping
func _tick() -> void:
	_moved = absf(_pos.x - _prev_x) > 0.05
	_prev_x = _pos.x
	_track_camp()
	super._tick()
	_body_block()


## Run 45 B: OFF by data (rimefang_r45.json "solid_body": false; the lead: it goes in first thing in Run 46, with the walk bots made to fight from her drawn edge).
## Solid to him (the lead's "hero-in-body overlaps": the bot fights had him between her legs and under her belly for half a fight): standing, walking, panting and igniting, her drawn body is a wall to him, as Desire's is (BossBodyBlock).
## Never in a blow (the hit decides), the plea / kill / spare (he must reach her to spare her), a cutscene.
var _block: BossBodyBlock = BossBodyBlock.new()
const BLOCK_PX: int = 24  ## shared drawn pixels that move him (Desire's is 24: hers is fought from beside her, so only 'most of him inside her' counts)


func _body_block() -> void:
	if hero == null or not started or Beats.is_playing() or not bool(data().get("solid_body", false)) or not (state == &"idle" or state == &"pant" or state == &"ignite"):
		_block.rest()
		return
	_block.px = BLOCK_PX
	_block.resolve(self, hero)


## Anti-camping (research rules 1-3): how long he has been high above the floor, and how long far away; the next move is a reach move once either is long.
func _track_camp() -> void:
	if hero == null or not started or state in [&"intro", &"ignite", &"plea", &"kill", &"spare", &"done"]:
		_high_f = 0
		_far_f = 0
		return
	var c: Dictionary = data().get("camp", {}) as Dictionary
	var high: bool = hero.global_position.y < floor_y - float(c.get("high_dy", 80))
	var far: bool = absf(hero.global_position.x - _pos.x) > float(c.get("far_dx", 520))
	_high_f = _high_f + 1 if high else 0
	_far_f = _far_f + 1 if far else 0
	if _camp_next == &"" and _high_f >= int(c.get("high_f", 150)):
		_camp_next = _reach_move()
		log_ev.append("camp_high")
	elif _camp_next == &"" and _far_f >= int(c.get("far_f", 180)):
		_camp_next = &"flame_pounce"
		log_ev.append("camp_far")


func _reach_move() -> StringName:
	var moves: Array = (data().get("camp", {}) as Dictionary).get("reach_moves", ["ice_lances"]) as Array
	var pick: StringName = StringName(String(moves[(moves.size() + int(tick / 7)) % moves.size()]))
	return &"ice_lances" if pick == last_attack else pick


func choose_attack() -> StringName:
	if not forced_queue.is_empty() or not opening_left.is_empty():
		return super.choose_attack()
	if _camp_next != &"":
		var id: StringName = _camp_next
		_camp_next = &""
		_high_f = 0
		_far_f = 0
		return id
	return super.choose_attack()


func _tick_idle() -> void:
	if hero != null and absf(hero.global_position.x - _pos.x) > 260.0 and _far_f > 60 and not mv.get("on_wall", false):
		_pos.x += float(facing_f) * float((data().get("speed", {}) as Dictionary).get("run", 4.6)) * 0.5  # a far hero is stalked at a run, not let go
	super._tick_idle()


# ------------------------------------------------------------------ drawing: which frame of which strip
func _pick(name: String) -> Array:
	if name.begins_with("crouch"):
		_crouch_n += 1
	else:
		_crouch_n = 0
	if _trail_fx != null:
		_trail_fx.visible = false
	_roll_t = 0  # (_show_ball counts it up again; any other drawing starts the tumble over)
	_rev_acc = 0.0
	var variant: String = "_red" if name.ends_with("_red") else ("_gold" if name.ends_with("_gold") else "")
	var b: String = name.trim_suffix("_red").trim_suffix("_gold")
	var attacking: bool = state == &"attack"
	var t: int = int(mv.get("t", 0)) if attacking else state_f
	var aid: StringName = base_of(attack_id) if attacking else base_of(last_attack)
	match b:
		"stalk":
			if _moved:
				return ["walk", int(tick / WALK_HOLD) % maxi(1, frames_of("walk")), ""]
			return ["idle", _pingpong(tick / IDLE_HOLD, frames_of("idle")), ""]  # standing: it breathes (the ribs, the head turning, the tail swaying: 8 drawings back and forth, none held > 8 ticks)
		"pant":
			if state == &"pant" and state_f < 24:
				var rec: String = _recover_clip(aid)
				if rec != "":
					return [rec, (11 if rec == "roll" else (0 if rec == "land" else 8)) + mini(3, state_f / 6), ""]
			return ["pant", _pingpong(tick / PANT_HOLD, frames_of("pant")), ""]  # the heave after a big move: the same body, faster
		"crouch":
			if attacking and aid == &"ember_roll" and frames_of("roll") >= 15:  # the CURL IN, drawn: the crouch, the tuck, the ball (3 drawings of the roll strip) over the crouch's ticks
				var n: int = _crouch_n
				return ["roll", 0 if n <= 4 else (1 if n <= 8 else 2), variant]
			var tell: int = maxi(1, int(move(attack_id).get("tell_f", 36)))
			if attacking and t >= tell:
				return ["coil", 2 + (t / 6) % 2, variant]  # coiled and trembling (the last two drawings, 6 ticks each): never one drawing held for the 60-100 ticks of a shake, a wall charge or a pounce wind-up
			return ["coil", mini(3, t * 4 / tell if attacking else 3), variant]
		"swipe", "strike":
			if aid == &"icicle_shake":
				return ["rear", _rear_frame(b, t), variant]
			return _rake_pick(b, t, variant)
		"howl":
			return ["rear", _rear_frame(b, t), variant]
		"ending":
			return ["death", _death_frame(), ""]
	return []


## 0 1 2 .. n-1 n-2 .. 1 0 ..: a loop that never jumps from the last drawing to the first.
static func _pingpong(i: int, n: int) -> int:
	if n <= 1:
		return 0
	var m: int = i % (2 * n - 2)
	return m if m < n else 2 * n - 2 - m


func _recover_clip(aid: StringName) -> String:
	match aid:
		&"claw_rake":
			return "rake"
		&"ice_lances", &"ground_wave", &"icicle_shake":
			return "rear"
		&"flame_pounce":
			return "land"
		&"ember_roll":
			return "roll"  # the uncurl and the landing, 4 drawings (11-14 of the roll strip)
	return ""


## The rake: wind-up over the move's first swing (5 drawings, 36 ticks), the strike (3), the second cock and strike (gold), the recovery plays in the pant.
func _rake_pick(b: String, t: int, variant: String) -> Array:
	if base_of(attack_id) != &"claw_rake" or state != &"attack":
		return ["rake", 4 if b == "swipe" else 6, variant]
	var j: Dictionary = move(&"claw_rake")
	var s1: int = int(j.get("swipe1_f", 36))
	var s2: int = int(j.get("swipe2_f", 62))
	var act: int = int(j.get("active_f", 4))
	if t < s1:
		return ["rake", mini(4, t * 5 / maxi(1, s1)), variant]
	if t < s1 + act + 3:
		return ["rake", 5 + mini(2, (t - s1) * 3 / (act + 3)), variant]
	if t < s2:
		return ["rake", 4, variant]
	return ["rake", 5 + mini(2, (t - s2) * 3 / (act + 3)), variant]


func _rear_frame(b: String, t: int) -> int:
	var aid: StringName = base_of(attack_id) if state == &"attack" else &""
	if state == &"intro" or state == &"ignite":
		return mini(7, 3 + (state_f / 8) % 5)  # the howl: the rear and the roar held, the head working
	if aid == &"ice_lances" or aid == &"ground_wave" or aid == &"icicle_shake":
		var j: Dictionary = move(attack_id)
		var tell: int = maxi(1, int(j.get("tell_f", 40)))
		if t < tell:
			return mini(5, t * 6 / tell)  # the rise: 0 .. the peak (5) over the tell
		return 5 + mini(6, (t - tell) * 7 / maxi(1, int(j.get("end_f", 26))))  # the roar at the peak (5-7), then down (8-11)
	return 5


## The blow: the freeze holds the last roar (the first collapse drawing, the cracks flared), not the plea; it never stands.
func _begin_kill() -> void:
	super._begin_kill()
	_put("death", 0, "", "ending")
	body.modulate = Color.WHITE
	glow.set(&"light_energy", 0.8)
	glow.set(&"light_color", Color(1.0, 0.55, 0.2))


func _death_frame() -> int:
	if state == &"kill" and _death != null:
		return mini(3, _death.pose_index())
	return 3  # the plea, the spared exit and a finished fight: lying


func _show(name: String, side: int = 0) -> void:
	if name.begins_with("cling"):
		if not _put_cling(name, side):
			body.region_enabled = false
			super._show(name, side)
		return
	var m: Array = _pick(name)
	if m.is_empty() or not _put(String(m[0]), int(m[1]), String(m[2]), name):
		body.region_enabled = false
		super._show(name, side)


## One frame of a strip on the body sprite (the cell's feet line on the boss's feet, mirrored with her facing); false = no such drawing yet (the caller falls back to the old art).
func _put(clip: String, frame: int, variant: String, name: String) -> bool:
	var nm: String = clip + variant
	var t: Texture2D = strip(nm)
	if t == null and variant != "":
		t = strip(clip)
	if t == null:
		return false
	var n: int = maxi(1, t.get_width() / CELL_W)
	var f: int = clampi(frame, 0, n - 1)
	pose = name
	_cur_clip = clip
	_cur_frame = f
	body.texture = t
	body.region_enabled = true
	body.region_rect = Rect2(float(f * CELL_W), 0.0, float(CELL_W), float(CELL_H))
	body.flip_h = facing_f < 0
	var bob: float = 0.0
	body.position = Vector2(-float(CELL_W - 1 - ANCHOR_X) if body.flip_h else -float(ANCHOR_X), -float(GROUND_Y) + bob)
	_set_hurtbox(name)
	return true


## The roll's trail: the pixelfx strip behind the ball (the origin on the ball's middle, trailing the way it came), in the owner's ramp (crimson; gold on the parry roll). The old code ribbon is not drawn while it shows.
func _roll_trail(colour: String) -> void:
	var info: Dictionary = RimefangHazards.fx_strip("roll_trail_gold" if colour == "gold" else "roll_trail_red")
	if info.is_empty():
		return
	if _trail_fx == null:
		_trail_fx = RimefangHazards.fx_sprite(info, 0)
		add_child(_trail_fx)
		move_child(_trail_fx, 0)  # first child: drawn before (behind) the body
	_trail_fx.texture = info["tex"] as Texture2D
	var cell: Vector2i = info["cell"] as Vector2i
	var pv: Vector2i = info["pivot"] as Vector2i
	_trail_fx.region_rect = Rect2(float(((_roll_t / 2) % int(info["frames"])) * cell.x), 0.0, float(cell.x), float(cell.y))
	_trail_fx.flip_h = facing_f < 0
	_trail_fx.global_position = Vector2(roundf(_pos.x) - float(pv.x if facing_f >= 0 else cell.x - 1 - pv.x), roundf(minf(_pos.y, floor_y - 42.0)) - float(pv.y))  # the effect's origin on the ball's middle (the floor is 42 px under it, as in the effect)
	_trail_fx.visible = true


func _own_roll_trail() -> bool:
	return strip("roll_trail_red") != null or RimefangHazards.fx_strip("roll_trail_red").size() > 0


## The wall cling: the crouch drawing turned 85 degrees (baked once, never rotated in Godot), the feet on the face, the head up; `side` = the wall is on her right (+1) or left (-1).
const CLING_CELL: Vector2i = Vector2i(160, 224)
const CLING_HOLD: int = 9  ## ticks a cling drawing is held
const CLING_FEET_X: int = 135  ## the feet edge of the drawing (the wall side) in the cell
const CLING_MID_Y: int = 114  ## the middle of the body in the cell


func _put_cling(name: String, side: int) -> bool:
	var t: Texture2D = strip("cling_red" if name.ends_with("_red") else "cling")
	if t == null:
		t = strip("cling")
	if t == null:
		return false
	var flip: bool = side < 0
	pose = name
	var n_cl: int = maxi(1, t.get_width() / CLING_CELL.x)
	var fi: int = (tick / CLING_HOLD) % n_cl  # two drawings (the weight shifting on the haunches), none held more than 9 ticks
	_cur_clip = "cling"
	_cur_frame = fi
	body.texture = t
	body.region_enabled = true
	body.region_rect = Rect2(float(fi * CLING_CELL.x), 0.0, float(CLING_CELL.x), float(CLING_CELL.y))
	body.flip_h = flip
	body.position = Vector2(-float(CLING_CELL.x - 1 - CLING_FEET_X) - 2.0 if flip else -float(CLING_FEET_X) + 2.0, -float(CLING_MID_Y))
	hurtbox.rect = Rect2(0, -88, 92, 176) if flip else Rect2(-92, -88, 92, 176)
	return true


## A baked drawing (leap angles, ball spin) centred on the boss: the cell's middle on her middle.
func _put_baked(file: String, cell: Vector2i, index: int, name: String, centre_dy: float) -> bool:
	var t: Texture2D = strip(file)
	if t == null:
		return false
	var n: int = maxi(1, t.get_width() / cell.x)
	body.texture = t
	body.region_enabled = true
	body.region_rect = Rect2(float(clampi(index, 0, n - 1) * cell.x), 0.0, float(cell.x), float(cell.y))
	pose = name
	_cur_clip = file
	_cur_frame = clampi(index, 0, n - 1)
	body.flip_h = false
	body.position = Vector2(-float(cell.x) * 0.5, -float(cell.y) * 0.5 + centre_dy)
	return true


func _show_ball(colour: String, frame: int) -> void:
	var rs: Texture2D = strip("roll" if colour == "amber" else "roll_" + colour)
	if rs == null:
		rs = strip("roll")
	if rs != null and frames_of("roll") >= 15:
		# the TUMBLE: 8 real drawings (tools/r45b/pack_roll.py: a tight ball, then the body sprawled belly up / on its back / tail swinging, a ball again ...), 3 ticks each, the cell's middle on the ball's centre;
		# a flipped sprite when it rolls left (the roll turns the other way, as it should)
		_roll_t += 1
		var idx: int = TUMBLE_SEQ[(_roll_t - 1) % TUMBLE_SEQ.size()]
		var revving: bool = state == &"attack" and base_of(attack_id) == &"ember_roll" and not mv.has("seg")
		if revving:
			# the TELL: the ball spins in place on the floor, faster each tick (a spin-dash rev): only the four tight balls, never held more than 10 ticks, the claws scraping the floor (the base move draws that)
			_rev_acc += lerpf(0.1, 0.5, clampf(float(_roll_t) / 28.0, 0.0, 1.0))
			idx = REV_BALLS[int(_rev_acc) % REV_BALLS.size()]
		body.texture = rs
		body.region_enabled = true
		body.region_rect = Rect2(float(idx * CELL_W), 0.0, float(CELL_W), float(CELL_H))
		body.flip_h = facing_f < 0
		body.position = Vector2(-float(CELL_W / 2), -100.0 + (minf(_pos.y, floor_y - 42.0) - _pos.y))  # the ball sits on the floor: its centre one radius (42 px) above it
		if revving:
			if _trail_fx != null:
				_trail_fx.visible = false
		else:
			_roll_trail(colour)
		pose = "ball_%s_%d" % [colour, frame % 8]  # the name the bot and the tests read
		_cur_clip = "roll"
		_cur_frame = idx
		hurtbox.rect = Rect2(-36, -36, 72, 72)
		return
	var file: String = "ball" if colour == "amber" else "ball_" + colour
	var name: String = "ball_%s_%d" % [colour, frame % 8]
	if not _put_baked(file, BALL_CELL, frame % 8, name, 0.0):
		if not _put_baked("ball", BALL_CELL, frame % 8, name, 0.0):
			body.region_enabled = false
			super._show_ball(colour, frame)
			return
	hurtbox.rect = Rect2(-36, -36, 72, 72)


## The leap: the drawing baked at 11 angles (-75 .. +75 off horizontal), mirrored when she goes left.
func _show_pounce(dir: Vector2, red: bool) -> void:
	var d: Vector2 = dir
	if d.length() < 0.01:
		d = Vector2(float(facing_f), 0.0)
	var ang: float = rad_to_deg(atan2(d.y, absf(d.x)))
	var bin: int = clampi(roundi((ang + 75.0) / 15.0), 0, 10)
	var file: String = "leap_red" if red else "leap"
	if not _put_baked(file, LEAP_CELL, bin, ("pounce_red_%d" if red else "pounce_%d") % bin, 0.0) and not _put_baked("leap", LEAP_CELL, bin, ("pounce_red_%d" if red else "pounce_%d") % bin, 0.0):
		body.region_enabled = false
		super._show_pounce(dir, red)
		return
	body.flip_h = d.x < 0.0
	hurtbox.rect = Rect2(-52, -34, 104, 68)


func _set_hurtbox(name: String) -> void:
	if body.region_enabled and not name.begins_with("cling"):
		if name == "ending":
			hurtbox.rect = Rect2(-84, -44, 168, 44)
		elif name.begins_with("howl"):
			hurtbox.rect = Rect2(-50, -150, 110, 150)
		elif name.begins_with("swipe") or name.begins_with("strike"):
			hurtbox.rect = Rect2(-70, -100, 150, 100)
		elif name.begins_with("crouch"):
			hurtbox.rect = Rect2(-78, -72, 156, 72)
		else:
			hurtbox.rect = Rect2(-78, -92, 156, 92)
		return
	super._set_hurtbox(name)


# ------------------------------------------------------------------ the geometry of the new body
const REAR_MOUTH: Array[Vector2] = [Vector2(86, -86), Vector2(80, -92), Vector2(66, -112), Vector2(52, -132), Vector2(44, -148), Vector2(44, -152), Vector2(44, -152), Vector2(46, -150), Vector2(56, -136), Vector2(70, -112), Vector2(80, -92), Vector2(86, -86)]  ## where the mouth is in each drawing of the rear clip


func _mouth() -> Vector2:
	if _cur_clip == "rear" and pose.begins_with("howl"):
		var m: Vector2 = REAR_MOUTH[clampi(_cur_frame, 0, REAR_MOUTH.size() - 1)]
		return _pos + Vector2(float(facing_f) * m.x, m.y)
	match pose:
		"howl", "howl_red":
			return _pos + Vector2(float(facing_f) * 46.0, -158.0)
		"crouch", "crouch_red":
			return _pos + Vector2(float(facing_f) * 80.0, -62.0)
		"swipe", "swipe_red", "swipe_gold", "strike_red", "strike_gold":
			return _pos + Vector2(float(facing_f) * 84.0, -70.0)
	return _pos + Vector2(float(facing_f) * 86.0, -86.0)


func _claw_world() -> Vector2:
	return _pos + Vector2(float(facing_f) * (96.0 if pose.begins_with("strike") else 52.0), -20.0)


func _tex_pt(fx_: float, fy_: float) -> Vector2:
	return _pos + Vector2(float(facing_f) * (fx_ - 0.5) * float(CELL_W) * 0.8, -float(CELL_H) * 0.5 + fy_ * 80.0)


func _eye_glint(c: Color) -> void:
	var p: Vector2 = _mouth() + Vector2(float(-facing_f) * 14.0, -6.0)
	_mark_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), c, true, 0)
	_mark_rect(Rect2(p + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), c, true, 0)


# ------------------------------------------------------------------ the two new moves
func _tick_attack() -> void:
	var j: Dictionary = move(attack_id)
	match base_of(attack_id):
		&"ice_lances":
			_m_lances(j)
		&"ground_wave":
			_m_wave(j)
		_:
			super._tick_attack()


## ICE LANCES: she rears and roars (the tell: the rear drawings, crimson from tick 8), the aim locks 12 ticks before, then 3 (5 in phase 2) thin fast lances leave her mouth in a fan
## over him; each shows its warning flash first (WarnedShot). Answer: move out of the fan (the gaps are wider than he is), jump, dash, or a platform.
func _m_lances(j: Dictionary) -> void:
	if mv["pre"]:
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 60.0, 900.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre"] = false
		mv["t"] = 0
		if hero != null:
			facing_f = 1 if hero.global_position.x >= _pos.x else -1
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 38))
	var lock: int = int(j.get("lock_f", 24))
	var red_from: int = int(j.get("red_from_f", 8))
	if t < tell:
		_show("howl_red" if t >= red_from else "howl")
		if t <= lock and hero != null:
			mv["aim"] = _hero_c()
		if t >= red_from:
			_eye_glint(RED_HOT if t >= lock else RED_MID)
			var aim: Vector2 = mv.get("aim", _hero_c()) as Vector2
			var dirv: Vector2 = (aim - _mouth()).normalized()
			var n0: int = int((j.get("count", [3, 5]) as Array)[phase - 1 if phase <= 2 else 1])
			for i: int in n0:
				var a: float = deg_to_rad((float(i) - float(n0 - 1) * 0.5) * float(j.get("fan_deg", 13)))
				var dv: Vector2 = dirv.rotated(a)
				var m0: Vector2 = _mouth() + dv * 30.0
				_mark_rect(Rect2(m0 + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), RED_HOT if t >= lock else RED_MID, true, 0)
		return
	if t == tell:
		var aim2: Vector2 = mv.get("aim", _hero_c()) as Vector2
		var n: int = int((j.get("count", [3, 5]) as Array)[phase - 1 if phase <= 2 else 1])
		var dir0: Vector2 = (aim2 - _mouth()).normalized()
		for i: int in n:
			var a2: float = deg_to_rad((float(i) - float(n - 1) * 0.5) * float(j.get("fan_deg", 13)))
			var v: Vector2 = dir0.rotated(a2) * float(j.get("speed", 7.2))
			var s: RimefangHazards.Lance = RimefangHazards.Lance.new()
			s.vel = v
			s.warn_f = int(j.get("warn_f", 20))
			s.damage = int(j.get("damage", 1))
			s.knock = _v2(j.get("knock", [180, -120]))
			s.owner_node = self
			s.look = String(j.get("look", ""))
			s.bounds = arena_rect
			s.floor_y = floor_y
			s._pos = _mouth()
			s.line_to = _mouth() + v.normalized() * 900.0
			_hazards_root.add_child(s)
			_lances_made += 1
		Events.camera_shake.emit(2, 8)
		for i3: int in 10:
			_bit(_mouth() + Vector2(float(rng.randi_range(-8, 8)), float(rng.randi_range(-8, 8))), Vector2(float(facing_f) * rng.randf_range(0.6, 2.2), rng.randf_range(-1.4, 0.4)), ICE_HI if i3 % 2 == 0 else ICE_MID, 22, Vector2(2, 2))
		log_ev.append("lances")
	_show("howl")
	if t >= tell + int(j.get("end_f", 30)):
		_finish(0)


## GROUND WAVE: she rears (tell: rear drawings, crimson cracks along the floor where it will run), slams both paws down (the shake, brown dirt and ice), and a low crest of ice runs along the floor
## away from the slam toward him (both ways in phase 2). Answer: jump it (the crest is 34 px), stand on a platform, or dash through its tail.
func _m_wave(j: Dictionary) -> void:
	if mv["pre"]:
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 60.0, 900.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre"] = false
		mv["t"] = 0
		if hero != null:
			facing_f = 1 if hero.global_position.x >= _pos.x else -1
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 40))
	var slam: int = int(j.get("slam_f", 30))
	var red_from: int = int(j.get("red_from_f", 8))
	var ln: float = float(j.get("len", 520))
	var dirx: float = float(facing_f)
	if t < tell:
		_show("howl_red" if t >= red_from else "howl")
		if t >= red_from:
			_eye_glint(RED_HOT if t >= tell - 12 else RED_MID)
			var x0: float = _pos.x + dirx * 70.0
			_mark_line(Vector2(x0, floor_y - 2.0), Vector2(x0 + dirx * ln, floor_y - 2.0), RED_LINE if t >= tell - 12 else RED_MID, 2)  # ONE solid 2 px line (never a dithered, dotted strip): where the crest will run
			if phase >= 2 and bool(j.get("both_ways_p2", true)):
				var x1: float = _pos.x - dirx * 70.0
				_mark_line(Vector2(x1, floor_y - 2.0), Vector2(x1 - dirx * ln, floor_y - 2.0), RED_LINE if t >= tell - 12 else RED_MID, 2)
		return
	if t == tell:
		_spawn_wave(j, dirx)
		if phase >= 2 and bool(j.get("both_ways_p2", true)):
			_spawn_wave(j, -dirx)
		Events.camera_shake.emit(3, 12)
		add_hitstop(3)
		for i: int in 16:
			_bit(Vector2(_pos.x + dirx * 60.0 + float(rng.randi_range(-30, 30)), floor_y - 4.0), Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-2.2, -0.4)), BROWN_DIRT if i % 3 != 0 else ICE_HI, 28, Vector2(2, 2))  # brown dirt and clods (GG), ice in it
		log_ev.append("wave")
	_show("howl" if t < tell + 6 else "pant")
	if t >= tell + int(j.get("end_f", 26)):
		_finish(0)


const BROWN_DIRT: Color = Color("6b4a3a")


func _spawn_wave(j: Dictionary, dirx: float) -> void:
	var w: RimefangHazards.Wave = RimefangHazards.Wave.new()
	w.x = _pos.x + dirx * 70.0
	w.dir = dirx
	w.speed = float(j.get("speed", 4.4))
	w.life_px = float(j.get("len", 520))
	w.h = float(j.get("h", 34))
	w.w = float(j.get("w", 30))
	w.floor_y = floor_y
	w.damage = int(j.get("damage", 1))
	w.knock = _v2(j.get("knock", [200, -170]))
	w.owner_node = self
	w.look = String(j.get("look", ""))
	w.bounds = arena_rect
	_hazards_root.add_child(w)
	_waves_made += 1


const PLEA_TINT: Color = Color(0.78, 0.78, 0.88, 1.0)  ## the beaten plea: the whole drawing dimmer, the cracks nearly out


func _place() -> void:
	super._place()
	if state == &"plea":
		body.modulate = PLEA_TINT


# ------------------------------------------------------------------ the spare: it gets up, slowly (the collapse drawings played back), and leaves beaten
func _tick_spare() -> void:
	var k: int = state_f
	body.modulate = Color.WHITE.lerp(SPARE_TINT, minf(1.0, float(k) / 80.0))
	glow.set(&"light_color", Color(0.5, 0.85, 0.9))
	glow.set(&"light_energy", 0.3)
	if k < 34:
		_put("death", 3, "", "ending")  # lying, the jaw shut
	elif k < 52:
		_put("death", 1, "", "ending")  # the chest comes off the floor, the head still low
	elif k < 72:
		_put("death", 4, "", "ending")  # up on the forelegs
	else:
		_show("stalk")
		_walk_to(arena_rect.end.x + 90.0, 0.55)
	if k % 9 == 0 and k < 120:
		_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -34.0), Vector2(0.0, -0.4), COOL, 30, Vector2(1, 2))
	if k == 90:
		fight_over.emit(&"spared")
		Events.boss_defeated.emit(self, &"spared")
	if k >= 190:
		set_state(&"done")


# ------------------------------------------------------------------ the death (the one system's) on the new body: four drawn collapse poses
func _tick_kill_r45() -> void:
	_death.tick()
	var pz: int = _death.pose_index()
	_show("ending")
	var step: float = 1.0 if pz == 0 else (0.6 if pz == 1 else (0.25 if pz == 2 else 0.0))
	glow.set(&"light_energy", 0.8 * step)
	glow.set(&"light_color", Color(0.9, 0.5, 0.2))
	body.modulate = Color.WHITE.lerp(KILL_TINT, 1.0 - step)
	if state_f % 7 == 0 and pz < 3:
		_bit(_pos + Vector2(float(rng.randi_range(-50, 50)), -40.0), Vector2(0.0, -0.5), AMBER_MID if pz < 2 else AMBER_DARK, 30, Vector2(1, 2))
	# R58B begin: R58 BOSS STANDARD: no dither into gold-edged Ichor (gold means the parry only, the critic's 9th worst): the last collapse drawing STAYS on
	# the floor, cold (KILL_TINT), as a husk
	if not R58Scope.boss_std():
		_death.apply_dissolve(body, _pos.y, 90.0)
	if _death.gone:
		visible = R58Scope.boss_std()
		set_state(&"done")
	# R58B end
