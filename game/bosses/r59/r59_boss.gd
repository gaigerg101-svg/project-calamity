class_name R59Boss
extends Actor
## Run 59 lane H: the last fight at Cairnspire (working name "the Headmaster": the name and every word are GG's and his partner's), the GREY BOX
## (docs/goal59/BOSS_DESIGN.md, the contract). A person: one body, one bar, never invulnerable (every blow lowers the bar), no ball, bubble or
## shield. Danger is crimson-magenta; gold only on the gold question. Two phases (the line at 50 %), the plea at 1 HP: ATTACK = kill (BossDeath),
## HOLD INTERACT near him = spare (BossChoice). The hook contract is Run 57's (section 6 of the paper): drawn_pose(), danger_marks(), hits_log,
## move_log, fight_ended(&"killed" | &"spared").
## The body is R59StandinArt (the Rime Cantor's existing drawings) until lane D's rig lands: `res://game/bosses/r59/r59_art_rig.gd` (R59RigArt extends
## R59StandinArt) is picked BY PATH when it exists, no code change here; D's drawn marks likewise (`r59_art_marks.gd`'s static draw_mark, by path).
## Run 60 lane B (X4, docs/goal60/BOSS_FIGHT_PLAN.md): blink_step (P1 + P2), ichor_rain and hall_sweep (P2), the 50 % beat whatever he is doing
## (B3), one release drawing a shot (B1), the gold release (B2), waves and columns as his own drawn hazards, P2 strings after a blink.

signal fight_started()
signal move_started(id: StringName)
signal phase_changed(phase: int)
signal fight_ended(result: StringName)

const DATA_PATH: String = "res://data/bosses/r59_boss.json"
const TERMINAL: Array[StringName] = [&"kill", &"spare", &"done"]
const INK: Color = Color("12081a")
const GOLD_MID: Color = Color("ffc934")
const GOLD_HOT: Color = Color("fff08a")
const RIG_PATH: String = "res://game/bosses/r59/r59_art_rig.gd"  ## lane D's rig (R59RigArt extends R59StandinArt): picked by path when it exists
const MARK_ART_PATH: String = "res://game/bosses/r59/r59_art_marks.gd"  ## lane D's drawn marks: static draw_mark(ci, m, t) -> bool, by path
# R60S begin
const SFX_PATH: String = "res://game/audio/r60/r60_sfx.gd"  ## lane S's player (AUDIO > R60 SFX; returns at once with the row OFF), by path: this parses before it merges
# R60S end
const LID_Y: float = 16.0  ## the lid's underside (rooms/boss/cairnspire_r59.json lid_y): a column falls from here

static var _data: Dictionary = {}
# R63H begin
static var _r63_data: Dictionary = {}  ## Run 63 H: _data with its "r63" block laid over (BOSSES > R63 WAR + HALL BOSS ON)
# R63H end
static var data_override: Dictionary = {}  ## tests
static var max_hp_override: int = -1  ## the balance stage's --boss_hp (a dps reading); -1 = the data's
static var force_standin: bool = false  ## tests / a before-after capture: the stand-in body even when D's rig is there

var arena: Node = null
var hero: Hero = null
var floor_y: float = 296.0
var hall: Vector2 = Vector2(272.0, 2112.0)
var health: Health = Health.new()
var body_box: Hurtbox = Hurtbox.new()
var art: R59StandinArt = null  ## _ready: D's rig by path, else the stand-in
var mark_art: Script = null  ## D's drawn marks by path (null: the dithered fallback)
var fx: Node2D = Node2D.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var started: bool = false
var phase: int = 1
var move_id: StringName = &""
var move_t: int = 0
var gap_f: int = 60
var result: StringName = &""
var hold_f: int = 0
var pose_id: StringName = &"stand"
var pose_t: int = 0
var hits_taken: int = 0
var parries: int = 0
var since_hero_hit: int = 999
var hits_log: Array[Dictionary] = []  ## {"tick", "move", "mark", "marked"} per hit on the hero
var move_log: Array[Dictionary] = []  ## {"id", "start", "tell_f", "phase"}
var _marks: Array[Dictionary] = []  ## this tick's drawn warnings and live dangers (danger_marks())
var _hit_marked: Array[Hurtbox] = []  ## the hero's hurtboxes this move already hit (one hit a move)
var _mv: Dictionary = {}  ## the running move's own numbers and state (lock point, facing, shots fired)
var _shots: Array[Dictionary] = []  ## {"node", "born"}: his crimson motes in flight (WarnedShot)
var _seed: GoldSeed = null  ## the gold question's seed in flight
var _seed_born: int = -1
var _last_moves: Array[StringName] = []
var _death: BossDeath = null
var _kill_freeze: int = 0
var _kill_over: bool = false
var _hz: Array[Dictionary] = []  ## his own hazards outliving a move (hall_sweep's waves): {"rect", "dir", "x0", "born", "hit"}
var _gone: bool = false  ## blink_step: nothing of him drawn (the hurtbox is off exactly then)
var hug_f: int = 0  ## ticks the hero has stood within hug_px of him (the blink's hugging answer)
var blinks: int = 0
var _blink_tick: int = -100000
var no_move_f: int = 0  ## C1: ticks the gap has run out with no move that fits from where the hero stands
var _paired: bool = false  ## P2: the move that just ended was the second of a pair (the next gap is the normal one)
var _string_left: int = 0  ## P2: moves left in the string a blink started (each at p2_string_gap_f)
var beat_pending: bool = false  ## H3: the 50 % line was crossed in a move or a parried stagger: the beat starts when that ends
const OPAL: Color = Color("f8f2e0")
const OPAL_LO: Color = Color("b5b4d0")
# R63H begin
## Run 63 H (B4, docs/goal63/MOMENTS_headmaster.md s. 3a, behind BOSSES > R63 WAR + HALL BOSS): the HEX (R63Hex): at 66 % and 33 % he casts it once each.
signal hex_sealed(what: StringName)
var _r63_hex_lines: Array[float] = [0.66, 0.33]  ## the health lines still to cross (data "r63_hex" "lines")
var _r63_hex_due: int = 0  ## hexes owed (a line crossed): cast at the next idle tick
var _r63_hex_used: Array[StringName] = []  ## what this fight sealed already (never the same twice)
var _r63_hex_kind: StringName = &""  ## what the running hex will seal
const HEX_HI: Color = Color("9a7bff")  ## the hex's own violet: it never hurts, so never crimson (the critic); never gold, never opal
const HEX_LO: Color = Color("4b3a8c")
# R63H end
# R64H begin
## Run 64 H, P5 (GG 2 Dec 07:56 "all the bosses need contact damage like a terraria boss"; 09:0x "a constant active hitbox"; BOSSES > R64 CONTACT through
## R64Contact.on()): his BODY hurts on touch in EVERY live state (idle, walk, every tell / strike / recovery, the hex's cast, the parried stagger, the
## 50 % release, the plea) through lane B's shared rule (1 + a push + 60 ticks of grace to everything). The body = his robe and head as DRAWN
## (R64HBody inside the drawing's own body box, never the crook). It runs from _physics_process every frame, hit-stop or not. Not body: dormant (the
## entrance), the blink's gone ticks (nothing of him is drawn: gone_f, 6 a blink), kill (the death playing), spare, done.
var r64_contact: R64Contact = R64Contact.new(&"headmaster")
var r64_touch_f: int = -1  ## Engine physics frame of the last touch that cost HP (the stage labels that hurt "contact")
var _r64_touching: bool = false
# R64H end


static func data() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = v as Dictionary if v is Dictionary else {}
	# R63H begin
	if R63Scope.boss_wh() and _data.has("r63"):
		if _r63_data.is_empty():
			_r63_data = R63BossData.merged(_data, _data["r63"] as Dictionary)
		return _r63_data  # Run 63 H (B4): the row's numbers ("r63": gaps, walk, the moves it adds or retires) over Run 62's
	# R63H end
	return _data


# R60S begin
static var _sfx_script: Script = null


## Lane S's one-liner (`R60Sfx.play(id)`), asked by path so the fight never depends on the sound lane's file.
static func sfx(id: StringName) -> void:
	if _sfx_script == null and ResourceLoader.exists(SFX_PATH):
		_sfx_script = load(SFX_PATH) as Script
	if _sfx_script != null:
		_sfx_script.call(&"play", id)
# R60S end


static func reset_for_test() -> void:
	_data = {}
	# R63H begin
	_r63_data = {}
	R63Hex.reset_for_test()
	# R63H end
	data_override = {}
	max_hp_override = -1
	force_standin = false


func _ready() -> void:
	add_to_group(&"bosses")
	add_to_group(&"r59_boss")
	collision_layer = 0
	collision_mask = 0
	set_state(&"dormant")
	rng.seed = int(data().get("seed", 59))
	health.name = "Health"
	health.max_hp = max_hp_override if max_hp_override > 0 else int(data().get("max_hp", 320))
	# R64H begin
	if R64Contact.on() and max_hp_override <= 0:
		health.max_hp = maxi(1, roundi(float(health.max_hp) * r64_hp_mult()))  # the body's cost paid by the bar (the brief: HP comes down to keep the band)
	# R64H end
	health.floor_hp = int(data().get("plea_hp", 1))
	add_child(health)
	health.hp = health.max_hp
	art = _new_art()
	art.name = "Art"
	add_child(art)
	if ResourceLoader.exists(MARK_ART_PATH):
		mark_art = load(MARK_ART_PATH) as Script
	fx.name = "Fx"
	fx.top_level = true
	fx.z_as_relative = false
	fx.z_index = 6
	fx.draw.connect(_draw_fx)
	add_child(fx)
	body_box.name = "BodyBox"
	body_box.team = &"enemy"
	body_box.actor = self
	body_box.on_hit = _on_hit
	body_box.enabled = false
	add_child(body_box)
	_place_box()
	Events.hero_hurt.connect(_on_hero_hurt)
	# R63H begin
	var hl: Array = (data().get("r63_hex", {}) as Dictionary).get("lines", []) as Array
	if not hl.is_empty():
		_r63_hex_lines.clear()
		for l: Variant in hl:
			_r63_hex_lines.append(float(l))
	# R63H end


## D's rig when its file is there (and the stand-in is not forced), else the Rime Cantor's drawings.
static func _new_art() -> R59StandinArt:
	if not force_standin and ResourceLoader.exists(RIG_PATH):
		var sc: GDScript = load(RIG_PATH) as GDScript
		if sc != null and sc.can_instantiate():
			var a: R59StandinArt = sc.new() as R59StandinArt
			if a != null:
				return a
	return R59StandinArt.new()


func setup(a: Node, h: Hero) -> void:
	arena = a
	hero = h
	if a != null:
		var fy: Variant = a.get(&"floor_y")
		if fy != null:
			floor_y = float(fy)
		var hl: Variant = a.get(&"hall")
		if hl is Vector2:
			hall = hl as Vector2
	position.y = floor_y


func _find_hero() -> void:
	if hero != null and is_instance_valid(hero):
		return
	var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
	hero = hs[0] as Hero if not hs.is_empty() else null


## The fight starts (the arena's entrance ends; a stage calls it directly).
func begin_fight() -> void:
	if started:
		return
	_find_hero()
	started = true
	set_state(&"idle")
	gap_f = int(data().get("first_gap_f", 60))
	body_box.enabled = true
	fight_started.emit()


## A re-entry after the fight (the corridor): he lies or kneels as the fight left him.
func set_done(res: StringName) -> void:
	result = res
	started = true
	set_state(&"done")
	body_box.enabled = false
	_pose(&"death" if res == &"killed" else &"plea")
	pose_t = 999
	if res == &"killed":
		visible = false  # BossDeath's dither took him: nothing stays
	else:
		art.set_dim(0.4)


# ------------------------------------------------------------------ the hook contract's readers
func drawn_pose() -> StringName:
	return art.drawn_pose()


func danger_marks() -> Array[Dictionary]:
	return _marks.duplicate()


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


func is_over() -> bool:
	return state in TERMINAL


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	_find_hero()
	# R63H begin
	R63Hex.tick(self)  # the seal's 12 s run on his own tick (a frozen or gone Headmaster stops it)
	# R63H end
	state_f += 1
	since_hero_hit += 1
	if hero != null and absf(hero.global_position.x - global_position.x) < float(data().get("hug_px", 60)) and state in [&"idle", &"move"]:
		hug_f += 1
	else:
		hug_f = 0
	_marks.clear()
	_tick_shots()
	match state:
		&"dormant":
			_pose(&"stand")
		&"idle":
			_tick_idle()
		&"move":
			move_t += 1
			if _tick_move(move_t):
				_end_move()
		&"parried":
			_pose(&"parried")
			pose_t = state_f
			if state_f >= int(data().get("parried_f", 60)):
				set_state(&"idle")
				if beat_pending:
					_begin_beat()  # H3: the 50 % beat comes after the parried stagger, never instead of it
		&"release":
			_pose(&"kneel")  # the 50 % beat: Desire's power let through; no tell, hits land
			pose_t = state_f
			if state_f >= int(data().get("release_f", 60)):
				set_state(&"idle")
				gap_f = int((data().get("gap_f", [60, 44]) as Array)[1])
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	_place_box()
	var sp: int = int(_mv.get("span", 0)) if state == &"move" else 0
	if state == &"release":
		sp = int(data().get("release_f", 60))
	elif state == &"parried":
		sp = int(data().get("parried_f", 60))
	art.set_pose(pose_id, pose_t, sp)
	art.set_facing(facing)
	art.visible = not _gone
	pose_t += 1
	fx.queue_redraw()


func _pose(p: StringName) -> void:
	if p != pose_id:
		pose_id = p
		pose_t = 0


# R64H begin
## The row's HP: lane B's block (data/bosses/r64_contact.json "headmaster" hp_mult) x this boss's own "r64_hp_mult" (H's reading knob).
static func r64_hp_mult() -> float:
	return float(R64Contact.cfg(&"headmaster").get("hp_mult", 1.0)) * float(data().get("r64_hp_mult", 1.0))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	r64_contact_tick()  # every frame, hit-stop or not (Actor skips _tick while hit-stopped: the body must not)


## Is the body live this frame (every state of the fight but the entrance, the blink's gone ticks, the death, the spare and the end).
func r64_body_live() -> bool:
	return started and not _gone and state not in [&"dormant", &"kill", &"spare", &"done"]


## The body this frame (world rects): his drawn robe and head inside the drawing's body box (never the crook).
func r64_body_parts() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not r64_body_live() or art == null:
		return out
	var br: Rect2 = art.body_rect()
	out.append_array(R64HBody.parts(art, br))
	if out.is_empty():
		out.append(br.grow(-4.0))  # nothing read (an image the reader cannot open): the body box less 4 px
	return out


func r64_contact_tick() -> void:
	if not R64Contact.on() or hero == null or not is_instance_valid(hero):
		return
	_r64_touching = true
	var hit: bool = r64_contact.tick(hero, r64_body_parts())
	_r64_touching = false
	if hit:
		r64_touch_f = Engine.get_physics_frames()
		since_hero_hit = 0
# R64H end


func _face_hero() -> void:
	if hero != null and absf(hero.global_position.x - global_position.x) > 8.0:
		facing = 1 if hero.global_position.x > global_position.x else -1


## Between moves: he faces the hero and walks into his range band (data "range_px"), inside the hall; a move starts when the gap has run out.
func _tick_idle() -> void:
	_face_hero()
	if hero == null:
		_pose(&"stand")
		return
	# R63H begin
	if _r63_hex_due > 0 and R63Scope.boss_wh():
		_r63_hex_due -= 1
		_begin_move(&"hex")  # the hex comes at once after a crossed line (no gap): it is a spell, not an attack (it never hurts)
		if not _last_moves.is_empty() and _last_moves[-1] == &"hex":
			_last_moves.pop_back()  # like the blink: never counted in "never a third repeat"
		return
	# R63H end
	var band: Array = data().get("range_px", [140, 260]) as Array
	var d: float = absf(hero.global_position.x - global_position.x)
	var sp: float = float((data().get("walk_px_f", [1.2, 1.6]) as Array)[clampi(phase - 1, 0, 1)])
	var dir: float = 0.0
	if d > float(band[1]):
		dir = signf(hero.global_position.x - global_position.x)
	elif d < float(band[0]) * 0.6:
		dir = -signf(hero.global_position.x - global_position.x)
	if gap_f <= 0 and dir == 0.0 and available_moves().is_empty():
		# C1 (the critic): no move fits from here (a gallery at dx 84-120, two crooks already): walk to "fit_px" from him, away first (toward when
		# a wall is behind); after "no_move_blink_f" ticks the blink takes him there (available_moves lets it)
		no_move_f += 1
		var away: float = signf(global_position.x - hero.global_position.x)
		if away == 0.0:
			away = 1.0
		var fit: float = float(data().get("fit_px", 200))
		var want: float = hero.global_position.x + away * fit
		if want < hall.x + 48.0 or want > hall.y - 48.0:
			want = hero.global_position.x - away * fit
		if absf(want - global_position.x) > 4.0:
			dir = signf(want - global_position.x)
	elif gap_f <= 0:
		no_move_f = 0
	if dir != 0.0:
		var nx: float = clampf(global_position.x + dir * sp, hall.x + 48.0, hall.y - 48.0)
		if absf(nx - global_position.x) > 0.01:
			global_position.x = nx
			_pose(&"walk")
		else:
			_pose(&"stand")
	else:
		_pose(&"stand")
	gap_f -= 1
	if gap_f > 0 or since_hero_hit < int(data().get("hit_quiet_f", 45)) or _shot_quiet():
		return
	var id: StringName = _pick_move()
	if id != &"":
		_begin_move(id)


static func move_data(id: StringName) -> Dictionary:
	return (data().get("moves", {}) as Dictionary).get(String(id), {}) as Dictionary


## The moves he may start now (section 4): by phase, by where the hero stands (the crook only close and on his floor; the lantern at range),
## the gold question only while no seed of his flies; never a third repeat.
func available_moves() -> Array[StringName]:
	var out: Array[StringName] = []
	if hero == null:
		return out
	var dx: float = absf(hero.global_position.x - global_position.x)
	var on_floor: bool = absf(hero.global_position.y - floor_y) < 40.0
	for k: Variant in (data().get("moves", {}) as Dictionary).keys():
		var id: StringName = StringName(String(k))
		var d: Dictionary = move_data(id)
		var in_phase: bool = false
		for ph: Variant in (d.get("phases", [1, 2]) as Array):
			in_phase = in_phase or int(ph) == phase  # JSON numbers are floats: Array.has(int) would never match
		if not in_phase:
			continue
		if d.has("near_px") and not (dx <= float(d["near_px"]) and on_floor):
			continue
		if d.has("band_px"):
			var b: Array = d["band_px"] as Array
			if dx < float(b[0]) or hero.global_position.distance_to(global_position) > float(b[1]):
				continue
		if id == &"gold_question" and _seed != null and is_instance_valid(_seed):
			continue
		if bool(d.get("needs_floor", false)) and not on_floor:
			continue
		if id == &"blink_step" and not (hug_f >= int(d.get("hug_after_f", 90)) or dx > float(d.get("far_px", 420)) or no_move_f >= int(d.get("no_move_blink_f", 40))):
			continue  # movement, not an attack: the answer to hugging him, or the way back into range
		if id == &"blink_step" and tick - _blink_tick < 60:
			continue
		if id == &"blink_step" and tick - _blink_tick < int(d.get("cool_f", 300)) and no_move_f < int(d.get("no_move_blink_f", 40)):
			continue  # one blink in cool_f ticks (the hugging answer is a beat, not a loop); C1's no-move blink is never held back
		if _last_moves.size() >= 2 and _last_moves[-1] == id and _last_moves[-2] == id:
			continue
		if (phase == 1 and bool(d.get("p1_no_twice", false)) or bool(d.get("no_twice", false))) and not _last_moves.is_empty() and _last_moves[-1] == id:
			continue  # readings 1-2: never two crooks back to back (P1, then both phases): he steps away or blinks (C1), then another move
		out.append(id)
	return out


## A weighted draw (data "moves".<id>."weight"); a hero on a gallery makes the anti-perch rain likelier (P2); a blink that fits goes first.
func _pick_move() -> StringName:
	var av: Array[StringName] = available_moves()
	if av.is_empty():
		return &""
	if av.has(&"blink_step"):
		return &"blink_step"
	if av.size() > 1 and not _last_moves.is_empty() and av.has(_last_moves[-1]) and phase == 1:
		av.erase(_last_moves[-1])  # P1: never the same move twice in a row while another fits
	var perched: bool = hero != null and hero.global_position.y < floor_y - 40.0
	var total: float = 0.0
	var ws: Array[float] = []
	for id: StringName in av:
		var w: float = float(move_data(id).get("weight_p2", move_data(id).get("weight", 1.0))) if phase == 2 else float(move_data(id).get("weight", 1.0))
		if perched:
			w *= float(move_data(id).get("perch_x", 1.0))
		ws.append(w)
		total += w
	var r: float = rng.randf() * total
	for i: int in av.size():
		r -= ws[i]
		if r <= 0.0:
			return av[i]
	return av[av.size() - 1]


func _begin_move(id: StringName) -> void:
	move_id = id
	move_t = 0
	_mv = {"facing": facing}
	_hit_marked.clear()
	if id != &"blink_step":  # a blink is movement: it never resets "never a third repeat" (crook, crook, blink, crook was a crook string)
		_last_moves.append(id)
	if _last_moves.size() > 4:
		_last_moves.pop_front()
	set_state(&"move")
	move_log.append({"id": String(id), "start": Engine.get_physics_frames(), "tell_f": int(move_data(id).get("tell_f", 0)), "phase": phase})
	move_started.emit(id)
	Events.boss_move_started.emit(self, id)


func _end_move() -> void:
	var was: StringName = move_id
	move_id = &""
	move_t = 0
	_gone = false
	set_state(&"idle")
	gap_f = int((data().get("gap_f", [60, 44]) as Array)[clampi(phase - 1, 0, 1)])
	var after: Array = move_data(was).get("after_gap_f", []) as Array
	if not after.is_empty():
		gap_f = int(after[clampi(phase - 1, 0, after.size() - 1)])  # P2's string: a blink is followed by a move (its full tell) after 8 ticks
		if phase == 2:
			_string_left = int(data().get("p2_string_moves", 0))  # reading 3 (the lead's lever a): the move after the blink is followed by one more at a short gap
	elif _string_left > 0:
		_string_left -= 1
		gap_f = int(data().get("p2_string_gap_f", 16))
	elif phase == 2 and not _paired and rng.randf() < float(data().get("p2_pair_chance", 0.0)):
		_paired = true  # the lead's lever b (03:53): in P2 a second move may follow ANY move at 16 ticks (each with its full tell)
		gap_f = int(data().get("p2_string_gap_f", 16))
	else:
		_paired = false
	if beat_pending:
		_begin_beat()


## One tick of the current move; true when it is over.
func _tick_move(t: int) -> bool:
	match move_id:
		&"crook_sweep":
			return _mv_crook_sweep(t)
		&"lantern_motes":
			return _mv_lantern_motes(t)
		&"gold_question":
			return _mv_gold_question(t)
		&"blink_step":
			return _mv_blink_step(t)
		&"ichor_rain":
			return _mv_ichor_rain(t)
		&"hall_sweep":
			return _mv_hall_sweep(t)
		# R63H begin
		&"hex":
			return _mv_r63_hex(t)
		&"crook_turn":
			return _mv_r63_crook_turn(t)
		&"lantern_lines":
			return _mv_r63_lantern_lines(t)
		# R63H end
	return true


# ------------------------------------------------------------------ the three grey-box moves (section 4; numbers in data "moves")
# R63H begin
## The HEX (B4): a 40-tick tell (the overhead raise; a crimson sigil drawn over the hero's head; the HUD blinks what it will seal), then one of
## double jump / grapple / special sealed for 12 s (R63Hex), then a short recovery. It never hurts and draws no danger mark; blows on him land.
func _mv_r63_hex(t: int) -> bool:
	var d: Dictionary = data().get("r63_hex", {}) as Dictionary
	var tell: int = int(d.get("tell_f", R63Hex.TELL_F))
	var rec: int = int(d.get("rec_f", 24))
	if t == 1:
		_r63_hex_kind = R63Hex.pick(rng, _r63_owned(), _r63_hex_used)
		_r63_hex_used.append(_r63_hex_kind)
		if _r63_hex_kind != &"":
			R63Hex.tell(self, _r63_hex_kind)
		sfx(&"boss_tell")
	if t < tell:
		_pose(&"raise")
		pose_t = t
		_mv["span"] = tell
		return false
	if t == tell and _r63_hex_kind != &"":
		R63Hex.seal(self, _r63_hex_kind, int(d.get("seal_f", R63Hex.SEAL_F)))
		hex_sealed.emit(_r63_hex_kind)
		if _r63_hex_kind == &"grapple" and hero != null and hero.grapple != null:
			hero.grapple.cancel(&"hex")  # the critic's H3: a rope held when it seals lets go (no hanging out the seal)
		Events.camera_shake.emit(2, 6)
	_pose(&"cast_rec")
	pose_t = t - tell
	_mv["span"] = rec
	return t >= tell + rec


## B4's first redesigned attack (docs/goal63/MOMENTS_headmaster.md s. 3c-1): the crook sweeps in FRONT (live 46..53, as Run 62's crook), then he turns
## and sweeps BEHIND (live 64..71). Both arcs are drawn from tick 8 (two solid crimson marks, the same `sweep` shape the reader names), so the read is
## "front then back": jump twice, or leave the 110 px. One hit a move. It answers standing at his back (the `behind` cheese).
func _mv_r63_crook_turn(t: int) -> bool:
	var d: Dictionary = move_data(&"crook_turn")
	var tell: int = int(d.get("tell_f", 46))
	var live: int = int(d.get("live_f", 8))
	var back_at: int = int(d.get("back_live_at", 64))
	var rec: int = int(d.get("rec_f", 34))
	var mark: int = int(d.get("mark_f", 8))
	if t < mark:
		_face_hero()
		_mv["facing"] = facing
	var f0: int = int(_mv.get("facing", facing))
	var reach: float = float(d.get("reach_px", 110))
	var h: float = float(d.get("height_px", 32))
	var front: Rect2 = Rect2(global_position.x if f0 > 0 else global_position.x - reach, floor_y - h, reach, h)
	var back: Rect2 = Rect2(global_position.x - reach if f0 > 0 else global_position.x, floor_y - h, reach, h)
	var front_live: bool = t >= tell and t < tell + live
	var back_live: bool = t >= back_at and t < back_at + live
	if t >= mark and t < tell:
		_warn(front, &"sweep")
		_marks[-1]["dir"] = f0
	if front_live:
		_hurt(front, &"sweep", int(d.get("damage", 1)))
		_marks[-1]["dir"] = f0
	if t >= mark and t < back_at:
		_warn(back, &"sweep")
		_marks[-1]["dir"] = -f0
	if back_live:
		_hurt(back, &"sweep", int(d.get("damage", 1)))
		_marks[-1]["dir"] = -f0
	if t == tell or t == back_at:
		sfx(&"boss_strike")
	if t < tell:
		facing = f0
		_pose(&"reap")
		pose_t = t
		_mv["span"] = tell
	elif front_live:
		facing = f0
		_pose(&"reap_strike")
		pose_t = t - tell
		_mv["span"] = live
	elif t < back_at:
		facing = -f0  # he turns: the crook winds behind his hip again, the other way
		_pose(&"reap")
		pose_t = t - tell - live
		_mv["span"] = back_at - tell - live
	elif back_live:
		facing = -f0
		_pose(&"reap_strike")
		pose_t = t - back_at
		_mv["span"] = live
	else:
		facing = -f0
		_pose(&"sweep_rec")
		pose_t = t - back_at - live
		_mv["span"] = rec
	return t >= back_at + live + rec


## B4's second redesigned attack (docs/goal63/MOMENTS_headmaster.md s. 3v2 H1): LANTERN LINES. He lifts the crimson lantern (the motes' cast); on the
## lock (tick 20) 3 (P2: 5) motes hang 80 px over their own floor spots, 64 px apart centre to centre round where the hero stands (24 px columns: 40 px of
## clear floor between), each column drawn from its mote to the floor; from tick 50 they drop STRAIGHT DOWN one by one, nearest him first, 10 ticks apart,
## 4 px a tick. The read is "stand in a gap": the columns are the rain's own shape (`column_warn`), so the reader names it as the rain he knows.
func _mv_r63_lantern_lines(t: int) -> bool:
	var d: Dictionary = move_data(&"lantern_lines")
	var lock: int = int(d.get("lock_f", 20))
	var first: int = int(d.get("drop_f", 50))
	var every: int = int(d.get("every_f", 10))
	var hang: float = float(d.get("hang_px", 80))
	var w: float = float(d.get("w_px", 24))
	var rec: int = int(d.get("rec_f", 30))
	var n: int = int((d.get("count", [3, 5]) as Array)[clampi(phase - 1, 0, 1)])
	if t <= lock:
		_face_hero()
	if t == lock and hero != null:
		var gap: float = float(d.get("gap_px", 64))
		var hx: float = hero.global_position.x
		var gy: float = floor_y
		if hero.is_on_floor() and hero.global_position.y < floor_y - 40.0:
			gy = hero.global_position.y  # he stands on a gallery: the spots are on its top
		var spots: Array[Vector2] = []
		for i: int in n:
			var off: float = (float(i) - float(n - 1) * 0.5) * gap
			spots.append(Vector2(clampf(hx + off, hall.x + w, hall.y - w), gy))
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return absf(a.x - global_position.x) < absf(b.x - global_position.x))
		_mv["spots"] = spots
	if t < first + every * n:
		_pose(&"cast_red")
		pose_t = mini(t, int(d.get("tell_f", 42)))
		_mv["span"] = first
	var sp: Array = _mv.get("spots", []) as Array
	for i: int in sp.size():
		var s: Vector2 = sp[i] as Vector2
		var drop_at: int = first + every * i
		if t < drop_at:
			_warn(Rect2(s.x - w * 0.5, s.y - hang, w, hang), &"column_warn")  # the mote's column to the floor (solid, the rain's shape)
		elif t == drop_at:
			var bounds: Rect2 = Rect2(hall.x, 0.0, hall.y - hall.x, floor_y + 8.0)
			var shot: WarnedShot = WarnedShot.spawn(get_parent(), Vector2(s.x, s.y - hang), Vector2(0.0, float(d.get("speed_px_f", 4.0))), 0.0, int(d.get("warn_f", 2)), int(d.get("damage", 1)), self, s.y, bounds)
			shot.life_f = int(d.get("warn_f", 2)) + int(hang / float(d.get("speed_px_f", 4.0))) + 1
			shot.set_meta(&"r60b_move", &"lantern_lines")
			_shots.append({"node": shot, "born": tick})
			sfx(&"boss_mote")
	if t < first + every * n:
		return false
	_pose(&"cast_rec")
	pose_t = t - first - every * n
	_mv["span"] = rec
	return t >= first + every * n + rec


## What the hex can seal: the moves he has now (the special always; the double jump and the grapple when he owns them).
func _r63_owned() -> Array[StringName]:
	var out: Array[StringName] = [&"special"]
	if hero == null:
		return out
	if hero.air_jump_max() > 0:
		out.append(&"double_jump")
	if hero.grapple != null and hero.grapple.enabled():
		out.append(&"grapple")
	return out


## Over the hero's head: during the tell a crimson ring closing round what it will seal, during the seal the sealed thing's icon crossed and a bar of
## the time left (K's HUD slot counts the seconds; no digit here: the walk's damage-digit check). Whole pixels, no translucency.
func _r63_draw_hex() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var c: Vector2 = (hero.global_position + Vector2(0.0, -66.0)).round()
	var what: StringName = R63Hex.sealed()
	if state == &"move" and move_id == &"hex" and R63Hex.telling() != &"":
		var steps: int = 64
		var n: int = clampi(steps * move_t / maxi(1, R63Hex.TELL_F), 1, steps)  # a solid crimson ring closing over his head as the tell runs (never dotted)
		for i: int in n:
			var a: float = TAU * float(i) / float(steps) - PI * 0.5
			fx.draw_rect(Rect2((c + Vector2(cos(a), sin(a)) * 10.0).round(), Vector2(1.0, 1.0)), HEX_HI, true)
		_r63_icon(c, R63Hex.telling(), (move_t / 4) % 2 == 0)
		return
	if what == &"":
		return
	_r63_icon(c, what, true)
	for i: int in 9:  # the cross: two crimson diagonals over the icon
		fx.draw_rect(Rect2(c.x - 5.0 + float(i), c.y - 5.0 + float(i), 2.0, 1.0), HEX_HI, true)
		fx.draw_rect(Rect2(c.x + 3.0 - float(i), c.y - 5.0 + float(i), 2.0, 1.0), HEX_HI, true)
	var w: float = roundf(16.0 * float(R63Hex.left_f()) / float(R63Hex.SEAL_F))  # what is left: a 16 px crimson bar under the icon (no digit: the HUD counts)
	fx.draw_rect(Rect2(c.x - 8.0, c.y + 7.0, 16.0, 2.0), HEX_LO, true)
	fx.draw_rect(Rect2(c.x - 8.0, c.y + 7.0, w, 2.0), HEX_HI, true)


## A 9 x 9 icon of the thing: DOUBLE JUMP two chevrons, GRAPPLE a hook, SPECIAL a four-point star (opal; dim when `lit` is false).
func _r63_icon(c: Vector2, what: StringName, lit: bool) -> void:
	var col: Color = OPAL if lit else OPAL_LO
	var px: Array[Vector2i] = []
	match what:
		&"double_jump":
			for i: int in 4:
				px.append(Vector2i(-i, -1 + i))
				px.append(Vector2i(i, -1 + i))
				px.append(Vector2i(-i, -4 + i))
				px.append(Vector2i(i, -4 + i))
		&"grapple":
			for y: int in range(-4, 3):
				px.append(Vector2i(0, y))
			px.append_array([Vector2i(-1, 3), Vector2i(-2, 2), Vector2i(-3, 1), Vector2i(1, 3), Vector2i(2, 2), Vector2i(3, 1), Vector2i(-1, -4), Vector2i(1, -4)])
		_:
			for i: int in range(-4, 5):
				px.append(Vector2i(i, 0))
				px.append(Vector2i(0, i))
			px.append_array([Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)])
	for p: Vector2i in px:
		fx.draw_rect(Rect2(c.x + float(p.x), c.y + float(p.y), 1.0, 1.0), col, true)
# R63H end


func _hurt(rect: Rect2, shape: StringName, dmg: int = 1) -> bool:
	_marks.append({"rect": rect, "kind": &"red", "stage": &"live", "shape": shape, "src": move_id})
	if hero == null:
		return false
	var kx: Vector2 = Vector2(160.0 if hero.global_position.x >= rect.get_center().x else -160.0, -120.0)
	var landed: bool = ForestHazards.hit_hero(get_tree(), rect, self, dmg, rect.get_center(), kx, _hit_marked, false, null)
	if landed:
		since_hero_hit = 0  # the hit is logged in ONE place for every source (_on_hero_hurt: the critic's C2)
	return landed


func _warn(rect: Rect2, shape: StringName, gold: bool = false) -> void:
	_marks.append({"rect": rect, "kind": &"gold" if gold else &"red", "stage": &"warn", "shape": shape, "src": move_id})


## Where the drawn lantern is now: the body's own answer (art.lantern_local(): px from his feet facing right, at the drawing shown now).
func lantern_pos() -> Vector2:
	var l: Vector2 = art.lantern_local()
	return global_position + Vector2(l.x * float(facing), l.y)


## The crook sweep: he raises the crook (the tell, its drawings spread evenly), the arc's crimson outline on the floor in front of him from tick 8
## (his facing fixed there), then the low arc (0..32 px high, 110 px ahead) live for 8 ticks, then the recovery. Jump it, or step behind him.
func _mv_crook_sweep(t: int) -> bool:
	var d: Dictionary = move_data(&"crook_sweep")
	var tell: int = int(d.get("tell_f", 46))
	var live: int = int(d.get("live_f", 8))
	var rec: int = int(d.get("rec_f", 34))
	if t < int(d.get("mark_f", 8)):
		_face_hero()
		_mv["facing"] = facing
	facing = int(_mv.get("facing", facing))
	var reach: float = float(d.get("reach_px", 110))
	var h: float = float(d.get("height_px", 32))
	var x0: float = global_position.x if facing > 0 else global_position.x - reach
	var arc: Rect2 = Rect2(x0, floor_y - h, reach, h)
	if t < tell:
		_pose(&"reap")  # the lead's ruling (01:45): the crook pulled back LOW behind his hip: the drawing says "jump it" (hall_sweep's is the overhead raise)
		pose_t = t
		_mv["span"] = tell
		if t >= int(d.get("mark_f", 8)):
			_warn(arc, &"sweep")
			# R61B begin
			_marks[-1]["dir"] = facing  # NEXT 9: D's drawn arc is drawn facing right; flipped when he faces left
			# R61B end
		return false
	if t == tell:
		sfx(&"boss_strike")  # R60S
	if t < tell + live:
		_pose(&"reap_strike")
		pose_t = t - tell
		_mv["span"] = live
		_hurt(arc, &"sweep", int(d.get("damage", 1)))
		# R61B begin
		for i: int in range(_marks.size() - 1, -1, -1):
			if _marks[i].get("shape", &"") == &"sweep" and _marks[i].get("stage", &"") == &"live":
				_marks[i]["dir"] = facing
				break
		# R61B end
		return false
	_pose(&"sweep_rec")
	pose_t = t - tell - live
	_mv["span"] = rec
	return t >= tell + live + rec


## The lantern motes: he lifts the lantern (its gold recoloured crimson: never gold on this move), a crimson glint at the lantern from tick 8,
## the aim fixed on where he stands at tick 20, then 3 (P2: 5) slow crimson motes (WarnedShot: its own 14-tick spawn flash and its solid line)
## from tick 42, 10 ticks apart, 2 px a tick, each dying at the seals, the walls or 420 px.
func _mv_lantern_motes(t: int) -> bool:
	var d: Dictionary = move_data(&"lantern_motes")
	var tell: int = int(d.get("tell_f", 42))
	var n: int = int((d.get("count", [3, 5]) as Array)[clampi(phase - 1, 0, 1)])
	var every: int = int(d.get("every_f", 10))
	var strike: int = int(d.get("strike_f", 8))
	var rec: int = int(d.get("rec_f", 30))
	var last_fire: int = tell + every * (n - 1)
	if t <= int(d.get("lock_f", 20)):
		_face_hero()
		if hero != null:
			# readings 1-2: the lock LEADS a hero by his speed over the shots' wait + flight (cap lead_max_px), never nearer than lead_min_px in front of
			# the lantern: running in at full speed meets the volley; stopping, a step back or a hop dodges (each shot still waits warn_f at the lantern)
			var lead: float = clampf(hero.velocity.x / 60.0 * float(d.get("lead_f", 14)), -float(d.get("lead_max_px", 48)), float(d.get("lead_max_px", 48)))
			var ax: float = hero.global_position.x + lead
			var lx: float = global_position.x + float(facing) * float(d.get("lead_min_px", 40))
			if float(facing) * (ax - lx) < 0.0:
				ax = lx
			_mv["aim"] = Vector2(ax, hero.global_position.y - 24.0)
	if _lowered(t, d, rec):
		return t >= int(_mv["lowered"]) + rec
	if t < tell:
		_pose(&"cast_red")
		pose_t = t
		_mv["span"] = tell
		if t >= int(d.get("mark_f", 8)):
			_warn(Rect2(lantern_pos() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), &"glint")
		return false
	if t <= last_fire and (t - tell) % every == 0:
		_fire_mote(d, (t - tell) / every, n)
	var rel: int = maxi(strike, every)
	if t < last_fire + rel:
		_pose(&"release_red")  # B1: one thrust a shot (its drawings over `every` ticks), never one drawing held through the volley
		pose_t = (t - tell) % rel
		if t - tell >= every * n - every:
			pose_t = t - last_fire
		_mv["span"] = rel
		return false
	_pose(&"cast_rec")
	pose_t = t - last_fire - rel
	_mv["span"] = rec
	return t >= last_fire + rel + rec


## Run 60 B (the 6-fight look, 02:10): a lantern move whose target has come inside "lower_px" by the lock (he walked in under the lantern) is
## LOWERED: the lantern comes down (cast_rec), no shot. Point-blank shots spawned inside his body with only their 14-tick flash: no read can
## answer that, and hugging him already meets the crook and the blink.
func _lowered(t: int, d: Dictionary, rec: int) -> bool:
	if _mv.has("lowered"):
		_pose(&"cast_rec")
		pose_t = t - int(_mv["lowered"])
		_mv["span"] = rec
		return true
	if t == int(d.get("lock_f", 20)) and hero != null and absf(hero.global_position.x - global_position.x) < float(d.get("lower_px", 80)):
		_mv["lowered"] = t
		_pose(&"cast_rec")
		pose_t = 0
		_mv["span"] = rec
		return true
	return false


## Shot i of n: P1 down the locked line; with more than 3 (P2) a small fan round it (data "fan_deg" a step: one step no longer dodges the whole volley).
func _fire_mote(d: Dictionary, i: int = 0, n: int = 1) -> void:
	var from: Vector2 = lantern_pos()
	var aim: Vector2 = _mv.get("aim", from + Vector2(float(facing) * 100.0, 0.0)) as Vector2
	var dir: Vector2 = (aim - from).normalized() if aim.distance_to(from) > 1.0 else Vector2(float(facing), 0.0)
	if n > 3:
		var fan: Array = d.get("fan_deg", [0, 0, 0, 0, 0]) as Array
		if i < fan.size():
			dir = dir.rotated(deg_to_rad(float(fan[i])))
	var sp: float = float(d.get("speed_px_f", 2.0))
	var warn: int = int(d.get("warn_f", 14))
	var bounds: Rect2 = Rect2(hall.x, 0.0, hall.y - hall.x, floor_y + 8.0)
	var s: WarnedShot = WarnedShot.spawn(get_parent(), from, dir * sp, 0.0, warn, int(d.get("damage", 1)), self, floor_y, bounds)
	s.life_f = warn + int(float(d.get("range_px", 420)) / sp)
	s.set_meta(&"r60b_move", &"lantern_motes")
	sfx(&"boss_mote")  # R60S (S's gate caps it at 3 a second)  # C2: a hit by this shot is logged under its own move, whatever he does by then
	_shots.append({"node": s, "born": tick})


## The gold question: he lifts the lantern, it kindles GOLD from tick 12 (the only gold of the fight), and at tick 42 ONE slow gold seed crawls at
## where he stood (the Gold Bloom's seed: a perfect parry sends it home: 16 to the bar and he staggers 60 ticks, every blow x2). This lane keeps
## the seed honest (the critic's finding 7): its path ends at 420 px or before a seal and it is gone the tick it gets there (no gold left lying).
func _mv_gold_question(t: int) -> bool:
	var d: Dictionary = move_data(&"gold_question")
	var tell: int = int(d.get("tell_f", 42))
	var strike: int = int(d.get("strike_f", 8))
	var rec: int = int(d.get("rec_f", 30))
	if t <= 20:
		_face_hero()
		if hero != null:
			_mv["aim"] = hero.global_position + Vector2(0.0, -24.0)
	if _lowered(t, d, rec):
		return t >= int(_mv["lowered"]) + rec
	if t < tell:
		_pose(&"cast")
		pose_t = t
		_mv["span"] = tell
		if t >= int(d.get("gold_from_f", 12)):
			_warn(Rect2(lantern_pos() - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), &"glint", true)
		return false
	if t == tell:
		_throw_seed(d)
	if t < tell + strike:
		_pose(&"release")  # B2: the gold release's own drawings (no crimson: the stand-in plays the cast's last two drawings, D draws its own)
		pose_t = t - tell
		_mv["span"] = strike
		return false
	_pose(&"cast_rec")
	pose_t = t - tell - strike
	_mv["span"] = rec
	return t >= tell + strike + rec


func _throw_seed(d: Dictionary) -> void:
	var from: Vector2 = lantern_pos()
	var aim: Vector2 = _mv.get("aim", from + Vector2(float(facing) * 100.0, 0.0)) as Vector2
	var dir: Vector2 = (aim - from).normalized() if aim.distance_to(from) > 1.0 else Vector2(float(facing), 0.0)
	var reach: float = float(d.get("range_px", 420))
	if dir.x > 0.01:
		reach = minf(reach, (hall.y - 8.0 - from.x) / dir.x)
	elif dir.x < -0.01:
		reach = minf(reach, (from.x - hall.x - 8.0) / -dir.x)
	if dir.y > 0.01:
		reach = minf(reach, (floor_y - 4.0 - from.y) / dir.y)
	reach = maxf(24.0, reach)
	_seed = GoldSeed.spawn(get_parent(), from, from + dir * reach, 0, int(d.get("damage", 1)), self, returned_dmg())
	_seed.set_meta(&"r60b_move", &"gold_question")
	sfx(&"boss_gold_chime")  # R60S
	_seed_born = tick


## The seed's owner calls (GoldSeed): a parry sends it home; home, it is a blow on him and he staggers (every blow x2 while he does).
# ------------------------------------------------------------------ Run 60 B: the paper's three moves (X4; docs/goal60/BOSS_FIGHT_PLAN.md section 1)
## blink_step (P1 + P2, movement, never a hit): the `blink` drawings fold him out (12), nothing of him is drawn for 6 ticks (the hurtbox off exactly
## then), the drawings reversed bring him back (12) 160..240 px from the hero, on the floor, inside the hall, never on him. Where he returns is shown
## from tick 0 by a floor mark of kind `move` (opal / white: not danger, never live). In P2 a move follows after 8 ticks (data "after_gap_f").
func _mv_blink_step(t: int) -> bool:
	var d: Dictionary = move_data(&"blink_step")
	var out_f: int = int(d.get("out_f", 12))
	var gone_f: int = int(d.get("gone_f", 6))
	var in_f: int = int(d.get("in_f", 12))
	if t == 1:
		_mv["to"] = _blink_spot(d)
		blinks += 1
		_blink_tick = tick
	var to: float = float(_mv.get("to", global_position.x))
	var mw: float = float(d.get("mark_w", 32))
	_marks.append({"rect": Rect2(to - mw * 0.5, floor_y - 6.0, mw, 6.0), "kind": &"move", "stage": &"warn", "shape": &"blink", "src": &"blink_step"})
	if t <= out_f:
		_gone = false
		_pose(&"blink")
		pose_t = mini(t - 1, out_f - 1)
		_mv["span"] = out_f
		return false
	if t <= out_f + gone_f:
		_gone = true
		if global_position.x != to:
			global_position.x = to
			_face_hero()
		return false
	_gone = false
	_face_hero()
	_pose(&"blink")
	pose_t = maxi(0, in_f - 1 - (t - out_f - gone_f - 1))  # the same drawings reversed: he folds back in
	_mv["span"] = in_f
	return t >= out_f + gone_f + in_f


## Where a blink lands: 160..240 px from the hero on the side with room (the hall less 48 px), the side away from him first.
func _blink_spot(d: Dictionary) -> float:
	var r: Array = d.get("dist_px", [160, 240]) as Array
	var hx: float = hero.global_position.x if hero != null else global_position.x
	var dist: float = rng.randf_range(float(r[0]), float(r[1]))
	var away: float = signf(global_position.x - hx)
	if away == 0.0:
		away = 1.0
	var lo: float = hall.x + 48.0
	var hi: float = hall.y - 48.0
	for side: float in [away, -away]:
		var x: float = hx + side * dist
		if x >= lo and x <= hi:
			return x
	return clampf(hx + away * dist, lo, hi)


## ichor_rain (P2, the anti-perch): the crimson lantern lifted (cast_red), five columns 24 px wide and 60 apart, the middle one on the hero's x
## (on his gallery if he stands on one), drawn from the lid THROUGH the one-way galleries to the floor: their outline from tick 8, the centre
## following him until the lock (20), live from the tell's end (first-met: mark 8 + 30 + the measured escape) for data "live_f" ticks.
func _mv_ichor_rain(t: int) -> bool:
	var d: Dictionary = move_data(&"ichor_rain")
	var tell: int = int(d.get("tell_f", 50))
	var strike: int = int(d.get("strike_f", 10))
	var rec: int = int(d.get("rec_f", 30))
	var live: int = int(d.get("live_f", 24))
	if t <= int(d.get("lock_f", 20)):
		_face_hero()
		if hero != null:
			_mv["cx"] = hero.global_position.x
	if t < tell:
		_pose(&"cast_red")
		pose_t = t
		_mv["span"] = tell
	elif t < tell + strike:
		_pose(&"release_red")
		pose_t = t - tell
		_mv["span"] = strike
	else:
		_pose(&"cast_rec")
		pose_t = t - tell - strike
		_mv["span"] = rec
	var cols: Array[Rect2] = rain_columns(float(_mv.get("cx", global_position.x)), d)
	if t >= int(d.get("mark_f", 8)) and t < tell:
		for c: Rect2 in cols:
			_warn(c, &"column_warn")
	elif t >= tell and t < tell + live:
		if t == tell:
			sfx(&"boss_strike")  # R60S
		for c: Rect2 in cols:
			_hurt(c, &"column", int(d.get("damage", 1)))
	return t >= tell + maxi(strike + rec, live)


## The rain's columns round `cx`: data "count" (5), "gap_px" (60) apart, "w_px" (24) wide, lid to floor; a column outside the hall is dropped.
func rain_columns(cx: float, d: Dictionary = {}) -> Array[Rect2]:
	if d.is_empty():
		d = move_data(&"ichor_rain")
	var n: int = int(d.get("count", 5))
	var gap: float = float(d.get("gap_px", 60))
	var w: float = float(d.get("w_px", 24))
	var out: Array[Rect2] = []
	for k: int in n:
		var x: float = cx + (float(k) - float(n - 1) * 0.5) * gap
		var r: Rect2 = Rect2(x - w * 0.5, LID_Y, w, floor_y - LID_Y)
		if r.position.x >= hall.x and r.end.x <= hall.y:
			out.append(r)
	return out


## hall_sweep (P2): the crook lifted high (raise), a 48 x 6 warn ring at his feet from tick 8, then the slam: two waves (moving FRONTS, 24 x 20,
## their live rect = their drawn rect each tick) leave his feet both ways at 6 px a tick until a seal or 420 px; the floor behind a front is safe.
## Jump a front as it comes, or stand on a gallery.
func _mv_hall_sweep(t: int) -> bool:
	var d: Dictionary = move_data(&"hall_sweep")
	var tell: int = int(d.get("tell_f", 44))
	var strike: int = int(d.get("strike_f", 8))
	var rec: int = int(d.get("rec_f", 34))
	if t < int(d.get("mark_f", 8)):
		_face_hero()
	if t < tell:
		_pose(&"raise")
		pose_t = t
		_mv["span"] = tell
		if t >= int(d.get("mark_f", 8)):
			var rw: float = float(d.get("ring_w", 48))
			_warn(Rect2(global_position.x - rw * 0.5, floor_y - 6.0, rw, 6.0), &"wave_warn")
		return false
	if t == tell:
		sfx(&"boss_strike")  # R60S
		for dir: int in (d.get("dirs", [-1, 1]) as Array):
			_spawn_wave(d, dir)
	if t < tell + strike:
		_pose(&"slam")
		pose_t = t - tell
		_mv["span"] = strike
		return false
	_pose(&"slam_rec")
	pose_t = t - tell - strike
	_mv["span"] = rec
	return t >= tell + strike + rec


func _spawn_wave(d: Dictionary, dir: int) -> void:
	var w: float = float(d.get("wave_w", 24))
	var h: float = float(d.get("wave_h", 20))
	var x: float = global_position.x + float(dir) * float(d.get("start_px", 12)) - w * 0.5
	_hz.append({"rect": Rect2(x, floor_y - h, w, h), "dir": dir, "x0": x, "born": tick, "hit": [] as Array[Hurtbox], "move": &"hall_sweep",
		"speed": float(d.get("speed_px_f", 6.0)), "range": float(d.get("range_px", 420)), "dmg": int(d.get("damage", 1))})


## His waves this tick: move, die at a seal or past their range, hurt as their drawn rect (one hit a wave), shown as live marks.
func _tick_hazards() -> void:
	var keep: Array[Dictionary] = []
	for z: Dictionary in _hz:
		var r: Rect2 = z["rect"] as Rect2
		r.position.x += float(z["dir"]) * float(z["speed"])
		z["rect"] = r
		if r.position.x < hall.x or r.end.x > hall.y or absf(r.position.x - float(z["x0"])) > float(z["range"]):
			continue
		keep.append(z)
		_marks.append({"rect": r, "kind": &"red", "stage": &"live", "shape": &"wave", "src": z["move"]})
		# R61B begin
		_marks[-1]["dir"] = int(z["dir"])  # NEXT 9: the drawn front faces the way it travels
		# R61B end
		if hero != null:
			var hm: Array[Hurtbox] = z["hit"] as Array[Hurtbox]
			var kx: Vector2 = Vector2(160.0 * float(z["dir"]), -120.0)
			if ForestHazards.hit_hero(get_tree(), r, self, int(z["dmg"]), r.get_center(), kx, hm, false, null):
				since_hero_hit = 0
	_hz = keep


## H2 (the critic): the parry's reward scales with the bar: data "returned_pct" of max HP (default 4 %), never under "returned_dmg".
func returned_dmg() -> int:
	var d: Dictionary = move_data(&"gold_question")
	return maxi(int(d.get("returned_dmg", 16)), roundi(float(health.max_hp) * float(d.get("returned_pct", 0.04))))


func on_seed_parried(_s: Node) -> void:
	parries += 1


func on_seed_returned(_s: Node, dmg: int) -> void:
	if not started or state in TERMINAL or state == &"plea":
		return
	health.take(dmg)
	art.hit_flash()
	if state == &"move":
		_end_move()
	set_state(&"parried")
	_check_lines()


## His shots this tick: the motes and the seed as marks (the reader reads the screen); a seed past its path's end is gone; the dead are forgotten.
func _tick_shots() -> void:
	var keep: Array[Dictionary] = []
	for e: Dictionary in _shots:
		var s: Variant = e["node"]
		if s == null or not is_instance_valid(s):
			continue
		var ws: WarnedShot = s as WarnedShot
		var live: bool = ws.age > ws.warn_f
		# R63H begin
		var src: StringName = ws.get_meta(&"r60b_move", &"lantern_motes") as StringName  # Run 63 H: a lantern_lines drop is logged under its own move
		_marks.append({"rect": Rect2(ws.global_position - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), "kind": &"red", "stage": &"live" if live else &"warn", "shape": &"shot", "drawn": true, "src": src})
		# R63H end
		keep.append(e)
	_shots = keep
	_tick_hazards()
	if _seed != null and is_instance_valid(_seed):
		if not _seed.parried and _seed.age >= _seed.flight_f:
			_seed.queue_free()  # the end of its path: no gold left lying on the floor
			_seed = null
		else:
			_marks.append({"rect": Rect2(_seed.global_position - Vector2(5.0, 6.0), Vector2(10.0, 12.0)), "kind": &"gold", "stage": &"live", "shape": &"shot", "drawn": true, "src": &"gold_question"})
	elif _seed != null:
		_seed = null


## "No new tell while one of his shots lives": a mote or the seed counts only for its first shot_quiet_f ticks (40): a slow shot crossing the
## hall never holds him idle for its whole flight (the critic's finding 7c).
func _shot_quiet() -> bool:
	for e: Dictionary in _shots:
		if is_instance_valid(e["node"]) and tick - int(e["born"]) < int(move_data(&"lantern_motes").get("shot_quiet_f", 40)):
			return true
	if _seed != null and is_instance_valid(_seed) and tick - _seed_born < int(move_data(&"gold_question").get("shot_quiet_f", 40)):
		return true
	for z: Dictionary in _hz:
		if tick - int(z["born"]) < int(move_data(&"hall_sweep").get("shot_quiet_f", 40)):
			return true  # B9: a wave of his in its first 40 ticks holds the next tell
	return false


func _clear_shots() -> void:
	for e: Dictionary in _shots:
		if is_instance_valid(e["node"]):
			(e["node"] as Node).queue_free()
	_shots.clear()
	if _seed != null and is_instance_valid(_seed):
		_seed.queue_free()
	_seed = null
	_hz.clear()


# ------------------------------------------------------------------ blows on him
func _place_box() -> void:
	var r: Rect2
	if art != null and art.get_script() != R59StandinArt:  # B7: D's rig: the hurtbox is the drawn box (body_rect() is world px, facing applied)
		var br: Rect2 = art.body_rect()
		r = Rect2(br.position - global_position, br.size)
	else:
		var a: Array = data().get("body_rect", [-14, -60, 28, 60]) as Array
		r = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		if facing < 0:
			r.position.x = -r.position.x - r.size.x
	body_box.rect = r
	body_box.enabled = started and not _gone and state not in [&"dormant", &"kill", &"spare", &"done"]


func _on_hit(info: HitInfo) -> bool:
	if not started or state in [&"dormant", &"kill", &"spare", &"done"]:
		return false
	if state == &"plea":
		if state_f < int(data().get("plea_grace_f", 30)):
			return false  # Run 60 B (the soak, 04:44): a blow already in flight when he kneels (a combo's next swing) is not a choice: the first 30 ticks of the plea take no blow, so a sparing player is never robbed by his own combo
		_begin_kill()
		return true
	var mult: int = int(data().get("parried_mult", 2)) if state == &"parried" else 1
	# R63H begin
	var raw: int = maxi(1, info.damage) * mult
	var tw: Dictionary = data().get("r63_taken_by_weapon", {}) as Dictionary
	if R63Scope.boss_wh() and hero != null and hero.combat != null and tw.has(String(hero.combat.weapon)):
		raw = maxi(1, roundi(float(raw) * float(tw[String(hero.combat.weapon)])))  # B4 (reading 2: the staff killed him in 64-74 s, the sword in 114-121): his lantern drinks spells
	var dealt: int = health.take(raw)
	# R63H end
	hits_taken += 1
	art.hit_flash()
	if HitFeedback.on():
		HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})
	else:
		add_hitstop(maxi(2, info.hitstop_f))
	_check_lines()
	return true


## Run 60 B (found by the 6-fight look, 01:30): the hero's blows froze him (hit-stop) INSIDE his own live window, so an 8-tick arc stayed live
## 20 ticks and a hop that cleared the paper's window landed in it. While a mark of the running move is LIVE he takes no hit-stop: his danger keeps
## the tempo the hero read (a tell may still stretch: more time to read is fair).
func add_hitstop(frames: int) -> void:
	if state == &"move":
		for m: Dictionary in _marks:
			if m["stage"] == &"live" and StringName(m.get("src", &"")) == move_id:
				return
	super.add_hitstop(frames)


func feedback_weight() -> StringName:
	return &"boss"


func feedback_flash(_tail: int, _gold: bool) -> void:
	pass  # the body's own flash (art.hit_flash in _on_hit)


func feedback_jitter_target() -> Node2D:
	return art


func feedback_hurt_sound() -> StringName:
	# R60S begin
	if R60Scope.sfx():
		return &""  # lane S's host plays the Headmaster's own hurt (a hollow cloth-and-wood thud) with AUDIO > R60 SFX ON; OFF: exactly as before
	# R60S end
	return &"boss_hurt_worm"


## The phase line (50 %) and the plea (1 HP): one source, health.hp.
func _check_lines() -> void:
	if phase == 1 and hp_ratio() <= float(data().get("phase_line", 0.5)):
		phase = 2
		if art.has_method(&"set_crimson"):
			art.call(&"set_crimson", true)  # lane D's rig: the lantern stays crimson in P2 except on the gold question's cast / release
		phase_changed.emit(2)
		Events.boss_phase.emit(self, 2)
		if state in [&"move", &"parried"]:
			beat_pending = true  # B3 / H3: the beat starts when the move or the stagger ends (never skipped, never cancelling the x2)
		else:
			_begin_beat()
	# R63H begin
	if R63Scope.boss_wh():
		while not _r63_hex_lines.is_empty() and hp_ratio() <= _r63_hex_lines[0] and health.hp > health.floor_hp:
			_r63_hex_lines.pop_front()
			_r63_hex_due += 1
	# R63H end
	if health.hp <= health.floor_hp and state != &"plea":
		_begin_plea()


## The 50 % beat: 60 ticks of `kneel` (the Apostle: Desire's power let through), no tell, hits land; its hook fires here.
func _begin_beat() -> void:
	beat_pending = false
	if state in TERMINAL or state == &"plea":
		return
	set_state(&"release")
	_pose(&"kneel")
	StoryHook.fire(&"hook_r59boss_release", hero, self)


## C2 (the critic): EVERY hit on the hero is logged here, one place for every source: the move = the live mark (or his shot) over the hero's hurt rect
## this tick (a mote still flying keeps its own move), "marked" = a live drawn mark covers his hurt rect now (never a constant).
func _on_hero_hurt(_p: Vector2, _d: int) -> void:
	since_hero_hit = 0
	if not started or state in TERMINAL:
		return
	# R64H begin
	if _r64_touching:
		hits_log.append({"tick": tick, "move": "contact", "mark": "contact", "marked": true})  # the drawn body IS the mark (its crimson rim)
		return
	# R64H end
	var hr: Rect2 = hero_hurt_rect()
	var mv: StringName = &""
	var shape: StringName = &""
	var marked: bool = false
	for m: Dictionary in _marks:
		if m["stage"] == &"live" and (m["rect"] as Rect2).grow(3.0).intersects(hr):
			marked = true
			mv = StringName(m.get("src", &""))
			shape = m["shape"] as StringName
			break
	if mv == &"":
		var cands: Array[Node2D] = []
		for e: Dictionary in _shots:
			if is_instance_valid(e["node"]):
				cands.append(e["node"] as Node2D)
		if _seed != null and is_instance_valid(_seed):
			cands.append(_seed)
		for c: Node2D in cands:
			if Rect2(c.global_position - Vector2(8.0, 8.0), Vector2(16.0, 16.0)).intersects(hr):
				mv = c.get_meta(&"r60b_move", &"") as StringName
				shape = &"shot"
				break
	if mv == &"":
		mv = move_id if move_id != &"" else state
	hits_log.append({"tick": tick, "move": String(mv), "mark": String(shape), "marked": marked})


func hero_hurt_rect() -> Rect2:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and hb.is_inside_tree():
			return hb.global_rect()
	return Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0)) if hero != null else Rect2()


# ------------------------------------------------------------------ the end: the plea, the kill, the spare
func _begin_plea() -> void:
	# R61B begin
	if R61Scope.no_choice():
		move_id = &""
		beat_pending = false
		_gone = false
		_marks.clear()
		_clear_shots()
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no plea at all (no kneel sound, no plea state, no plea hook): his own death
		return
	# R61B end
	# R63H begin
	R63Hex.clear(self)
	# R63H end
	sfx(&"boss_kneel")  # R60S: he kneels (the plea at 1 HP): a cloth rustle and one knee thud (lane S; silent until its take lands)
	move_id = &""
	beat_pending = false
	_gone = false
	_marks.clear()
	_clear_shots()
	set_state(&"plea")
	hold_f = 0
	StoryHook.fire(&"hook_r59boss_plea", hero, self)


func plea_pos() -> Vector2:
	return global_position + Vector2(0.0, -24.0)


func _tick_plea() -> void:
	_pose(&"plea")
	hold_f = BossChoice.spare_tick(hero, plea_pos(), hold_f, data())
	if BossChoice.spared(hold_f, data()):
		_begin_spare()


func _begin_kill() -> void:
	# R63H begin
	R63Hex.clear(self)
	# R63H end
	set_state(&"kill")
	# R63H begin
	R63BKillBeat.play(self, &"r59_boss")  # lane B's B6 kill beat (hit-stop, the smash zoom, ichor rain, then G's card); null with the row OFF
	# R63H end
	body_box.enabled = false
	StoryHook.fire(&"hook_r59boss_kill", hero, self)
	if BossDeath.on():
		_death = BossDeath.begin(self, &"r59_boss", hero)
		_death.control_returned.connect(_death_over)
		_kill_freeze = int(_death.cfg.get("freeze_f", 14))
		return
	Events.camera_shake.emit(4, 12)


func clear_hazards_for_death() -> void:
	_marks.clear()
	_clear_shots()


func _tick_kill() -> void:
	_pose(&"death")
	if _death == null:
		if state_f >= int(data().get("kill_f", 100)):
			_death_over()
		return
	if _kill_freeze > 0:
		_kill_freeze -= 1
		return
	_death.tick()
	if _death.gone:
		_death_over()


func _death_over() -> void:
	if _kill_over:
		return
	_kill_over = true
	set_state(&"done")
	result = &"killed"
	fight_ended.emit(&"killed")


func _begin_spare() -> void:
	set_state(&"spare")
	body_box.enabled = false
	StoryHook.fire(&"hook_r59boss_spare", hero, self)


func _tick_spare() -> void:
	_pose(&"plea")
	art.set_dim(0.4)
	if state_f >= int(data().get("spare_f", 120)):
		set_state(&"done")
		result = &"spared"
		fight_ended.emit(&"spared")


func _exit_tree() -> void:
	# R63H begin
	R63Hex.clear(self)
	# R63H end
	if _death != null:
		_death.release()
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)


# ------------------------------------------------------------------ the danger marks (crimson-magenta; gold only on the gold question; never dotted)
## A checkerboard of whole pixels inside `r` (every other pixel, the row offset by one): the live mark reads as a filled area, never a flat block.
func _dither(r: Rect2, col: Color) -> void:
	var x0: int = int(r.position.x)
	var y0: int = int(r.position.y)
	for y: int in range(y0, int(r.end.y)):
		var x: int = x0 + ((y + x0) & 1)
		while x < int(r.end.x):
			fx.draw_rect(Rect2(float(x), float(y), 1.0, 1.0), col, true)
			x += 2

func _draw_fx() -> void:
	# R63H begin
	if R63Scope.boss_wh():
		_r63_draw_hex()
	# R63H end
	for m: Dictionary in _marks:
		if bool(m.get("drawn", false)):
			continue  # a shot draws itself
		if mark_art != null and bool(mark_art.call(&"draw_mark", fx, m, tick)):
			continue  # B8: lane D's drawn mark (its opaque pixels fill this rect)
		var r: Rect2 = m["rect"] as Rect2
		if m["kind"] == &"move":
			fx.draw_rect(Rect2(r.position - Vector2.ONE, r.size + Vector2(2.0, 2.0)), INK, false, 1.0)
			_dither(r, OPAL if (tick / 6) % 2 == 0 else OPAL_LO)  # where he returns: opal / white, never danger
			continue
		var gold: bool = m["kind"] == &"gold"
		var col: Color = (GOLD_HOT if gold else WarnedShot.RED_HOT) if m["stage"] == &"live" else (GOLD_MID if gold else WarnedShot.RED_MID)
		fx.draw_rect(Rect2(r.position - Vector2.ONE, r.size + Vector2(2.0, 2.0)), INK, false, 1.0)
		fx.draw_rect(r, col, false, 1.0)
		if m["stage"] == &"live":
			_dither(r.grow(-1.0), col)  # live: an ordered-dither fill (whole pixels, alpha 0 / 255; never a flat block)
	if state == &"plea" and hero != null:
		BossChoice.prompts(fx, plea_pos() + Vector2(0.0, -48.0), data())
