class_name Rimefang
extends Actor
## Run 37 lane E: RIMEFANG, THE STARVING ONE, the Snow's boss (docs/goal28/BOSSES.md section 3, docs/goal37/SNOW_FIGHT_RULES.md rules S1-S8). A starving mother snow
## leopard that ate an Ichor-poisoned carcass: the Ichor burns in the cracks of her coat (amber at rest, CRIMSON on a danger tell, GOLD only on the one parry), she is
## fast and cannot hold it, so after every big move she PANTS (the punish window). A small pose set (stalk, crouch, pant, howl, swipe, cling, pounce baked at 11 angles, the
## curl as an 8-frame spin, the ending still) and patterns on top, in a tall shaft (data/bosses/rimefang_arena.json: a hall below, an open column of two ice faces above).
##   claw_rake      hall   a 2-swipe string; the 2nd swipe's claws glint GOLD: PARRY it (she staggers, x damage, a long pant) or step behind her
##   ember_roll     hall / shaft   she curls and rolls wall to wall as a burning ball: CRIMSON = dodge it (jump, platform, dash), GOLD = parry it (it stops, she uncurls hurt)
##   frost_breath   hall   a cone of ice along the floor: be above it (a platform, a chain)
##   icicle_shake   hall   she slams the roof: crimson cracks mark the columns, icicles fall in order; one 48 px lane per side is clean (and the open column is no roof at all)
##   flame_pounce   hall   an aimed arc to where he stood (locked 10 ticks before): Ichor fire burns where she lands; phase 2 chains a second pounce
##   wall_leap      hall / shaft   she clings on an ice face at the lane his height picks, a solid line shows the leap's path (locked 12 ticks before); phase 2 chains a return
## Fairness (rules S1-S8): every tell >= 30 ticks (a string's link >= 20), colour from tick 8, a pant >= 30 after every big move, hits always land, nothing damages from off
## screen, one colour one answer (gold only on the two parry moves, never a feint). Phase 2 (50 %, "Starving"): the cracks reach her face, gaps and pants shorten, never tells.
## At 1 HP: she lies beaten. ATTACK = kill, HOLD INTERACT near her = spare (BossChoice). Numbers: data/bosses/rimefang.json (tests/r37_e_attack_table_test.gd holds them).

signal fight_started()
signal move_started(id: StringName)
signal fight_over(result: StringName)  ## &"killed" or &"spared"
signal phase_changed(phase: int)

const DATA_PATH: String = "res://data/bosses/rimefang.json"
const ARENA_PATH: String = "res://data/bosses/rimefang_arena.json"
const ART: String = "res://assets/bosses/rimefang/"
const TAB: String = "SNOW BOSS"
const SWITCH_ROW: StringName = &"r37e_rimefang"
const P2_ROW: StringName = &"r37e_rimefang_p2"
const HP_ROW: StringName = &"r37e_rimefang_hp"
const GLOW_SCRIPT: Script = preload("res://game/bosses/forest/glow_source.gd")

const INK: Color = Color("1a1526")
const RED_DARK: Color = Color("6a1224")
const RED_MID: Color = Color("b0203a")
const RED_LINE: Color = Color("e0314a")
const RED_HOT: Color = Color("ff5a5a")
const GOLD_DARK: Color = Color("9a6a10")
const GOLD_MID: Color = Color("ffc934")
const GOLD_HOT: Color = Color("fff08a")
const AMBER_DARK: Color = Color("8a4410")
const AMBER_MID: Color = Color("e08a14")
const AMBER_HOT: Color = Color("ffb430")
const ICE_HI: Color = Color("d8ecf4")
const ICE_MID: Color = Color("9cc4de")
const ICE_LO: Color = Color("6a94b8")
const ICE_DEEP: Color = Color("3a5a80")
const COOL: Color = Color("3b666a")
const SPARE_TINT: Color = Color(0.72, 0.95, 0.95, 1.0)
const KILL_TINT: Color = Color(0.55, 0.52, 0.58, 1.0)

static var _raw: Dictionary = {}
static var _arena: Dictionary = {}
static var _anchors: Dictionary = {}
static var result_memory: StringName = &""  ## the fight's end this session (the arena shows it still after a reload)

var hero: Hero = null
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var visual: Node2D = Node2D.new()
var body: Sprite2D = Sprite2D.new()
var fx: Node2D = Node2D.new()  ## top level: everything drawn in world px (marks, lines, smears, the cone, the embers)
var glow: Node2D = Node2D.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tex: Dictionary[String, Texture2D] = {}

var floor_y: float = 860.0
var roof_y: float = 560.0
var shaft_x0: float = 340.0
var shaft_x1: float = 620.0
var arena_rect: Rect2 = Rect2(0, 0, 960, 900)
var platforms: Array[Rect2] = []

var started: bool = false
var phase: int = 1
var intro_f: int = 150
var gap_f: int = 60
var attack_id: StringName = &""
var last_attack: StringName = &""
var forced_queue: Array[StringName] = []
var opening_left: Array[StringName] = []
var move_log: Array[Dictionary] = []  ## {id, start, tell_f, zone} per move (tests)
var moves_by_group: Dictionary = {}  ## how many times each move id has run this fight (the first ember roll of each colour is a single straight roll)
var result: StringName = &""
var hold_f: int = 0
var hits_taken: int = 0
var parries: int = 0
var parried: bool = false  ## the hero's perfect parry of her gold strike (HeroCombat reaches it through info.projectile)
var last_hit_tick: int = -9999
var pose: String = "stalk"
var facing_f: int = 1  ## the way she looks (1 = right)
var wall_side: int = 1  ## clinging: +1 = the wall is on her right
var mv: Dictionary = {}  ## the running move's scratch
var pant_left: int = 0
var pant_total: int = 0
var beat_at: Array[int] = []
var howl_at: int = -1  ## the room's approach: the tick of the intro she howls on (-1 = she only stalks)
var still_until: int = -1
var _pos: Vector2 = Vector2(800.0, 860.0)
var _marked: Array[Hurtbox] = []
var _lines: Array[Dictionary] = []  ## {a, b, c, w} this tick
var _rects: Array[Dictionary] = []  ## {r, c, fill, dither} this tick
var _patches: Array[Dictionary] = []  ## {r, c, dens} this tick: a dithered pulsing fill with ragged edges (an area's tell), never a ray
var _bits: Array[Dictionary] = []  ## embers, ice dust: {p, v, c, life, s}
var _trail: Array[Vector2] = []
var _ribbon: Dictionary = {}  ## the flame trail this tick: {pts, cols, w}: a solid tapering ribbon behind a roll, a pounce or a leap
var _smears: Array[Dictionary] = []  ## {a, b, c, age, life} claw smears
var _fires: Array[RimefangHazards.FirePatch] = []
var _plea_x: float = -1.0
var _kill_k: int = -1
var _death: BossDeath = null  ## Run 45 B: the one boss death (F2 R45 BOSS DEATH): set on the killing blow, ticked by _tick_kill
var _kill_over: bool = false  ## the death handed the room its fight_over
var _hazards_root: Node2D = null
var moment_log: Array[Dictionary] = []  ## tests: "ignite", "plea", "kill", "spare"
var log_ev: Array[String] = []  ## tests: coarse events


# ------------------------------------------------------------------ data
static var data_path: String = DATA_PATH  ## Run 45 B: the Run 45 body (RimefangR45) reads its own numbers (data/bosses/rimefang_r45.json); every boss sets it in _ready


static func data() -> Dictionary:
	if _raw.is_empty():
		_raw = JSON.parse_string(FileAccess.get_file_as_string(data_path)) as Dictionary
	return _raw


static func use_data(path: String) -> void:
	if path != data_path:
		data_path = path
		_raw = {}


## Which data file this boss class runs on (the subclass overrides it).
func _data_path() -> String:
	return DATA_PATH


static func arena() -> Dictionary:
	if _arena.is_empty():
		_arena = JSON.parse_string(FileAccess.get_file_as_string(ARENA_PATH)) as Dictionary
	return _arena


static func anchors() -> Dictionary:
	if _anchors.is_empty():
		_anchors = (JSON.parse_string(FileAccess.get_file_as_string(ART + "anchors.json")) as Dictionary).get("anchors", {}) as Dictionary
	return _anchors


static func move(id: StringName) -> Dictionary:
	return (data()["moves"] as Dictionary).get(String(id), {}) as Dictionary


static func base_of(id: StringName) -> StringName:
	var g: Variant = move(id).get("group")
	return StringName(String(g)) if g != null else id


## The roll draws its own trail (the new body's pixelfx sprite): the code ribbon is then not made.
func _own_roll_trail() -> bool:
	return false


static func register_f2() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	BossDeath.register_f2()  # Run 45 B: the one switch for every boss's death
	RimefangR45.register_r45()  # Run 45 B: the new body's row, registered with the Snow boss's own (never lazily at the arena's build)
	RimefangClips.register_r47()  # R47: SNOW BOSS > R47 SWING IN-BETWEENS (lane A)
	F2Tunables.add_toggle(TAB, SWITCH_ROW, "R37 RIMEFANG", "ON (Run 37 E): the Snow's boss, Rimefang the starving snow leopard, in her tall shaft (the JUMP TO beat snow_boss; the Snow route sends him here when R37 SNOW PASS is ON). OFF: the Snow has no boss", true)
	F2Tunables.add_toggle(TAB, P2_ROW, "R37 RIMEFANG PHASE 2", "ON: at half health the cracks reach her face (Starving): shorter gaps and pants, the roll chains two walls, the pounce and the leap chain a second strike. OFF: phase 1 to the end", true)
	SnowEnemies.register_f2()
	F2Tunables.add_number(TAB, HP_ROW, "R37 RIMEFANG HP", "her hit points", 60.0, 900.0, 10.0, float(data().get("hp", 320)))


static func enabled() -> bool:
	return F2Tunables.get_b(SWITCH_ROW, true)


static func phase2_on() -> bool:
	return F2Tunables.get_b(P2_ROW, true)


static func max_hp() -> int:
	return int(F2Tunables.get_f(HP_ROW, float(data().get("hp", 320))))


func _ready() -> void:
	use_data(_data_path())
	register_f2()
	add_to_group(&"bosses")
	add_to_group(&"rimefang")
	z_index = -1
	collision_layer = 0
	collision_mask = 0
	rng.seed = 37
	var ar: Dictionary = arena()
	floor_y = float(ar.get("floor_y", 860))
	roof_y = float(ar.get("roof_y", 560))
	var sh: Dictionary = ar.get("shaft", {}) as Dictionary
	shaft_x0 = float(sh.get("x0", 340))
	shaft_x1 = float(sh.get("x1", 620))
	var rr: Array = ar.get("rect", [0, 0, 960, 900]) as Array
	arena_rect = Rect2(float(rr[0]), float(rr[1]), float(rr[2]), float(rr[3]))
	platforms.clear()
	for p: Variant in (ar.get("platforms", []) as Array):
		var pa: Array = p as Array
		platforms.append(Rect2(float(pa[0]), float(pa[1]), float(pa[2]), float(pa[3])))
	health.name = "Health"
	health.max_hp = max_hp()
	health.floor_hp = int(data().get("plea_hp", 1))
	add_child(health)
	visual.name = "Visual"
	add_child(visual)
	body.name = "Body"
	body.centered = false
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.add_child(body)
	fx.name = "Fx"
	fx.top_level = true
	fx.z_as_relative = false
	fx.z_index = 6
	fx.draw.connect(_draw_fx)
	add_child(fx)
	glow.name = "CrackLight"
	glow.set_script(GLOW_SCRIPT)
	glow.set(&"light_radius_px", 34)
	add_child(glow)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-36, -50, 72, 50)
	hurtbox.actor = self
	hurtbox.on_hit = _on_hit
	hurtbox.enabled = false
	add_child(hurtbox)
	intro_f = int(data().get("intro_f", 150))
	for v: Variant in (data().get("opening_moves", []) as Array):
		opening_left.append(StringName(String(v)))
	var ia: Array = ar.get("intro_at", [800, 860]) as Array
	_pos = Vector2(float(ia[0]), float(ia[1]))
	facing_f = -1
	global_position = _pos.round()
	set_state(&"intro")
	_hazards_root = Node2D.new()
	_hazards_root.name = "Hazards"
	add_child(_hazards_root)
	_hazards_root.top_level = true
	_hazards_root.z_index = 5
	_show("stalk")


func _find_hero() -> void:
	if hero != null and is_instance_valid(hero):
		return
	var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
	hero = hs[0] as Hero if not hs.is_empty() else null


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


func in_p2() -> bool:
	return phase >= 2


## The breath between two moves (the gap): shrinks toward the end of the phase, never under the floor (rule C6 / S6).
func breath() -> int:
	var g: Array = data().get("gap_f" if phase == 1 else "p2_gap_f", [74, 52]) as Array
	return maxi(int(data().get("gap_min_f", 30)), roundi(lerpf(float(g[1]), float(g[0]), clampf(hp_ratio(), 0.0, 1.0))))


func pant_ticks(extra: int = 0) -> int:
	var p: Array = data().get("pant_f", [66, 36]) as Array
	return maxi(int(data().get("pant_min_f", 30)), int(p[0] if phase == 1 else p[1]) + extra)


func hero_zone() -> StringName:
	_find_hero()
	if hero == null:
		return &"hall"
	return &"shaft" if hero.global_position.y < roof_y - float(data().get("zone_roof_margin", 10)) else &"hall"


func _hero_c() -> Vector2:
	return hero.global_position + Vector2(0.0, -24.0) if hero != null else _pos


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	_find_hero()
	_lines.clear()
	_rects.clear()
	_patches.clear()
	_ribbon = {}
	match state:
		&"intro":
			_tick_intro()
		&"idle":
			_tick_idle()
		&"attack":
			_tick_attack()
		&"pant":
			_tick_pant()
		&"ignite":
			_tick_ignite()
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	state_f += 1
	_step_bits()
	_place()


func _tick_intro() -> void:
	_show("stalk")
	if beat_at.has(state_f):
		log_ev.append("beat")
	if howl_at >= 0 and state_f >= howl_at and state_f < howl_at + 60:
		# the howl: the howl drawing, the cracks flare crimson then settle, a cold plume (the pixelfx ice dust) and embers; she holds still
		_show("howl_red" if state_f < howl_at + 26 else "howl")
		if state_f == howl_at:
			log_ev.append("howl")
			Events.camera_shake.emit(2, 10)
			for i: int in 18:
				_bit(_pos + Vector2(float(rng.randi_range(-26, 26)), -60.0 + float(rng.randi_range(-30, 30))), Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-2.2, -0.5)), AMBER_HOT if i % 2 == 0 else RED_LINE, 34, Vector2(2, 2))
		if state_f % 5 == 0:
			_bit(_mouth() + Vector2(0.0, -4.0), Vector2(float(facing_f) * 0.9, -0.6), ICE_HI, 26, Vector2(3, 2))
	if state_f >= intro_f:
		started = true
		hurtbox.enabled = true
		set_state(&"idle")
		state_f = -1
		gap_f = 40
		fight_started.emit()


func _tick_idle() -> void:
	# she stalks toward him a little (never off a wall), then the next move
	if mv.get("on_wall", false):
		_show("cling", wall_side)
	else:
		_show("stalk")
		if hero != null and _is_floor_level():
			var dx: float = hero.global_position.x - _pos.x
			facing_f = 1 if dx >= 0.0 else -1
			if absf(dx) > 260.0:
				_pos.x += float(facing_f) * float((data().get("speed", {}) as Dictionary).get("stalk_close", 0.7))
	if state_f >= gap_f and not mv.get("hold", false):
		start_attack(choose_attack())


func _is_floor_level() -> bool:
	return absf(_pos.y - floor_y) < 2.0


# ------------------------------------------------------------------ choosing
func choose_attack() -> StringName:
	if not forced_queue.is_empty():
		return forced_queue.pop_front()
	if not opening_left.is_empty():
		var o: StringName = opening_left.pop_front()
		return o
	var zone: StringName = hero_zone()
	var ids: Array[StringName] = []
	var ws: Array[float] = []
	for k: Variant in (data()["moves"] as Dictionary).keys():
		var id: StringName = StringName(String(k))
		var j: Dictionary = move(id)
		if not (j.get("zone", []) as Array).has(String(zone)):
			continue
		if base_of(id) == base_of(last_attack):
			continue
		var w: float = float((j.get("weight", [1, 1]) as Array)[phase - 1 if phase <= 2 else 1])
		if w <= 0.0:
			continue
		if id == &"flame_pounce" and hero != null:
			var d: float = absf(hero.global_position.x - _pos.x)
			if d < float(j.get("min_dist", 120)) or d > float(j.get("max_dist", 560)):
				w *= 0.3
		ids.append(id)
		ws.append(w)
	if ids.is_empty():
		return &"claw_rake"
	var total: float = 0.0
	for w2: float in ws:
		total += w2
	var roll: float = rng.randf() * total
	for i: int in ids.size():
		roll -= ws[i]
		if roll <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


func start_attack(id: StringName) -> void:
	last_attack = id
	attack_id = id
	var wall: bool = bool(mv.get("on_wall", false))
	var ws: int = wall_side
	mv = {"t": -1, "pre": true, "pre_t": 0, "on_wall": wall}
	if wall:
		wall_side = ws
	_marked.clear()
	parried = false
	set_state(&"attack")
	state_f = -1
	var j: Dictionary = move(id)
	moves_by_group[String(id)] = int(moves_by_group.get(String(id), 0)) + 1
	move_log.append({"id": String(id), "start": tick, "tell_f": int(j.get("tell_f", 0)), "zone": String(hero_zone()), "phase": phase})
	if move_log.size() > 200:
		move_log.pop_front()
	move_started.emit(id)


func _tick_attack() -> void:
	var j: Dictionary = move(attack_id)
	match base_of(attack_id):
		&"claw_rake":
			_m_rake(j)
		&"ember_roll":
			_m_roll(j)
		&"frost_breath":
			_m_breath(j)
		&"icicle_shake":
			_m_icicles(j)
		&"flame_pounce":
			_m_pounce(j)
		&"wall_leap":
			_m_leap(j)
		_:
			_finish(0)


## The move ends: she pants where she is (the window, rule S6), then the gap.
func _finish(extra_pant: int = 0, parried_pant: bool = false) -> void:
	pant_total = int(data().get("pant_parried_f", 120)) if parried_pant else pant_ticks(extra_pant)
	pant_left = pant_total
	set_state(&"pant")
	state_f = -1
	_marked.clear()
	_trail.clear()
	hurtbox.enabled = true
	mv["hold"] = false


func _tick_pant() -> void:
	pant_left -= 1
	var wall: bool = bool(mv.get("on_wall", false))
	if wall:
		_show("cling", wall_side)
	else:
		_show("pant")
	# her breath: a small cold cloud now and then (no light)
	if state_f % 14 == 3:
		_bit(_mouth() , Vector2(float(facing_f) * 0.25, -0.35), ICE_HI, 22, Vector2(2, 1))
	if pant_left <= 0:
		set_state(&"idle")
		state_f = -1
		gap_f = breath()
		mv["hold"] = false


# ------------------------------------------------------------------ shared helpers
func _mouth() -> Vector2:
	match pose:
		"stalk", "pant", "crouch", "crouch_red":
			return _pos + Vector2(float(facing_f) * 44.0, -30.0)
		"swipe", "swipe_red", "swipe_gold":
			return _pos + Vector2(float(facing_f) * 26.0, -86.0)
		"howl", "howl_red":
			return _pos + Vector2(float(facing_f) * 34.0, -86.0)
	return _pos + Vector2(float(facing_f) * 20.0, -20.0)


## Walk along the floor to x at `speed` px a tick; true when there.
func _walk_to(x: float, speed: float) -> bool:
	var d: float = x - _pos.x
	if absf(d) <= speed:
		_pos.x = x
		return true
	_pos.x += signf(d) * speed
	facing_f = 1 if d > 0.0 else -1
	return false


func _hit(rect: Rect2, gold: bool, dmg: int, knock: Vector2) -> bool:
	var source: Vector2 = rect.get_center()
	var kx: Vector2 = knock
	if hero != null and hero.global_position.x < source.x:
		kx.x = -absf(kx.x)
	else:
		kx.x = absf(kx.x)
	return ForestHazards.hit_hero(get_tree(), rect, self, dmg, source, kx, _marked, gold, self)


## The hero's perfect parry of a gold strike lands here (info.projectile.on_parried).
func on_parried(_by: Node) -> void:
	parried = true
	parries += 1
	log_ev.append("parried")


func _parry_hit() -> void:
	var dealt: int = health.take(int(data().get("parry_damage", 16)))
	if dealt > 0:
		hits_taken += 1
	log_ev.append("parry_hit")
	Events.camera_shake.emit(2, 8)
	add_hitstop(6)
	if hero != null:
		hero.add_hitstop(6)
	for i: int in 10:
		_bit(_pos + Vector2(float(rng.randi_range(-14, 14)), -30.0 + float(rng.randi_range(-12, 12))), Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.8, -0.4)), GOLD_HOT if i % 2 == 0 else ICE_HI, 22, Vector2(1, 1))


func _bit(p: Vector2, v: Vector2, c: Color, life: int, s: Vector2) -> void:
	_bits.append({"p": p, "v": v, "c": c, "life": life, "s": s})
	if _bits.size() > 240:
		_bits.pop_front()


func _step_bits() -> void:
	var keep: Array[Dictionary] = []
	for b: Dictionary in _bits:
		b["life"] = int(b["life"]) - 1
		if int(b["life"]) <= 0:
			continue
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2)
		keep.append(b)
	_bits = keep
	var ks: Array[Dictionary] = []
	for s: Dictionary in _smears:
		s["age"] = int(s["age"]) + 1
		if int(s["age"]) < int(s["life"]):
			ks.append(s)
	_smears = ks


func _mark_line(a: Vector2, b: Vector2, c: Color, w: int = 1) -> void:
	_lines.append({"a": a, "b": b, "c": c, "w": w})


func _mark_rect(r: Rect2, c: Color, fill: bool = true, dither: int = 2) -> void:
	_rects.append({"r": r, "c": c, "fill": fill, "dither": dither})


func _smear(a: Vector2, b: Vector2, c: Color, life: int = 8) -> void:
	_smears.append({"a": a, "b": b, "c": c, "age": 0, "life": life})


## An AREA's tell (lead, 00:55: a long thin line reads as a debug ray): a dithered, pulsing fill with ragged edges and short rising embers, in the danger colour.
func _mark_patch(r: Rect2, c: Color, dens: int = 5) -> void:
	_patches.append({"r": r, "c": c, "dens": dens})
	if tick % 3 == 0 and r.size.x > 4.0:
		_bit(Vector2(r.position.x + rng.randf() * r.size.x, r.position.y + rng.randf() * minf(r.size.y, 8.0)), Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.9, -0.4)), c, 14, Vector2(1, 2))


## Where a strike will land: a short 14-16 px streak on the floor (or a wall), 2 px thick, hot at the lock.
func _landing_streak(p: Vector2, vertical: bool, c: Color, hot: bool) -> void:
	var l: int = 16
	if vertical:
		_mark_rect(Rect2(p.x - 1.0, p.y - float(l) * 0.5, 2.0, float(l)), c, true, 0)
		if hot:
			_mark_rect(Rect2(p.x - 2.0, p.y - float(l) * 0.5 - 2.0, 4.0, 2.0), RED_HOT, true, 0)
	else:
		_mark_rect(Rect2(p.x - float(l) * 0.5, p.y - 2.0, float(l), 2.0), c, true, 0)
		if hot:
			_mark_rect(Rect2(p.x - float(l) * 0.5 - 2.0, p.y - 3.0, 2.0, 3.0), RED_HOT, true, 0)


## Sparks off claws scraping stone: from `at`, falling away from the wall (side +1 = the wall is on her right) or flying up off the floor (side 0).
func _scrape(at: Vector2, side: int, k: float) -> void:
	if tick % 2 != 0:
		return
	var n: int = 1 + int(k * 3.0)
	for i: int in n:
		var off: Vector2 = Vector2(float(rng.randi_range(-3, 3)), float(rng.randi_range(-18, 18)))
		var v: Vector2 = Vector2(-float(side) * rng.randf_range(0.2, 0.9), rng.randf_range(0.5, 1.5)) if side != 0 else Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.6, -0.5))
		_bit(at + (off if side != 0 else Vector2(off.x * 3.0, 0.0)), v, AMBER_HOT if i % 2 == 0 else RED_LINE, 12 + i * 2, Vector2(1, 2) if side != 0 else Vector2(2, 1))


## A point of the current drawing (fractions of its size), in the world: where an eye or a paw is (the drawing is mirrored when she faces left).
func _tex_pt(fx_: float, fy_: float) -> Vector2:
	var t: Texture2D = body.texture
	if t == null:
		return _pos
	var w: float = float(t.get_width())
	var h: float = float(t.get_height())
	return _pos + body.position + Vector2((w - 1.0 - fx_ * w) if body.flip_h else fx_ * w, fy_ * h)


## Her eyes catch the danger colour (2 px each), not a line: where the eye is in this pose.
func _eye_glint(c: Color) -> void:
	var f: Array = {"cling": [0.28, 0.17], "cling_red": [0.28, 0.17], "crouch": [0.87, 0.50], "crouch_red": [0.87, 0.50]}.get(pose, [0.8, 0.3]) as Array
	var p: Vector2 = _tex_pt(float(f[0]), float(f[1]))
	_mark_rect(Rect2(p + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), c, true, 0)
	_mark_rect(Rect2(p + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), c, true, 0)


## The colour of a tell's crack at tick t of the move: amber at rest, crimson from `red_from`.
func _tell_pose(base_name: String, t: int, red_from: int) -> String:
	return base_name + "_red" if t >= red_from else base_name


func _arc_point(a: Vector2, b: Vector2, k: float, apex: float) -> Vector2:
	var p: Vector2 = a.lerp(b, k)
	p.y -= apex * 4.0 * k * (1.0 - k)
	return p


## Bound along an arc from the current spot to `to` over `f` ticks (no damage: she is only moving into place); true on arrival.
func _bound(to: Vector2, f: int, apex: float = 70.0) -> bool:
	if not mv.has("bound_from"):
		mv["bound_from"] = _pos
		mv["bound_t"] = 0
	mv["bound_t"] = int(mv["bound_t"]) + 1
	var k: float = clampf(float(mv["bound_t"]) / float(f), 0.0, 1.0)
	var from: Vector2 = mv["bound_from"] as Vector2
	var p: Vector2 = _arc_point(from, to, k, apex)
	var dir: Vector2 = (_arc_point(from, to, minf(1.0, k + 0.05), apex) - p)
	_pos = p
	facing_f = 1 if to.x >= from.x else -1
	_show_pounce(dir, false)
	if k >= 1.0:
		mv.erase("bound_from")
		mv.erase("bound_t")
		return true
	return false


# ------------------------------------------------------------------ claw rake (the parry lesson)
func _m_rake(j: Dictionary) -> void:
	if mv["pre"]:
		# walk up to him (floor only; from a wall she drops to the floor first)
		if bool(mv["on_wall"]):
			var drop: Vector2 = Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 50.0, 910.0), floor_y)
			if _bound(drop, 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre_t"] = int(mv["pre_t"]) + 1
		var near: float = float(j.get("range_x", 84))
		var tx: float = hero.global_position.x - signf(hero.global_position.x - _pos.x) * near if hero != null else _pos.x
		tx = clampf(tx, 50.0, 910.0)
		var sp: float = float((data().get("speed", {}) as Dictionary).get("run", 4.6))
		_show("stalk")
		if _walk_to(tx, sp) or int(mv["pre_t"]) >= int(j.get("pre_max_f", 90)):
			mv["pre"] = false
			mv["t"] = 0
			if hero != null:
				facing_f = 1 if hero.global_position.x >= _pos.x else -1
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var s1: int = int(j.get("swipe1_f", 36))
	var s2: int = int(j.get("swipe2_f", 62))
	var act: int = int(j.get("active_f", 4))
	var reach: float = float(j.get("reach", 58))
	var bh: float = float(j.get("box_h", 54))
	var dmg: int = int(j.get("damage", 1))
	var kn: Vector2 = _v2(j.get("knock", [220, -110]))
	var red_from: int = int(j.get("red_from_f", 8))
	var gold_from: int = int(j.get("gold_from_f", 40))
	var box: Rect2 = Rect2(_pos.x + (8.0 if facing_f > 0 else -8.0 - reach), _pos.y - bh - 4.0, reach, bh)
	# the pose: crouch (crimson from 8), then the swipe raised; after the first swipe the claws glint gold for the second
	if t < s1:
		_show("crouch_red" if t >= red_from else "crouch") if t < 18 else _show("swipe_red" if t >= red_from else "swipe")
		if t >= red_from and t < s1:
			_claw_marks(box, RED_LINE if t >= s1 - 14 else RED_MID)
	elif t < s1 + act + 3:
		_show("strike_red")
	elif t < s2 - 6:
		_show("swipe_gold" if t >= gold_from else "swipe_red")
	elif t < s2:
		_show("swipe_gold")
	elif t < s2 + act + 3:
		_show("strike_gold")
	else:
		_show("swipe")
	# the first swipe (red)
	if t >= s1 and t < s1 + act:
		var lunge: float = float(j.get("lunge_px", 6)) * float(facing_f) * (1.0 if t == s1 else 0.0)
		_pos.x += lunge
		_smear_claws(box, RED_LINE, RED_HOT, t - s1)
		_hit(box, false, dmg, kn)
	# the second swipe: gold, parryable
	if t >= gold_from and t < s2:
		_claw_glint(GOLD_HOT)
		_claw_marks(box, GOLD_MID)
	if t >= s2 and t < s2 + act:
		if t == s2:
			_marked.clear()
			log_ev.append("gold_strike")
		_smear_claws(box, GOLD_MID, GOLD_HOT, t - s2)
		_claw_glint(GOLD_HOT)
		_hit(box, true, dmg, kn)
	if parried:
		_parry_hit()
		parried = false
		mv["parried"] = true
		_finish(0, true)
		return
	if t >= int(j.get("end_f", 70)):
		_finish(0)


func _claw_world() -> Vector2:
	var tip: Array = anchors().get("strike_tip" if pose.begins_with("strike") else "swipe_tip", [60, 2]) as Array
	var t: Texture2D = body.texture
	var w: float = float(t.get_width()) if t != null else 89.0
	var local: Vector2 = body.position + Vector2((w - 1.0 - float(tip[0])) if body.flip_h else float(tip[0]), float(tip[1]))
	return _pos + local


func _claw_glint(c: Color) -> void:
	# a 2-3 px gold glint on the raised claws (the paw's tip: found in the drawing)
	var p: Vector2 = _claw_world() + Vector2(float(facing_f) * 2.0, 3.0)
	_mark_rect(Rect2(p + Vector2(-1, -1), Vector2(3, 3)), c, true, 0)
	_mark_rect(Rect2(p + Vector2(-3, 0), Vector2(7, 1)), c, true, 0)
	_mark_rect(Rect2(p + Vector2(0, -3), Vector2(1, 7)), c, true, 0)


## Three short claw scratches where the blow will land (never a stroked box: it read as a debug hitbox): 20 px, slanted down and forward, from tick `red_from`.
func _claw_marks(box: Rect2, c: Color) -> void:
	var d: float = float(facing_f)
	var cx: float = box.position.x + box.size.x * (0.72 if facing_f > 0 else 0.28)
	for i: int in 3:
		var a: Vector2 = Vector2(cx - d * (6.0 - float(i) * 6.0), box.position.y + 10.0 + float(i) * 2.0)
		_mark_line(a, a + Vector2(d * 6.0, 20.0), c, 1)


func _smear_claws(box: Rect2, c: Color, hot: Color, k: int) -> void:
	if k != 0:
		return
	var d: float = float(facing_f)
	var start: Vector2 = _claw_world()
	for i: int in 3:
		var off: float = float(i) * 7.0
		var a: Vector2 = start + Vector2(d * (4.0 + off * 0.5), 6.0 + off)
		var b: Vector2 = Vector2(box.position.x + (box.size.x - 4.0 - off * 0.4 if facing_f > 0 else 4.0 + off * 0.4), box.end.y - 10.0 + off * 0.3)
		_smear(a, b, hot if i == 1 else c, 9)


# ------------------------------------------------------------------ ember roll (dodge the crimson, parry the gold)
func _m_roll(j: Dictionary) -> void:
	var gold: bool = String(j.get("colour", "red")) == "gold"
	var cdark: Color = GOLD_DARK if gold else RED_DARK
	var cmid: Color = GOLD_MID if gold else RED_LINE
	var chot: Color = GOLD_HOT if gold else RED_HOT
	var zone: StringName = StringName(String(mv.get("zone", ""))) if mv.has("zone") else hero_zone()
	if mv["pre"]:
		if not mv.has("zone"):
			mv["zone"] = String(zone)
		_roll_pre(j, StringName(String(mv["zone"])))
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 40))
	var path: Array = mv["path"] as Array
	if t < tell:
		# the curl: crouch, then the ball at rest; from tick 8 it carries its colour and the path is drawn (the first two legs, solid)
		var from_c: int = int(j.get("colour_from_f", 8))
		if t < 10:
			_show("crouch_red" if t >= from_c else "crouch")
		else:
			_show_ball("gold" if gold else "red", 0) if t >= from_c else _show_ball("amber", 0)
		if t >= from_c:
			# the tell is her body: the colour on the curl, embers rising off it, claws scraping the floor; where the ball will first hit the wall a short streak (the lane mark, a source)
			_scrape(Vector2(_pos.x, floor_y - 2.0), 0, minf(1.0, float(t) / float(tell)))
			for i: int in mini(path.size() - 1, 2):
				var pt: Vector2 = path[i + 1] as Vector2
				var on_wall: bool = pt.x <= 80.0 or pt.x >= 880.0 or pt.x <= shaft_x0 + 30.0 or pt.x >= shaft_x1 - 30.0
				_landing_streak(pt + (Vector2(float(signi(int(_pos.x - pt.x))) * 20.0, 0.0) if on_wall else Vector2.ZERO), on_wall, chot if t >= tell - 12 else cmid, t >= tell - 12)
			if t % 4 == 0:
				_bit(_pos + Vector2(float(rng.randi_range(-22, 22)), -50.0), Vector2(0.0, -0.8), chot, 18, Vector2(1, 2))
		return
	var rt: int = t - tell
	hurtbox.enabled = false
	var spd: float = float((j.get("speed", [8.0, 9.0]) as Array)[phase - 1 if phase <= 2 else 1])
	if not mv.has("seg"):
		mv["seg"] = 0
		mv["roll_pos"] = path[0] as Vector2
		log_ev.append("roll_%s" % ("gold" if gold else "red"))
	var seg: int = int(mv["seg"])
	var p: Vector2 = mv["roll_pos"] as Vector2
	if seg >= path.size() - 1:
		_roll_end(p)
		return
	var target: Vector2 = path[seg + 1] as Vector2
	var d: Vector2 = target - p
	var step: float = minf(spd, d.length())
	var dir: Vector2 = d.normalized() if d.length() > 0.001 else Vector2.RIGHT
	p += dir * step
	mv["roll_pos"] = p
	if step < spd or p.distance_to(target) < 0.5:
		mv["seg"] = seg + 1
		if seg + 1 < path.size() - 1:
			Events.camera_shake.emit(2, 6)  # the ricochet
			log_ev.append("ricochet")
			for i: int in 8:
				_bit(p + Vector2(float(rng.randi_range(-8, 8)), float(rng.randi_range(-8, 8))), Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 0.4)), chot if i % 2 == 0 else cmid, 20, Vector2(2, 1))
	_pos = p
	facing_f = 1 if dir.x >= 0.0 else -1
	var fr: int = int(float(rt) / 2.0) % 8
	_show_ball("gold" if gold else "red", fr if dir.x >= 0.0 else (7 - fr))
	# its flame trail, in its own colour (the trail IS the colour: it reads at speed)
	_trail.push_front(p)
	if _trail.size() > 22:
		_trail.pop_back()
	if not _own_roll_trail():
		_ribbon = {"pts": _trail.duplicate(), "cols": [chot, cmid, cdark], "w": float(data().get("ribbon_w", 30.0))}  # Run 45 B: the new body's ball is ~100 px: a slimmer trail (data "ribbon_w")
	_bit(p + Vector2(float(rng.randi_range(-10, 10)), float(rng.randi_range(-10, 10))), Vector2(0.0, -0.5), chot, 14, Vector2(1, 2))
	var r: float = float(j.get("r", 24))
	var rect: Rect2 = Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
	if _hit(rect, gold, int(j.get("damage", 1)), _v2(j.get("knock", [260, -140]))):
		log_ev.append("roll_hit")
	glow.set(&"light_color", Color(1.0, 0.8, 0.3) if gold else Color(1.0, 0.25, 0.35))
	glow.set(&"light_energy", 0.6)
	if gold and parried:
		parried = false
		_parry_hit()
		mv["parried"] = true
		_roll_end(p, true)


func _roll_end(p: Vector2, was_parried: bool = false) -> void:
	_pos = Vector2(p.x, floor_y) if absf(p.y - floor_y) < 80.0 or hero_zone() == &"hall" else p
	if _pos.y < floor_y - 1.0 and hero_zone() == &"shaft":
		# in the shaft she cannot stand: she catches a face
		var side: int = 1 if _pos.x > (shaft_x0 + shaft_x1) * 0.5 else -1
		_pos.x = shaft_x1 if side > 0 else shaft_x0
		wall_side = side
		mv["on_wall"] = true
	mv["seg"] = 0
	mv.erase("roll_pos")
	glow.set(&"light_energy", 0.4)
	_finish(0, was_parried)


func _roll_pre(j: Dictionary, zone: StringName) -> void:
	mv["pre_t"] = int(mv["pre_t"]) + 1
	var spd: float = float((j.get("speed", [8.0, 9.0]) as Array)[phase - 1 if phase <= 2 else 1])
	var bounces: int = int((j.get("bounces", [1, 2]) as Array)[phase - 1 if phase <= 2 else 1])
	if int(moves_by_group.get(String(attack_id), 0)) <= 1:
		bounces = int(j.get("first_bounces", bounces))  # each colour is met ONCE ALONE first: one straight roll, no ricochet
	var r: float = float(j.get("r", 24))
	var hx: float = hero.global_position.x if hero != null else 480.0
	if zone == &"hall":
		var far_right: bool = hx < 480.0
		var x0: float = 880.0 if far_right else 80.0
		var xw: float = 70.0 if far_right else 890.0
		var yc: float = floor_y - 40.0  # the ball's hit rect tops out 62 px over the floor: a jump (80 px) clears it
		var dist: float = absf(x0 - hx)
		if dist < float(j.get("min_start_dist", 300)):
			x0 = 880.0 if hx < 480.0 else 80.0
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x, 50.0, 910.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		_show("stalk")
		var done: bool = _walk_to(x0, float((data().get("speed", {}) as Dictionary).get("run", 4.6)) + 1.0)
		if done or int(mv["pre_t"]) >= int(j.get("pre_max_f", 110)):
			var path: Array = [Vector2(_pos.x, yc), Vector2(xw, yc)]
			var legs: int = bounces
			var cur: float = xw
			var other: float = 890.0 if xw < 480.0 else 70.0
			for i: int in legs:
				var nx: float = other if (i == 1 or phase == 2) else (xw + (other - xw) * 0.55)
				if phase == 1:
					nx = xw + (other - xw) * 0.55
				path.append(Vector2(nx, yc))
				cur = nx
				other = xw if nx != xw else other
				xw = cur
			mv["path"] = path
			mv["pre"] = false
			mv["t"] = 0
			facing_f = 1 if (path[1] as Vector2).x > _pos.x else -1
	else:
		# the shaft: she curls on the face farther from him; the ball zig-zags down the column between the two faces (ricochet wall to wall)
		var side: int = -1 if hx > (shaft_x0 + shaft_x1) * 0.5 else 1  # +1 = the right face
		var xf: float = shaft_x1 - r if side > 0 else shaft_x0 + r
		var hy: float = hero.global_position.y if hero != null else 400.0
		var y0: float = clampf(hy - 150.0, 120.0, roof_y - 140.0)
		if _bound(Vector2(shaft_x1 if side > 0 else shaft_x0, y0), 24, 50.0):
			wall_side = side
			var path2: Array = [Vector2(xf, y0)]
			var cx: float = xf
			var cy: float = y0
			var n: int = bounces + 2
			for i: int in n:
				cx = (shaft_x0 + r) if cx > (shaft_x0 + shaft_x1) * 0.5 else (shaft_x1 - r)
				cy = minf(cy + 120.0, roof_y - 40.0)
				path2.append(Vector2(cx, cy))
			mv["path"] = path2
			mv["pre"] = false
			mv["t"] = 0
			mv["on_wall"] = false
			facing_f = -side


# ------------------------------------------------------------------ frost breath (be above it)
func _m_breath(j: Dictionary) -> void:
	if mv["pre"]:
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 60.0, 900.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre_t"] = int(mv["pre_t"]) + 1
		var ex: Array = j.get("end_x", [110, 850]) as Array
		var hx: float = hero.global_position.x if hero != null else 480.0
		var x0: float = float(ex[1]) if hx < 480.0 else float(ex[0])
		_show("stalk")
		if _walk_to(x0, float((data().get("speed", {}) as Dictionary).get("run", 4.6))) or int(mv["pre_t"]) >= int(j.get("pre_max_f", 120)):
			mv["pre"] = false
			mv["t"] = 0
			facing_f = 1 if x0 < 480.0 else -1
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 44))
	var bf: int = int(j.get("breath_f", 40))
	var ln: float = float(j.get("len", 600))
	var h0: float = float(j.get("h0", 30))
	var h1: float = float(j.get("h1", 72))
	var mouth: Vector2 = _pos + Vector2(float(facing_f) * 46.0, -52.0)
	var x_a: float = _pos.x + float(facing_f) * 48.0
	var x_b: float = x_a + float(facing_f) * ln
	if t < tell:
		_show("howl_red" if t >= int(j.get("red_from_f", 8)) else "howl")
		if t >= int(j.get("red_from_f", 8)):
			_mark_cone(x_a, x_b, h0, h1, RED_LINE if t >= tell - 12 else RED_MID)
		return
	if t < tell + bf:
		_show("howl_red")
		_mark_cone(x_a, x_b, h0, h1, RED_HOT)
		var bt: int = t - tell
		for i: int in 14:
			var along: float = rng.randf() * minf(ln, 30.0 + float(bt) * 26.0)
			var hh: float = lerpf(h0, h1, along / ln)
			var bp: Vector2 = Vector2(x_a + float(facing_f) * along, floor_y - 2.0 - rng.randf() * (hh - 2.0))
			_bit(bp, Vector2(float(facing_f) * rng.randf_range(2.5, 5.0), rng.randf_range(-0.3, 0.1)), [ICE_HI, ICE_MID, ICE_LO, ICE_HI][rng.randi_range(0, 3)], 10, Vector2(3, 2) if i % 3 == 0 else Vector2(2, 2))
		for i2: int in 4:
			var mp: Vector2 = Vector2(x_a + float(facing_f) * rng.randf() * 18.0, floor_y - rng.randf() * h0)
			_bit(mp, Vector2(float(facing_f) * 3.0, 0.0), ICE_HI, 6, Vector2(4, 3))
		if bt == 0:
			log_ev.append("breath")
		var reach_now: float = minf(ln, 40.0 + float(bt) * 24.0)
		var rect: Rect2 = Rect2(minf(x_a, x_a + float(facing_f) * reach_now), floor_y - h1, reach_now, h1)
		if _hit(rect, false, int(j.get("damage", 1)), _v2(j.get("knock", [140, -200]))):
			log_ev.append("breath_hit")
		return
	_finish(0)


func _mark_cone(x_a: float, x_b: float, h0: float, h1: float, c: Color) -> void:
	# a floor strip along the whole reach (a dithered pulse, 8 px) and a column at the far end up to the cone's top: the volume it fills is read from them, no outline
	var dirx: float = signf(x_b - x_a)
	var x0: float = minf(x_a, x_b)
	var bold: bool = bool(data().get("crack_flare", true))  # Run 41 E: the strip and the columns were a sparse dither (30 %, 6 px wide) that read as a dotted line: denser (56 %) and 8 px wide
	var dn: int = 9 if bold else 5
	var cw: float = 8.0 if bold else 6.0
	_mark_patch(Rect2(x0, floor_y - 8.0, absf(x_b - x_a), 8.0), c, 9 if bold else 6)
	_mark_patch(Rect2(x_b - cw * 0.5 + (cw * 0.5 if dirx > 0.0 else 0.0), floor_y - h1, cw, h1), c, dn)
	_mark_patch(Rect2(x_a - cw * 0.5, floor_y - h0, cw, h0), c, dn)


# ------------------------------------------------------------------ icicle shake (the roof's cracks mark the columns)
func _m_icicles(j: Dictionary) -> void:
	if mv["pre"]:
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 60.0, 900.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre"] = false
		mv["t"] = 0
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 40))
	var step_f: int = int(j.get("step_f", 10))
	if t == 0:
		_plan_icicles(j)
		log_ev.append("icicle_tell")
	if t < tell:
		_show("swipe_red" if t >= int(j.get("red_from_f", 8)) else "swipe")
		if t == int(j.get("slam_f", 16)):
			Events.camera_shake.emit(2, 10)
			add_hitstop(3)
			for i: int in 12:
				_bit(Vector2(_pos.x + float(rng.randi_range(-40, 40)), floor_y - 4.0), Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.8, -0.3)), ICE_HI, 24, Vector2(2, 2))
		return
	if t == tell:
		log_ev.append("icicle_fall")
	_show("crouch")
	var last: int = int(mv.get("last_fall", tell))
	if t >= last + 46:
		_finish(0)


func _plan_icicles(j: Dictionary) -> void:
	var cols: Dictionary = arena().get("icicle_cols", {}) as Dictionary
	var all_cols: Array[float] = []
	var left: Array = cols.get("left", []) as Array
	var right: Array = cols.get("right", []) as Array
	var hx: float = hero.global_position.x if hero != null else 480.0
	var clean: Array[float] = []
	for side_cols: Array in [left, right]:
		var best: float = float(side_cols[0])
		var bd: float = 1e9
		for c: Variant in side_cols:
			var d: float = absf(float(c) - hx)
			if d < bd:
				bd = d
				best = float(c)
		clean.append(best)
	# one clean lane per side: the column nearest to where he stands; a side he is far from keeps its nearest-to-the-open-column lane
	var order: Array[float] = []
	for c: Variant in left:
		order.append(float(c))
	for c: Variant in right:
		order.append(float(c))
	var step_f: int = int(j.get("step_f", 10))
	var tell: int = int(j.get("tell_f", 40))
	var n: int = 0
	var last: int = 0
	# they fall outward from the open column, 10 ticks apart: the column nearest the middle first
	var sorted: Array[float] = order.duplicate()
	sorted.sort_custom(func(a: float, b: float) -> bool: return absf(a - 480.0) < absf(b - 480.0))
	var idx: int = 0
	for x: float in sorted:
		if clean.has(x):
			idx += 1
			continue
		var fall_at: int = tell + (idx / 2) * step_f
		var ic: RimefangHazards.Icicle = RimefangHazards.Icicle.new()
		ic.x = x
		ic.y0 = roof_y + 8.0
		ic.mark_from = 8
		ic.fall_at = fall_at
		ic.grav = float(j.get("fall_g", 0.42))
		ic.w = float(j.get("w", 14))
		ic.h = float(j.get("h", 34))
		ic.damage = int(j.get("damage", 1))
		ic.knock = _v2(j.get("knock", [60, -160]))
		ic.owner_node = self
		ic.floor_y = floor_y
		ic.plats = platforms
		_hazards_root.add_child(ic)
		n += 1
		last = maxi(last, fall_at)
		idx += 1
	mv["last_fall"] = last
	mv["clean"] = clean


# ------------------------------------------------------------------ flame pounce (an aimed arc, Ichor fire where she lands)
func _m_pounce(j: Dictionary) -> void:
	if mv["pre"]:
		if bool(mv["on_wall"]):
			if _bound(Vector2(clampf(_pos.x + float(-wall_side) * 40.0, 60.0, 900.0), floor_y), 22, 40.0):
				mv["on_wall"] = false
			return
		mv["pre"] = false
		mv["t"] = 0
		mv["link"] = 0
		if hero != null:
			facing_f = 1 if hero.global_position.x >= _pos.x else -1
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 36))
	var lock: int = int(j.get("lock_f", 26))
	var fl: int = int(j.get("flight_f", 22))
	var apex: float = float(j.get("apex", 110))
	var red_from: int = int(j.get("red_from_f", 8))
	var link_n: int = int((j.get("chain", [0, 1]) as Array)[phase - 1 if phase <= 2 else 1])
	var seg: int = int(mv["link"])
	if t < tell:
		_show("crouch_red" if t >= red_from else "crouch")
		if hero != null and t <= lock:
			var tx: float = clampf(hero.global_position.x, 60.0, 900.0)
			mv["target"] = Vector2(tx, floor_y)
		var tg: Vector2 = mv.get("target", Vector2(_pos.x, floor_y)) as Vector2
		if t >= red_from:
			var c: Color = RED_HOT if t >= lock else RED_MID
			# the tell is her body (the crimson crouch, the glint in her eyes, claws scraping) and where she will land: a ragged dithered patch the width of the fire
			_eye_glint(c)
			_scrape(Vector2(_pos.x, floor_y - 2.0), 0, minf(1.0, float(t) / float(tell)))
			var fw: float = float(j.get("fire_w", 90))
			_mark_patch(Rect2(tg.x - fw * 0.5, floor_y - 10.0, fw, 10.0), c, 7 if t >= lock else 5)
		if t == lock:
			log_ev.append("pounce_locked")
			facing_f = 1 if tg.x >= _pos.x else -1
		mv["from"] = _pos
		return
	var ft: int = t - tell
	if ft < fl:
		hurtbox.enabled = true
		var from: Vector2 = mv["from"] as Vector2
		var tg2: Vector2 = mv["target"] as Vector2
		var k: float = float(ft + 1) / float(fl)
		var p: Vector2 = _arc_point(from + Vector2(0.0, -24.0), tg2 + Vector2(0.0, -24.0), k, apex)
		var dir: Vector2 = _arc_point(from + Vector2(0.0, -24.0), tg2 + Vector2(0.0, -24.0), minf(1.0, k + 0.05), apex) - p
		_pos = p + Vector2(0.0, 24.0)
		_show_pounce(dir, true)
		_trail.push_front(p)
		if _trail.size() > 12:
			_trail.pop_back()
		_ribbon = {"pts": _trail.duplicate(), "cols": [AMBER_HOT, RED_LINE, RED_DARK], "w": 16.0}
		var w: float = float(j.get("w", 58))
		var h: float = float(j.get("h", 30))
		if _hit(Rect2(p - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), false, int(j.get("damage", 1)), _v2(j.get("knock", [200, -150]))):
			log_ev.append("pounce_hit")
		if ft == 0:
			log_ev.append("pounce")
		return
	if ft == fl:
		# the landing: Ichor fire where she comes down, dust and embers
		_pos.y = floor_y
		Events.camera_shake.emit(2, 8)
		var fw: float = float(j.get("fire_w", 90))
		var fire: RimefangHazards.FirePatch = RimefangHazards.FirePatch.new()
		fire.x0 = _pos.x - fw * 0.5
		fire.w = fw
		fire.floor_y = floor_y
		fire.life = int(j.get("fire_f", 90))
		fire.hit_every = int(j.get("fire_hit_f", 45))
		fire.damage = int(j.get("damage", 1))
		fire.owner_node = self
		_hazards_root.add_child(fire)
		_fires.append(fire)
		for i: int in 14:
			_bit(Vector2(_pos.x + float(rng.randi_range(-30, 30)), floor_y - 2.0), Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-2.0, -0.4)), AMBER_HOT if i % 3 == 0 else RED_LINE, 26, Vector2(2, 2))
		log_ev.append("pounce_land")
	_show("crouch")
	if seg < link_n:
		var link: int = int(j.get("link_f", 26))
		var lt: int = ft - fl
		if lt >= link:
			# the second pounce of a phase-2 chain: a fresh tell of `link` ticks is not needed (rule: a link >= 20), the arc is drawn from the landing
			mv["link"] = seg + 1
			mv["t"] = tell - int(j.get("link_f", 26))  # re-enter the tell at its last `link` ticks, the lock inside it
			mv["target"] = Vector2(clampf(hero.global_position.x if hero != null else _pos.x, 60.0, 900.0), floor_y)
			_marked.clear()
			log_ev.append("pounce_link")
		else:
			var tg3: Vector2 = Vector2(clampf(hero.global_position.x if hero != null else _pos.x, 60.0, 900.0), floor_y)
			var fw3: float = float(j.get("fire_w", 90))
			_mark_patch(Rect2(tg3.x - fw3 * 0.5, floor_y - 10.0, fw3, 10.0), RED_MID, 5)
		return
	if ft - fl >= 8:
		_finish(0)


# ------------------------------------------------------------------ wall leap (a solid line shows the path; the cling height tells the lane)
func _faces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Variant in (arena().get("ice_faces", []) as Array):
		out.append(f as Dictionary)
	return out


func _m_leap(j: Dictionary) -> void:
	var zone: StringName = StringName(String(mv.get("zone", ""))) if mv.has("zone") else hero_zone()
	if mv["pre"]:
		if not mv.has("zone"):
			mv["zone"] = String(zone)
			zone = StringName(String(mv["zone"]))
			_leap_plan(zone)
		var spot: Vector2 = mv["spot"] as Vector2
		if bool(mv["on_wall"]) and absf(_pos.x - spot.x) < 2.0 and absf(_pos.y - spot.y) < 4.0:
			mv["pre"] = false
			mv["t"] = 0
			mv["link"] = 0
			return
		mv["pre_t"] = int(mv["pre_t"]) + 1
		if _bound(spot, int((data().get("speed", {}) as Dictionary).get("bound_f", 22)), 60.0) or int(mv["pre_t"]) >= int(j.get("pre_max_f", 70)):
			_pos = spot
			mv["on_wall"] = true
			wall_side = int(mv["wall_side"])
			mv["pre"] = false
			mv["t"] = 0
			mv["link"] = 0
			Events.camera_shake.emit(1, 4)
		return
	var t: int = int(mv["t"])
	mv["t"] = t + 1
	var tell: int = int(j.get("tell_f", 40))
	var lock: int = int(j.get("lock_f", 28))
	var red_from: int = int(j.get("red_from_f", 8))
	var link_n: int = int((j.get("chain", [0, 1]) as Array)[phase - 1 if phase <= 2 else 1])
	var seg: int = int(mv["link"])
	if t < tell:
		_show("cling_red" if t >= red_from else "cling", wall_side)
		if hero != null and t <= lock:
			mv["aim"] = _hero_c()
		var aim: Vector2 = mv.get("aim", _hero_c()) as Vector2
		var origin: Vector2 = _pos + Vector2(float(-wall_side) * 10.0, -30.0)
		var end: Vector2 = _leap_end(origin, aim)
		mv["end"] = end
		mv["origin"] = origin
		if t >= red_from:
			# no ray (lead, 00:55): the tell is the cling HEIGHT (the lane), the crimson cracks, the glint in her eyes, claws scraping the wall where she pushes off, and a short streak
			# where she will land (a source on the face or the floor)
			var hot: bool = t >= lock
			_eye_glint(RED_HOT if hot else RED_MID)
			_scrape(_pos + Vector2(float(-wall_side) * 2.0, -20.0), -wall_side, minf(1.0, float(t - red_from) / float(maxi(1, tell - red_from))))
			var onv: bool = absf(end.y - (floor_y - 30.0)) > 6.0 and (end.x <= 30.0 or end.x >= 930.0 or absf(end.x - shaft_x0) < 8.0 or absf(end.x - shaft_x1) < 8.0)
			_landing_streak(Vector2(end.x, end.y + (30.0 if not onv else 0.0)) if onv else Vector2(end.x, floor_y), onv, RED_HOT if hot else RED_MID, hot)
		if t == lock:
			log_ev.append("leap_locked")
		return
	var ft: int = t - tell
	var origin2: Vector2 = mv["origin"] as Vector2
	var end2: Vector2 = mv["end"] as Vector2
	var dist: float = origin2.distance_to(end2)
	var spd: float = float(j.get("speed", 14.0))
	var fl: int = maxi(1, ceili(dist / spd))
	if ft < fl:
		hurtbox.enabled = true
		mv["on_wall"] = false
		var k: float = float(ft + 1) / float(fl)
		var p: Vector2 = origin2.lerp(end2, k)
		var dir: Vector2 = end2 - origin2
		_pos = p + Vector2(0.0, 30.0)
		facing_f = 1 if dir.x >= 0.0 else -1
		_show_pounce(dir, true)
		_trail.push_front(p)
		if _trail.size() > 12:
			_trail.pop_back()
		_ribbon = {"pts": _trail.duplicate(), "cols": [RED_HOT, RED_LINE, RED_DARK], "w": 14.0}
		if ft % 3 == 0:
			_smear(p - dir.normalized() * 8.0, p + dir.normalized() * 22.0, RED_LINE, 6)
		var w: float = float(j.get("w", 56))
		var h: float = float(j.get("h", 34))
		if _hit(Rect2(p - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), false, int(j.get("damage", 1)), _v2(j.get("knock", [180, -120]))):
			log_ev.append("leap_hit")
		if ft == 0:
			log_ev.append("leap")
		return
	if ft == fl:
		# she lands where the line ends: on the far face (she clings), or the floor
		var on_face: bool = false
		for f: Dictionary in _faces() + _hall_faces():
			if absf(end2.x - float(f["x"])) < 14.0 and end2.y > float(f["y0"]) and end2.y < float(f["y1"]):
				on_face = true
				wall_side = 1 if String(f["side"]) == "right" else -1
				_pos = Vector2(float(f["x"]), end2.y + 30.0)
		if not on_face:
			_pos = Vector2(end2.x, floor_y)
			mv["on_wall"] = false
		else:
			mv["on_wall"] = true
		Events.camera_shake.emit(2, 8)
		for i: int in 8:
			_bit(end2 + Vector2(float(rng.randi_range(-6, 6)), float(rng.randi_range(-6, 6))), Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 0.6)), ICE_HI, 18, Vector2(2, 1))
		log_ev.append("leap_land")
	var lt: int = ft - fl
	if bool(mv["on_wall"]):
		_show("cling", wall_side)
	else:
		_show("crouch")
	if seg < link_n:
		var link: int = int(j.get("link_f", 24))
		if lt >= link:
			# the chain: back across the way she came, the line drawn from the landing, locked 12 ticks before the leap
			mv["link"] = seg + 1
			mv["t"] = tell - link
			mv["aim"] = _hero_c()
			_marked.clear()
			log_ev.append("leap_link")
		else:
			if bool(mv["on_wall"]):
				var o3: Vector2 = _pos + Vector2(float(-wall_side) * 10.0, -30.0)
				var e3: Vector2 = _leap_end(o3, _hero_c())
				_eye_glint(RED_MID)
				_scrape(_pos + Vector2(float(-wall_side) * 2.0, -20.0), -wall_side, 0.6)
				var onv3: bool = e3.x <= 30.0 or e3.x >= 930.0 or absf(e3.x - shaft_x0) < 8.0 or absf(e3.x - shaft_x1) < 8.0
				_landing_streak(e3 if onv3 else Vector2(e3.x, floor_y), onv3, RED_MID, false)
		return
	if lt >= 6:
		_finish(0)


func _hall_faces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Variant in (arena().get("hall_faces", []) as Array):
		out.append(f as Dictionary)
	return out


## Where she clings for this leap: the face FARTHER from him, at the lane nearest his height (so the tell is on screen and the line crosses him).
func _leap_plan(zone: StringName) -> void:
	var hx: float = hero.global_position.x if hero != null else 480.0
	var hy: float = hero.global_position.y - 24.0 if hero != null else 400.0
	var faces: Array[Dictionary] = _faces() if zone == &"shaft" else _hall_faces()
	var lanes: Array = arena().get("lanes_shaft" if zone == &"shaft" else "lanes_hall", []) as Array
	var best_f: Dictionary = faces[0]
	var bd: float = -1.0
	for f: Dictionary in faces:
		var d: float = absf(float(f["x"]) - hx)
		if d > bd:
			bd = d
			best_f = f
	var best_y: float = float(lanes[0])
	var by: float = 1e9
	for l: Variant in lanes:
		var dy: float = absf(float(l) - hy)
		if dy < by:
			by = dy
			best_y = float(l)
	mv["spot"] = Vector2(float(best_f["x"]), best_y + 30.0)
	mv["wall_side"] = 1 if String(best_f["side"]) == "right" else -1


## The end of the leap's line: from `a` through `aim`, to the first surface (the far face, the floor, the roof of the column).
func _leap_end(a: Vector2, aim: Vector2) -> Vector2:
	var d: Vector2 = (aim - a)
	if d.length() < 8.0:
		d = Vector2(float(-wall_side), 0.2)
	d = d.normalized()
	var best: float = 900.0
	var zone_shaft: bool = a.y < roof_y - 6.0
	var x_min: float = shaft_x0 if zone_shaft else 24.0
	var x_max: float = shaft_x1 if zone_shaft else 936.0
	if absf(d.x) > 0.001:
		var tx: float = ((x_max if d.x > 0.0 else x_min) - a.x) / d.x
		if tx > 0.0:
			best = minf(best, tx)
	if d.y > 0.001:
		var ty: float = ((floor_y - 30.0 if not zone_shaft else roof_y - 30.0) - a.y) / d.y
		if ty > 0.0:
			best = minf(best, ty)
	elif d.y < -0.001:
		var ty2: float = ((70.0 if zone_shaft else roof_y + 60.0) - a.y) / d.y
		if ty2 > 0.0:
			best = minf(best, ty2)
	return a + d * best


# ------------------------------------------------------------------ hits on her
func _on_hit(info: HitInfo) -> bool:
	if state in [&"intro", &"ignite", &"kill", &"spare", &"done"]:
		return false
	if state == &"plea":
		_begin_kill()
		return true
	var dealt: int = health.take(maxi(1, info.damage))
	if dealt > 0:
		hits_taken += 1
		last_hit_tick = tick
		if HitFeedback.on():
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})
	if health.hp <= int(data().get("plea_hp", 1)) and state != &"plea":
		_begin_plea()
	elif phase == 1 and state != &"ignite" and hp_ratio() <= float(data().get("phase2_at", 0.5)) and phase2_on():
		_begin_ignite()
	return true


func feedback_weight() -> StringName:
	return &"boss"


func feedback_flash(tail: int, gold: bool) -> void:
	var r: HitReaction = HitReaction.of(self)
	r.max_flash_f = 2
	r.fill_f = 0
	r.flash(body, tail, gold)


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_worm"


# ------------------------------------------------------------------ phase 2: the ignition (she howls, the cracks flare, the cracks reach her face)
func _clear_hazards() -> void:
	for c: Node in _hazards_root.get_children():
		c.queue_free()
	_fires.clear()
	_bits.clear()
	_trail.clear()
	_smears.clear()


func _begin_ignite() -> void:
	_clear_hazards()
	set_state(&"ignite")
	state_f = -1
	health.invulnerable = true
	mv = {"on_wall": false}
	_pos.y = floor_y
	HitFeedback.phase_beat(self)
	_moment(&"ignite")


func _moment(kind: StringName) -> void:
	var freeze: int = 12
	add_hitstop(freeze)
	if hero != null:
		hero.add_hitstop(freeze)
	Events.camera_shake.emit(2, 8)
	still_until = tick + freeze + 30
	var sp: StringName = R29Fx.crunch_spark("boss_big", &"hit_spark")
	var burst: bool = false
	if FxSpawner.has_fx(sp):
		FxSpawner.spawn_in(get_tree(), sp, global_position.round(), 1, 0.0)
		burst = true
	moment_log.append({"kind": kind, "freeze": freeze, "shake_px": 2, "still": 30, "burst": burst})


func _tick_ignite() -> void:
	var t: int = state_f
	_show("howl_red" if t < 60 else "howl")
	if t == 30 or t == 60:
		for i: int in 18:
			_bit(_pos + Vector2(float(rng.randi_range(-26, 26)), -50.0 + float(rng.randi_range(-30, 30))), Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-2.4, -0.6)), AMBER_HOT if i % 2 == 0 else RED_LINE, 34, Vector2(2, 2))
	if t % 4 == 0:
		_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -30.0 + float(rng.randi_range(-30, 30))), Vector2(0.0, -0.8), AMBER_MID, 28, Vector2(1, 2))
	if t == 40:
		Events.camera_shake.emit(2, 14)
	glow.set(&"light_energy", 0.5 + 0.5 * absf(sin(float(t) * 0.12)))
	if t >= int(data().get("ignite_f", 100)):
		phase = 2
		health.invulnerable = false
		phase_changed.emit(2)
		log_ev.append("phase2")
		set_state(&"idle")
		state_f = -1
		gap_f = 40


# ------------------------------------------------------------------ the end: she lies beaten; ATTACK = kill, HOLD INTERACT = spare
func _begin_plea() -> void:
	_clear_hazards()
	var hx: float = hero.global_position.x if hero != null else 480.0
	var best: float = 480.0
	var bd: float = -1.0
	for x: float in [140.0, 300.0, 480.0, 660.0, 820.0]:
		var d: float = absf(x - hx)
		if d > bd and d >= 140.0:
			bd = d
			best = x
	_plea_x = best
	mv = {"on_wall": false}
	# R61B begin
	if R61Scope.no_choice():
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no plea at all (no plea state, no plea moment): its own death
		return
	# R61B end
	set_state(&"plea")
	state_f = -1
	hold_f = 0
	hurtbox.enabled = true
	_moment(&"plea")
	log_ev.append("plea")


func plea_spot() -> Vector2:
	return Vector2(_plea_x if _plea_x >= 0.0 else 480.0, floor_y)


func _tick_plea() -> void:
	_show("ending")
	glow.set(&"light_energy", 0.25)
	if tick < still_until:
		return
	var sp: Vector2 = plea_spot()
	_pos = _pos.lerp(sp, 0.1)
	if hero == null:
		return
	hold_f = BossChoice.spare_tick(hero, global_position, hold_f, data())
	if BossChoice.spared(hold_f, data()):
		_begin_spare()


func _begin_kill() -> void:
	set_state(&"kill")
	state_f = -1
	result = &"killed"
	result_memory = &"killed"
	hurtbox.enabled = false
	_kill_k = 0
	if BossDeath.on():
		_death = BossDeath.begin(self, &"rimefang", hero)  # Run 45 B: freeze, every shot gone, the hero safe, a heavy shake + a light flash
		_death.control_returned.connect(_death_over)
	else:
		Events.camera_shake.emit(3, 16)
	log_ev.append("kill")


## BossDeath asks every boss to drop its own hostile leftovers (the fire patches, the icicles, the embers and smears) on the killing blow.
func clear_hazards_for_death() -> void:
	_clear_hazards()


func _exit_tree() -> void:
	if _death != null:
		_death.release()  # a freed room never leaves the hero locked


## The controls are back: the room hears the fight is over.
func _death_over() -> void:
	if _kill_over:
		return
	_kill_over = true
	fight_over.emit(&"killed")
	Events.boss_defeated.emit(self, &"killed")


## Run 45 B: Rimefang's death on the one system: 0 it buckles (the crouch drawing), 1 it heaves (the pant), 2 and 3 it lies down (the ending), the cracks going out in steps; then the
## dither eats it into Ichor. The idle and the stalk are never shown again. (Item 4's new body brings its own four collapse drawings.)
func _tick_kill_r45() -> void:
	_death.tick()
	var pz: int = _death.pose_index()
	_show("ending")  # INTERIM: the old body has no collapse drawings (crouch and pant STAND): the new body's death clip (item 4) brings the 4 poses; until then the lying still, flinching and going dark
	if pz == 0:
		body.position.y -= 3.0 if _death.t < 8 else 0.0
	var step: float = 1.0 if pz == 0 else (0.6 if pz == 1 else (0.25 if pz == 2 else 0.0))
	glow.set(&"light_energy", 0.8 * step)
	glow.set(&"light_color", Color(0.9, 0.5, 0.2))
	body.modulate = Color.WHITE.lerp(KILL_TINT, 1.0 - step)
	if state_f % 7 == 0 and pz < 3:
		_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -34.0), Vector2(0.0, -0.5), AMBER_MID if pz < 2 else AMBER_DARK, 30, Vector2(1, 2))
	# R58B begin: no dither into gold-edged Ichor: the husk stays (R58 BOSS STANDARD)
	if not R58Scope.boss_std():
		_death.apply_dissolve(body, _pos.y, 64.0)
	if _death.gone:
		visible = R58Scope.boss_std()
		set_state(&"done")
	# R58B end


func _tick_kill() -> void:
	if _death != null:
		_tick_kill_r45()
		return
	_show("ending")
	var k: int = state_f
	var step: float = 1.0 if k < 40 else (0.55 if k < 70 else (0.25 if k < 100 else 0.0))
	glow.set(&"light_energy", 0.8 * step)
	glow.set(&"light_color", Color(0.9, 0.5, 0.2))
	body.modulate = Color.WHITE.lerp(KILL_TINT, 1.0 - step)
	if k % 7 == 0 and k < 100:
		_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -34.0), Vector2(0.0, -0.5), AMBER_MID if k < 60 else AMBER_DARK, 30, Vector2(1, 2))
	if k == 24:
		fight_over.emit(&"killed")
		Events.boss_defeated.emit(self, &"killed")
	if k >= 170:
		set_state(&"done")


func _begin_spare() -> void:
	set_state(&"spare")
	state_f = -1
	result = &"spared"
	result_memory = &"spared"
	hurtbox.enabled = false
	log_ev.append("spare")


func _tick_spare() -> void:
	var k: int = state_f
	body.modulate = Color.WHITE.lerp(SPARE_TINT, minf(1.0, float(k) / 80.0))
	glow.set(&"light_color", Color(0.5, 0.85, 0.9))
	glow.set(&"light_energy", 0.4)
	if k < 70:
		_show("ending")
	else:
		_show("stalk")
		_walk_to(arena_rect.end.x + 90.0, 1.0)
	if k % 9 == 0 and k < 120:
		_bit(_pos + Vector2(float(rng.randi_range(-30, 30)), -34.0), Vector2(0.0, -0.4), COOL, 30, Vector2(1, 2))
	if k == 90:
		fight_over.emit(&"spared")
		Events.boss_defeated.emit(self, &"spared")
	if k >= 170:
		set_state(&"done")


## A finished fight on re-entering the arena: she is where the choice left her, still.
func set_done(res: StringName) -> void:
	result = res
	started = false
	hurtbox.enabled = false
	set_state(&"done")
	if res == &"killed":
		_pos = Vector2(480.0, floor_y)
		_show("ending")
		body.modulate = KILL_TINT
		if BossDeath.on():
			# R58B begin: with R58 BOSS STANDARD its husk lies there (was `visible = false`: it dissolved into Ichor; the hall empty on re-entry)
			visible = R58Scope.boss_std()
			# R58B end
	else:
		_pos = Vector2(arena_rect.end.x + 90.0, floor_y)
		_show("stalk")
		body.modulate = SPARE_TINT
	_place()


# ------------------------------------------------------------------ drawing: which picture, where
func _tex(name: String) -> Texture2D:
	if not tex.has(name):
		var path: String = ART + name + ".png"
		tex[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return tex[name]


## One of the baked drawings by name (phase 2 uses the `_p2` drawing where there is one), anchored on its anchor pixel; `side` mirrors it.
func _show(name: String, side: int = 0) -> void:
	var nm: String = name
	if phase >= 2 and ResourceLoader.exists(ART + name + "_p2.png"):
		nm = name + "_p2"
	var t: Texture2D = _tex(nm)
	if t == null:
		t = _tex("stalk")
		nm = "stalk"
	var a: Array = anchors().get(nm, [t.get_width() / 2, t.get_height() - 1]) as Array
	var flip: bool
	if name.begins_with("cling"):
		flip = side < 0  # the drawing has the wall on its right
	else:
		flip = facing_f < 0
	pose = name
	body.texture = t
	body.flip_h = flip
	var ax: float = float(a[0])
	var ay: float = float(a[1])
	body.position = Vector2(-(float(t.get_width() - 1) - ax) if flip else -ax, -ay)
	_set_hurtbox(name)


func _show_ball(colour: String, frame: int) -> void:
	var nm: String = "ball_%s_%d" % [colour, frame % 8]
	var t: Texture2D = _tex(nm)
	if t == null:
		return
	pose = nm
	body.texture = t
	body.flip_h = false
	body.position = Vector2(-45.0, -45.0)
	hurtbox.rect = Rect2(-28, -28, 56, 56)


## A pounce-like pose along a direction: the baked bin nearest its angle (-75 .. +75 deg off horizontal, mirrored when she goes left).
func _show_pounce(dir: Vector2, red: bool) -> void:
	var d: Vector2 = dir
	if d.length() < 0.01:
		d = Vector2(float(facing_f), 0.0)
	var ang: float = rad_to_deg(atan2(d.y, absf(d.x)))
	var bin: int = clampi(roundi((ang + 75.0) / 15.0), 0, 10)
	var nm: String = ("pounce_red_%d" if red else "pounce_%d") % bin
	var t: Texture2D = _tex(nm)
	if t == null:
		return
	var a: Array = anchors().get(nm, [t.get_width() / 2, t.get_height() / 2]) as Array
	var flip: bool = d.x < 0.0
	pose = nm
	body.texture = t
	body.flip_h = flip
	body.position = Vector2(-(float(t.get_width() - 1) - float(a[0])) if flip else -float(a[0]), -float(a[1]))
	hurtbox.rect = Rect2(-30, -22, 60, 44)


func _set_hurtbox(name: String) -> void:
	if name.begins_with("cling"):
		hurtbox.rect = Rect2(-40, -60, 40, 100) if wall_side > 0 else Rect2(0, -60, 40, 100)
	elif name.begins_with("swipe") or name.begins_with("strike"):
		hurtbox.rect = Rect2(-30, -90, 60, 90)
	elif name.begins_with("howl"):
		hurtbox.rect = Rect2(-34, -86, 68, 86)
	elif name == "ending":
		hurtbox.rect = Rect2(-44, -30, 88, 30)
	else:
		hurtbox.rect = Rect2(-36, -50, 72, 50)


func _place() -> void:
	global_position = _pos.round()
	fx.global_position = Vector2.ZERO
	_hazards_root.global_position = Vector2.ZERO
	# the crack light: dim amber at rest, crimson on a tell, gold on the parry strike
	var c: Color = Color(1.0, 0.55, 0.15)
	var e: float = 0.28
	if pose.ends_with("_red") or pose.begins_with("ball_red") or pose.begins_with("pounce_red"):
		c = Color(1.0, 0.22, 0.3)
		e = 0.5
	elif pose.ends_with("_gold") or pose.begins_with("ball_gold"):
		c = Color(1.0, 0.8, 0.3)
		e = 0.5
	elif pose == "pant" or pose == "ending":
		e = 0.1
	if state != &"kill" and state != &"spare" and state != &"roll_light":
		glow.set(&"light_color", c)
		glow.set(&"light_energy", e)
	glow.position = Vector2(0.0, -40.0) if not pose.begins_with("ball") else Vector2.ZERO
	fx.queue_redraw()
	visual.z_index = 0
	if state != &"kill" and state != &"spare" and state != &"done":
		body.modulate = Color.WHITE


func _v2(v: Variant) -> Vector2:
	var a: Array = v as Array
	return Vector2(float(a[0]), float(a[1]))


# ------------------------------------------------------------------ drawing: the marks, lines, smears, embers (whole pixels, world coordinates)
func _draw_fx() -> void:
	for l: Dictionary in _lines:
		_pline(l["a"] as Vector2, l["b"] as Vector2, l["c"] as Color)
	for r: Dictionary in _rects:
		var rc: Rect2 = r["r"] as Rect2
		var c: Color = r["c"] as Color
		var ix: int = int(rc.position.x)
		var iy: int = int(rc.position.y)
		var iw: int = int(rc.size.x)
		var ih: int = int(rc.size.y)
		if bool(r["fill"]):
			var d: int = int(r["dither"])
			if d <= 0:
				fx.draw_rect(Rect2(ix, iy, iw, ih), c)
			else:
				for y: int in range(0, ih):
					for x: int in range(0, iw):
						if (x + y) % d == 0:
							fx.draw_rect(Rect2(ix + x, iy + y, 1, 1), c)
		else:
			fx.draw_rect(Rect2(ix, iy, iw, 1), c)
			fx.draw_rect(Rect2(ix, iy + ih - 1, iw, 1), c)
			fx.draw_rect(Rect2(ix, iy, 1, ih), c)
			fx.draw_rect(Rect2(ix + iw - 1, iy, 1, ih), c)
	for pt: Dictionary in _patches:
		var rc2: Rect2 = pt["r"] as Rect2
		var c3: Color = pt["c"] as Color
		var dens: int = int(pt["dens"])
		var bayer: Array = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
		var phase_t: int = (tick / 4) % 4
		var px: int = int(rc2.position.x)
		var py: int = int(rc2.position.y)
		var pw: int = int(rc2.size.x)
		var ph: int = int(rc2.size.y)
		for yy: int in range(0, ph):
			for xx: int in range(0, pw):
				var edge: int = mini(mini(xx, pw - 1 - xx), mini(yy, ph - 1 - yy))
				var d2: int = dens - (2 if edge == 0 else (1 if edge == 1 else 0))
				if int(bayer[((yy + phase_t) % 4) * 4 + (xx % 4)]) < d2:
					fx.draw_rect(Rect2(px + xx, py + yy, 1, 1), c3)
	for s: Dictionary in _smears:
		var age: float = float(int(s["age"]))
		var life: float = float(maxi(1, int(s["life"])))
		var a: Vector2 = s["a"] as Vector2
		var b: Vector2 = s["b"] as Vector2
		var c2: Color = s["c"] as Color
		var head: float = clampf((age + 1.0) / (life * 0.4), 0.0, 1.0)
		var tail: float = clampf((age - life * 0.3) / (life * 0.7), 0.0, 1.0)
		var n: int = 18
		var prev: Vector2 = Vector2.ZERO
		var have: bool = false
		for i: int in range(0, n + 1):
			var u: float = float(i) / float(n)
			if u > head or u < tail:
				have = false
				continue
			var p: Vector2 = a.lerp(b, u)
			p.x -= sin(u * PI) * 14.0 * float(facing_f)  # bowed back over the swing
			p.y -= sin(u * PI) * 6.0
			if have:
				_pline(prev, p, c2)
				_pline(prev + Vector2(0.0, 1.0), p + Vector2(0.0, 1.0), c2)
			prev = p
			have = true
	if not _ribbon.is_empty():
		var pts: Array = _ribbon["pts"] as Array
		var cols: Array = _ribbon["cols"] as Array
		var wmax: float = float(_ribbon["w"])
		var smooth: bool = bool(data().get("smooth_ribbon", false))  # Run 45 B: the taper runs along every column, not once per segment (the stair-stepped flat wedge of Run 44's smaller ball)
		for k: int in range(0, pts.size() - 1):
			var a3: Vector2 = pts[k] as Vector2
			var b3: Vector2 = pts[k + 1] as Vector2
			var taper: float = 1.0 - float(k) / float(maxi(1, pts.size()))
			var half: int = maxi(1, int(wmax * 0.5 * taper))
			var steps: int = maxi(1, int(a3.distance_to(b3)))
			var col: Color = cols[0] as Color if k < 3 else (cols[1] as Color if k < 9 else cols[2] as Color)
			for st: int in range(steps):
				var q: Vector2 = a3.lerp(b3, float(st) / float(steps))
				if smooth:
					half = maxi(1, int(wmax * 0.5 * (1.0 - (float(k) + float(st) / float(steps)) / float(maxi(1, pts.size())))))
				var hh2: int = half if (st + k) % 2 == 0 or k < 4 else maxi(1, half - 1)
				if k > 8 and (st + k) % 3 == 0:
					continue
				fx.draw_rect(Rect2(int(q.x), int(q.y) - hh2, 1, hh2 * 2), col)
	for b2: Dictionary in _bits:
		var p2: Vector2 = b2["p"] as Vector2
		var sz: Vector2 = b2["s"] as Vector2
		fx.draw_rect(Rect2(int(p2.x), int(p2.y), int(sz.x), int(sz.y)), b2["c"] as Color)
	_draw_crack_flare()


## Run 41 E (brief item 3, "danger the brightest thing on screen"): on a danger tell the crimson cracks of her coat (the pixels of the *_red drawing) grow a hot rim round themselves as the tell runs out
## and, in its last 14 ticks, pulse to a pale-hot pink: the one brightest and most saturated mark on screen, drawn from her own cracks (whole pixels, no blur, no body glow). data/bosses/rimefang.json "crack_flare" false = Run 40 exactly.
static var _crack_px: Dictionary = {}  ## texture path -> PackedVector2Array of the drawing's crimson pixels


func _cracks_of(t: Texture2D) -> PackedVector2Array:
	var key: String = t.resource_path
	if _crack_px.has(key):
		return _crack_px[key] as PackedVector2Array
	var out: PackedVector2Array = PackedVector2Array()
	var img: Image = t.get_image()
	if img != null:
		for y: int in img.get_height():
			for x: int in img.get_width():
				var p: Color = img.get_pixel(x, y)
				if p.a > 0.5 and p.r > 0.7 and p.g < 0.45 and p.b < 0.52:
					out.append(Vector2(float(x), float(y)))
	_crack_px[key] = out
	return out


func _draw_crack_flare() -> void:
	if not bool(data().get("crack_flare", true)) or state != &"attack" or mv.is_empty() or bool(mv.get("pre", true)) or not pose.ends_with("_red") or body.texture == null:
		return
	var j: Dictionary = (data()["moves"] as Dictionary).get(String(attack_id), {}) as Dictionary
	var tell: int = int(j.get("tell_f", 40))
	var from_c: int = int(j.get("red_from_f", j.get("colour_from_f", 8)))
	var t: int = int(mv.get("t", 0))
	if t < from_c or t > tell + 2:
		return
	var k: float = clampf(float(t - from_c) / float(maxi(1, tell - from_c)), 0.0, 1.0)
	var tex: Texture2D = body.texture
	var cr: PackedVector2Array = _cracks_of(tex)
	if cr.is_empty():
		return
	var w: int = tex.get_width()
	var origin: Vector2 = body.global_position.round()
	var seen: Dictionary = {}
	for c: Vector2 in cr:
		var px: int = (w - 1 - int(c.x)) if body.flip_h else int(c.x)
		seen[Vector2i(px, int(c.y))] = true
	var rim: int = 1 if k >= 0.3 else 0
	var pulse: bool = t >= tell - 14 and (t / 3) % 2 == 0
	if rim > 0:
		for q: Vector2i in seen.keys():
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = q + d
				if seen.has(n):
					continue
				if k < 0.7 and (n.x + n.y) % 2 != 0:  # a dithered rim first, a solid one in the last third
					continue
				fx.draw_rect(Rect2(origin.x + float(n.x), origin.y + float(n.y), 1.0, 1.0), RED_LINE if not pulse else RED_HOT)
	for q2: Vector2i in seen.keys():
		fx.draw_rect(Rect2(origin.x + float(q2.x), origin.y + float(q2.y), 1.0, 1.0), Color("ffc8d0") if pulse else (RED_HOT if k >= 0.3 else RED_LINE))


func _pline(a: Vector2, b: Vector2, c: Color) -> void:
	var x0: int = roundi(a.x)
	var y0: int = roundi(a.y)
	var x1: int = roundi(b.x)
	var y1: int = roundi(b.y)
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	var guard: int = 0
	while guard < 2000:
		guard += 1
		fx.draw_rect(Rect2(x0, y0, 1, 1), c)
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
