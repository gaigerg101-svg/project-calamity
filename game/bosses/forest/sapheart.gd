class_name Sapheart
extends Actor
## Run 28 lane B: THE SAPHEART, the Ichor Forest's boss, phase 1 (docs/goal28/BOSSES.md section 1). The Greatwood's heart, a split seed of
## wet bark and mould, hangs in front of the trunk's hollow on three root tendrils and fights like a Terraria boss: few drawn poses (idle with
## a 2-frame pulse, the tell with the slit torn open on the crimson-magenta seed, the dash), the variety from patterns:
##   volley     5 thorned spores in a 60 deg fan, slow, turning toward him for 40 ticks (walk a gap, or dash through)
##   root_row   3 roots burst from the floor, the first under him, walking away (step out of the first crack, then stand)
##   slam       a tendril lifts, locks on his x, slams the floor (one step)
##   lance      a horizontal sap beam across the arena, low (jump it) or high (stay on the floor, off the shelves); the walls mark the height
##   pod        the parry lesson: a thorn pod lands at his feet, its thorns glint GOLD, it bursts; a perfect parry sends it into the heart and
##              the heart FALLS OPEN for 120 ticks (x2 damage)
##   seedlings  two 1-HP crawlers drip from the slit (at most every 20 s, at most 4 alive)
## Fairness (docs/design/DESIRE_FIGHT.md): every tell >= 30 ticks, colour from tick >= 8, aim locked >= 8 before contact, punish >= 30, no move
## three times running, one tell at a time, no tell for 45 ticks after it is hit. Hits always land (the bark is not armoured in phase 1).
## At 1 HP (no timer): it falls to the floor, the slit open. ATTACK it = kill (the amber goes out); HOLD INTERACT near it = spare (it is pressed
## back into the hollow and bound with its own roots, the amber turns a cold teal). Either way every spore, root and seedling is gone.
## Timings: data/bosses/sapheart.json. F2 BOSSES > FOREST BOSS. Hit-stop is per entity (Actor.add_hitstop); the crunch comes from HitFeedback.

signal fight_started()
signal move_started(id: StringName)
signal fight_over(result: StringName)  ## &"killed" or &"spared"
signal phase_changed(phase: int)

const DATA_PATH: String = "res://data/bosses/sapheart.json"
const TEX_DIR: String = "res://assets/bosses/forest/"
const TAB: String = "FOREST BOSS"
const SWITCH_ROW: StringName = &"r28_forest_boss"
const BARK: Color = Color("3b221f")
const BARK_HI: Color = Color("5a3a2e")
const BARK_LO: Color = Color("1a1526")
const MOULD: Color = Color("507a76")
const TEAL: Color = Color("3b666a")
const SPARE_TINT: Color = Color(0.72, 0.95, 0.95, 1.0)  ## the purified heart: cool, never gold
const KILL_TINT: Color = Color(0.45, 0.42, 0.46, 1.0)
var canopy_y: float = 34.0  ## the canopy's lower edge in W's arena (the rain's drips form there); Run 30: the wide arena sets it
const PLEA_XS_WIDE: Array[float] = [320.0, -7.0, 647.0]  ## Run 31: the wide arena's gaps between the low ledges (it never lands on one)
const PLEA_XS: Array[float] = [320.0, 112.0]  ## the floor gaps it can fall in (between the shelves; left of them); never by the trunk (it merged into it)
var lance_x: float = 528.0  ## the lance bursts out of the trunk's foot (W's bole starts at x ~520); Run 30: the wide arena sets it
var wide: bool = false  ## Run 30 F (the room's R30 SAPHEART WIDE): the arena is 2 x 1.5 screens; the moves that use it join the pools
## Run 30 F item 3 (GG note 23: "every boss repeats the same projectile attacks"): two moves that use the wide arena (data "r30_wide"):
##   swing  the heart on its leash: it pulls back to one side, the roots taut and crimson (the tell is the pull), then sweeps a pendulum arc
##          through the middle and back (the floor's middle and the low ledges are hit; the side ledges and the floor's ends are not). Phase 1
##          only (in phase 2 the leash is torn).
##   sweep  the floor's cracks glow crimson wall to wall (the tell), then a root races along the floor from one wall to the other: jump it
##          or be on a ledge. Phase 2: it comes back the other way.
var swing_side: float = 1.0
var _swing_from: Vector2 = Vector2.ZERO  ## Run 31: where the pull starts (it sways, so not always the rest)
var _swing_taut: float = 0.0
var sweep_dir: float = 1.0
var sweep_x: float = 0.0
var sweep_wave: int = 0
var _sweep_marked: Array[Hurtbox] = []
var _swing_marked: Array[Hurtbox] = []
var sweep_layer: Node2D = Node2D.new()
var top_y: float = 0.0  ## Run 30: the arena's top (the wide arena goes up to -180): spores live below it, phase 2 hangs below top_y + 100

const SPEC_ROW: StringName = &"r29_sapheart_spec"
const SPEC_TAB: String = "WORLD"

static var _raw: Dictionary = {}
static var _data_r28: Dictionary = {}  ## Run 29 F: the file's base (Run 28's numbers exactly: F2 WORLD > R29 SAPHEART SPEC OFF)
static var _data_spec: Dictionary = {}  ## the base with the file's "r29_spec" block merged over it (the spec's numbers: the switch ON)
static var _data_r31: Dictionary = {}  ## Run 31 B: the spec with the file's "r31" block over it (F2 WORLD > R31 SAPHEART REBUILT ON)
## Run 31 lane B (GG notes 13-14; docs/goal31/SAPHEART.md): THE SAPHEART REBUILT. Three phases (stage 1 hangs high and sways, stage 2 adds
## the lash, the seeker bud and the withering ledge, stage 3 = the tear's free flight with the charges and the canopy drop), a break at
## 66 % (it sags to head height, x1.5) and the tear at 33 %. In stages 1-2 it hangs out of a floor jump-attack's reach: the ledges are the
## fight (magic reaches it, at scarce mana's price). OFF = Run 30 exactly.
const R31_ROW: StringName = &"r31_sapheart_rebuilt"
var stage: int = 1  ## Run 31: 1 .. 3 (phase stays 1 for stages 1-2: anchored; phase 2 = stage 3, torn free)
var _since_drop: int = 0  ## Run 31: moves since the last canopy drop (stage 3: every third at least)
var sway_t: float = 0.0  ## Run 31: the pendulum's clock (ticks, scaled by stage)
var ledges: Array[Rect2] = []  ## Run 31: the arena's root ledges (the room sets them) and their bodies (the wither turns one off)
var ledge_bodies: Array[StaticBody2D] = []
var wither_i: int = -1  ## the ledge withering (its tell, then gone), -1 = none
var wither_until: int = -1  ## the tick it regrows
var wither_hot: bool = false  ## its tell is showing (the crack)
var drop_x: float = 0.0  ## the canopy drop's landing x
var drop_ring: float = -1.0  ## the ring's radius running out along the floor (-1 = none)
var drop_lying: bool = false
var _drop_marked: Array[Hurtbox] = []
var r31_log: Array[String] = []  ## tests: "sag", "stage:2", "stage:3", "wither:<i>", "regrow:<i>", "drop", "bud"

var hero: Hero = null
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var visual: Node2D = Node2D.new()
var body: Sprite2D = Sprite2D.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tex: Dictionary[StringName, Texture2D] = {}
var bind_layer: Node2D = Node2D.new()  ## the spare's binding roots, drawn over the body
var slit_light: Node2D = Node2D.new()  ## the slit's glow source (LightRig): a dim red-amber at rest, crimson when it opens

var floor_y: float = 320.0
var bounds: Vector2 = Vector2(32.0, 608.0)  ## the arena's inner walls (x)
var rest: Vector2 = Vector2(462.0, 148.0)  ## where it hangs (its centre; the drawing is 121 x 180 in a 192 canvas)
var anchors: Array[Vector2] = [Vector2(560.0, 28.0), Vector2(618.0, 96.0), Vector2(600.0, 210.0)]  ## where the tendrils go into the trunk

var started: bool = false
var phase: int = 1
var intro_f: int = 90
var gap_f: int = 60
var r35_still_until: int = -1  ## Run 35 C item 8: the tick the plea's beat of stillness ends
var attack_id: StringName = &""
var last_attack: StringName = &""
var repeat_n: int = 0
var forced_queue: Array[StringName] = []
var move_log: Array[Dictionary] = []  ## {id, start (tick), tell_f, lock_f} per move (tests)
var opening_left: Array[StringName] = []
var result: StringName = &""
var hold_f: int = 0
var hits_taken: int = 0
var opens: int = 0
var pose: StringName = &"idle"
var last_hit_tick: int = -9999
var aim: Vector2 = Vector2.LEFT
var slam_x: float = 0.0
var lance_low: bool = true
var seed_cd: int = 0
var force_lance: int = 0  ## tests: 1 = the low lance, 2 = the high one (0 = the pick)
var _pos: Vector2 = Vector2.ZERO
var _slam_tip: Vector2 = Vector2.ZERO
var _slam_draw: int = 0  ## ticks left the slam tendril is drawn (the tell, the slam, its lie)
var _spare_bind: float = 0.0
## Phase 2 (Run 28 B, after phase 1): the tear and the free flight
var snapped: int = 0  ## tendrils torn out of the trunk (the tear: 0 .. 3)
var side: float = 1.0  ## which side of him it hovers on in phase 2 (1 = right)
var dash_plan: int = 0  ## dashes left in the current move
var dash_n: int = 0  ## dashes done in the current move
var dash_from: Vector2 = Vector2.ZERO
var dash_to: Vector2 = Vector2.ZERO
var dash_wind: int = 0  ## ticks of the current dash's wind-up (its own tell or link)
var dash_wind_f: int = 0  ## the wind-up's length
var dash_lock_at: int = 0
var dash_moving: bool = false
var dash_log: Array[Dictionary] = []  ## {start, wind, lock, hit_on} per dash (tests)
var spiral_a: float = 0.0
var cage_x: float = 0.0
var _trail: Array[Vector2] = []  ## the centre's recent positions (the torn roots drag behind it)
var _dash_marked: Array[Hurtbox] = []
var _wait_spores: int = 0
var _plea_x: float = -1.0
var snap_tick: Array[int] = [-1, -1, -1]  ## the tick each tendril snapped (its stump swings, decaying)
var strain: Array[float] = [0.0, 0.0, 0.0]  ## 0 .. 1 while a tendril is pulled taut before it snaps
var _dust_f: int = -1  ## the tear's drop: a dust wave running out along the floor (ticks since it landed)
var _dust_x: float = 0.0
var torn: bool = false  ## the tendrils tore out of the trunk (the tear, or the kill): they never reattach
var _fall_v: float = 0.0
var _death: BossDeath = null  ## Run 45 B: the one boss death (F2 R45 BOSS DEATH): set on the killing blow, ticked by _tick_kill (the Rot Serpent shares it)
var _kill_over: bool = false  ## the death handed the room its fight_over
var _kill_land: int = -1  ## the kill tick it landed on (its death timeline starts there)
var _pool: float = 0.0  ## the kill's sap pool under it (0 .. 1, it spreads)
var _bits: Array[Dictionary] = []  ## the kill's burst (take 8): splinters, sap and spores {p, v, c, life, s}; drawn over the heart


static func data() -> Dictionary:
	if _raw.is_empty():
		_raw = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary
		_data_r28 = _raw.duplicate(true)
		_data_r28.erase("r29_spec")
		_data_spec = _overlay(_data_r28, _raw.get("r29_spec", {}) as Dictionary)
		_data_spec.erase("r31")
		_data_r28.erase("r31")
		_data_r31 = _overlay(_data_spec, _raw.get("r31", {}) as Dictionary)
	if r31_on():
		return _data_r31
	return _data_spec if spec_on() else _data_r28


## Run 31 B: F2 WORLD > R31 SAPHEART REBUILT (ON). OFF: Run 30 exactly.
static func r31_on() -> bool:
	return F2Tunables.get_b(R31_ROW, true)


## Run 29 F: `over` laid on a deep copy of `base` (dictionaries merge key by key; a null value removes the key).
static func _overlay(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k: Variant in over.keys():
		if String(k).begins_with("_"):
			continue
		var v: Variant = over[k]
		if v == null:
			out.erase(k)
		elif v is Dictionary and out.get(k) is Dictionary:
			out[k] = _overlay(out[k] as Dictionary, v as Dictionary)
		else:
			out[k] = v
	return out


## Run 29 F: F2 WORLD > R29 SAPHEART SPEC (ON): the Sapheart on its spec's numbers (docs/goal28/BOSSES.md section 1). OFF: Run 28's exactly.
static func spec_on() -> bool:
	return F2Tunables.get_b(SPEC_ROW, true)


## Its hit points: the SAPHEART HP row; with the spec OFF and the row untouched (at the file's default), Run 28's own number.
static func max_hp() -> int:
	data()
	if r31_on():
		return int(F2Tunables.get_f(&"sapheart_hp_r31", float(_data_r31.get("hp", 260))))
	var row: float = F2Tunables.get_f(&"sapheart_hp", float(_data_spec.get("hp", 200)))
	if not spec_on() and is_equal_approx(row, float(_data_spec.get("hp", 200))):
		return int(_data_r28.get("hp", 280))
	return int(row)


static func move(id: StringName) -> Dictionary:
	return (data()["moves"] as Dictionary).get(String(id), {}) as Dictionary


static func register_f2() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	R29Fx.register_f2()
	BossDeath.register_f2()  # Run 45 B: the one switch for every boss's death
	RotSerpent.register_r36()  # Run 45 B: the serpent's rows (incl. R45 SERPENT NEW BODY) with the Forest boss's, at the loadout's setup
	F2Tunables.add_toggle(SPEC_TAB, SPEC_ROW, "R29 SAPHEART SPEC", "ON (Run 29): the Forest boss on its spec's numbers (BOSSES.md: volley 5 in one wave, ring 12 slow, spiral 2 arms, rain 2 waves, phase 1 = volley + pod + slam + root row, HP 200, its flesh dim amber at rest). OFF: Run 28's numbers exactly", true)
	F2Tunables.add_toggle(TAB, SWITCH_ROW, "R28 FOREST BOSS", "ON (default since the lead's judge kept it, Run 28): the Forest's road ends in the Sapheart's fight. OFF: the road goes from the Forest's edge straight to the Cairnspire card (the boss select row and the lab door still open the fight)", true)
	F2Tunables.add_toggle(TAB, &"r28_sapheart_p2", "R28 SAPHEART PHASE 2", "ON: at half health it tears free of the trunk and flies (dashes, the spiral, the root cage). OFF: phase 1 to the end", true)
	data()
	F2Tunables.add_toggle(SPEC_TAB, R31_ROW, "R31 SAPHEART REBUILT", "ON (Run 31, GG notes 13-14; docs/goal31/SAPHEART.md): three phases and nine attacks built round his move set: it hangs high and sways, so a blade reaches it only from the root ledges (magic reaches it at scarce mana's price); it sags at 66 %, tears free at 33 %; the seeker bud (cut it: +mana), the withering ledge, the canopy drop (the big opening). OFF: Run 30's fight", true)
	F2Tunables.add_number(TAB, &"sapheart_hp_r31", "SAPHEART HP (R31)", "the rebuilt fight's hit points (R31 SAPHEART REBUILT ON)", 60.0, 1200.0, 10.0, float(_data_r31.get("hp", 260)))
	F2Tunables.add_number(TAB, &"sapheart_hp", "SAPHEART HP", "the Forest boss's hit points (R29 SAPHEART SPEC OFF and this row untouched: Run 28's 280)", 60.0, 900.0, 20.0, float(_data_spec.get("hp", 200)))


static func enabled() -> bool:
	return F2Tunables.get_b(SWITCH_ROW, true)


func _ready() -> void:
	register_f2()
	add_to_group(&"bosses")
	add_to_group(&"sapheart")
	z_index = -1  # behind the hero: a root tip or the heart never covers his body
	collision_layer = 0
	collision_mask = 0
	rng.seed = 28
	for n: String in ["idle_a", "idle_b", "tell", "dash", "dead"]:
		var amber: String = TEX_DIR + "sapheart29_" + n + ".png"  # Run 29 F: the resting flesh dim amber (a palette swap, tools/r29/f_sap_amber.py)
		var big: String = TEX_DIR + "sapheart2_" + n + ".png"  # Run 28 B take 2: the 192 px redraw (the dash pose is still the take 1 drawing)
		var small: String = TEX_DIR + "sapheart_" + n + ".png"
		if spec_on() and ResourceLoader.exists(amber):
			big = amber
		var r31: String = TEX_DIR + "sapheart31_" + n + ".png"  # Run 31 B: the rebuilt heart (one drawing, its veins recoloured per pose)
		if r31_on() and ResourceLoader.exists(r31):
			big = r31
		tex[StringName(n)] = load(big if ResourceLoader.exists(big) else small) as Texture2D if (ResourceLoader.exists(big) or ResourceLoader.exists(small)) else null
	health.name = "Health"
	health.max_hp = max_hp()
	health.floor_hp = int(data().get("plea_hp", 1))
	add_child(health)
	visual.name = "Visual"
	add_child(visual)
	body.name = "Body"
	body.texture = tex[&"idle_a"]
	body.centered = true
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.add_child(body)
	bind_layer.name = "Bind"
	bind_layer.draw.connect(_draw_bind)
	add_child(bind_layer)  # after the visual: the binding roots are drawn OVER the heart
	sweep_layer.name = "Sweep"
	sweep_layer.z_as_relative = false
	sweep_layer.z_index = 2  # Run 30 F: over the floor's grass (the play art), still under the hero's own z
	sweep_layer.draw.connect(_draw_sweep)
	add_child(sweep_layer)
	slit_light.name = "SlitLight"
	slit_light.set_script(ForestHazards.GLOW_SCRIPT)
	slit_light.position = Vector2(-16.0, 6.0)
	add_child(slit_light)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = Rect2(-52, -66, 104, 132) if r31_on() else Rect2(-44, -70, 88, 140)  # inside the drawing (fairness F6); Run 32 L: the r31 heart's body is 104 wide: a blade on its drawn flank landed nothing (88)
	hurtbox.actor = self
	hurtbox.on_hit = _on_hit
	hurtbox.enabled = false
	add_child(hurtbox)
	intro_f = int(data().get("intro_f", 90))
	for v: Variant in (data().get("opening_moves", []) as Array):
		opening_left.append(StringName(String(v)))
	_pos = rest
	global_position = rest.round()
	set_state(&"intro")
	Events.hero_hurt.connect(_on_hero_hurt)


func _exit_tree() -> void:
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)
	if _death != null:
		_death.release()  # Run 45 B: a freed room never leaves the hero locked


## Run 45 B: the death's controls are back: the room hears the fight is over (its monologue and the card follow from here). Shared by the Sapheart and the Rot Serpent.
func _death_over() -> void:
	if _kill_over:
		return
	_kill_over = true
	GameState.record_sapheart(&"killed")
	fight_over.emit(&"killed")
	Events.boss_defeated.emit(self, &"killed")


func _on_hero_hurt(_p: Vector2, _d: int) -> void:
	pass


func _find_hero() -> void:
	if hero != null and is_instance_valid(hero):
		return
	var hs: Array[Node] = get_tree().get_nodes_in_group(&"hero")
	hero = hs[0] as Hero if not hs.is_empty() else null


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


## The breath between two moves: 80 at full health down to 56 near the end of phase 1 (never under the move's own punish).
func breath() -> int:
	var g: Array = data().get("gap_f" if phase == 1 else "p2_gap_f", [80, 56]) as Array
	if r31_on():
		g = data().get("s%d_gap_f" % stage, g) as Array
	return roundi(lerpf(float(g[1]), float(g[0]), clampf(hp_ratio(), 0.0, 1.0)))


func _tick() -> void:
	_find_hero()
	match state:
		&"intro":
			_tick_intro()
		&"idle":
			_tick_idle()
		&"attack":
			_tick_attack()
		&"open":
			_tick_open()
		&"sag":
			_tick_sag()
		&"tear":
			_tick_tear()
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	state_f += 1
	if r31_on():
		sway_t += 1.0
		if wither_i >= 0 and not wither_hot and wither_until >= 0 and tick >= wither_until:
			_set_ledge(wither_i, true)
			r31_log.append("regrow:%d" % wither_i)
			wither_i = -1
			wither_until = -1
	if seed_cd > 0:
		seed_cd -= 1
	if _slam_draw > 0:
		_slam_draw -= 1
	if _dust_f >= 0:
		_dust_f += 1
		if _dust_f > 30:
			_dust_f = -1
	_trail.push_front(_pos)
	if _trail.size() > 60:
		_trail.pop_back()
	_place()
	_step_bits()
	bind_layer.queue_redraw()
	sweep_layer.queue_redraw()


## Run 30 F (the wide arena's approach, rooms/boss/forest_boss.gd): the heart's two beats in its intro (its slit opens, crimson).
var beat_at: Array[int] = []


func _tick_intro() -> void:
	pose = &"idle"
	for b: int in beat_at:
		if state_f >= b and state_f < b + 7:
			pose = &"tell"
	if state_f >= intro_f:
		started = true
		hurtbox.enabled = true
		fight_started.emit()
		GameState.music_cue.emit(&"golem_fight")  # the generic boss-fight track (lead, Run 28: the cue name stays)
		gap_f = 40
		set_state(&"idle")
		state_f = -1


func _tick_idle() -> void:
	pose = &"idle"
	_drift_to(home() + Vector2(0.0, roundf(sin(float(tick) * 0.05) * 3.0)), 0.08 if phase == 1 else float((data().get("follow", {}) as Dictionary).get("k", 0.035)))
	if gap_f > 0:
		gap_f -= 1
		return
	if tick - last_hit_tick < int(data().get("hurt_quiet_f", 45)) and state_f < int(data().get("hurt_quiet_cap_f", 150)):
		return  # fairness F12: no tell for 45 ticks after it was hit (capped: a stream of hits cannot hold it silent for ever; the bot found it)
	if ForestHazards.count(get_tree(), "spore") > int(data().get("spores_clear_at", 6)) and _wait_spores < int(data().get("spores_wait_max_f", 150)):
		_wait_spores += 1
		return  # fairness F4: one thing at a time; the next tell waits for the last volley to thin out (the bot's deaths were spores + the next tell)
	_wait_spores = 0
	start_attack(choose_attack())


## The next move: a test's queue, then the opening (the volley and the pod, so the parry is met early), then a weighted pick that never
## makes a move three times running and holds the seedlings back while they cool down or 4 are alive.
func choose_attack() -> StringName:
	if not forced_queue.is_empty():
		return forced_queue.pop_front()
	if not opening_left.is_empty():
		return opening_left.pop_front()
	var ids: Array[StringName] = []
	var weights: Array[float] = []
	var pool: Array = (data().get("p1_moves" if phase == 1 else "p2_moves", (data()["moves"] as Dictionary).keys()) as Array).duplicate()
	if r31_on():
		pool = (data().get("p%d_moves" % stage, pool) as Array).duplicate()
		if stage == 3 and _since_drop >= 2:
			return &"canopy_drop"  # the heavy move: every third at least (it is also the opening)
		if wither_i >= 0:
			pool.erase("wither")  # never two ledges at once
	elif wide:
		pool.append_array((data().get("r30_wide", {}) as Dictionary).get("p1_add" if phase == 1 else "p2_add", []) as Array)
	for k: Variant in pool:
		var id: StringName = StringName(String(k))
		if id == last_attack and repeat_n >= 2:
			continue
		if id == &"seedlings" and (seed_cd > 0 or ForestHazards.count(get_tree(), "seedling") >= int(move(&"seedlings").get("max_alive", 4))):
			continue
		ids.append(id)
		weights.append(float(move(id).get("weight", 1)))
	var total: float = 0.0
	for w: float in weights:
		total += w
	var r: float = rng.randf() * total
	for i: int in ids.size():
		r -= weights[i]
		if r <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


func start_attack(id: StringName) -> void:
	if id == last_attack:
		repeat_n += 1
	else:
		repeat_n = 1
	last_attack = id
	attack_id = id
	set_state(&"attack")
	state_f = -1
	var j: Dictionary = move(id)
	move_log.append({"id": id, "start": tick, "tell_f": int(j.get("tell_f", 0)), "lock_f": int(j.get("lock_f", 0))})
	if id == &"lance":
		lance_low = rng.randf() < 0.5 if force_lance == 0 else force_lance == 1
		var top: float = floor_y - float(j.get("low_top" if lance_low else "high_top", 22))
		var bot: float = floor_y - float(j.get("low_bottom" if lance_low else "high_bottom", 6))
		# take 14 (the critic: the beam neither started at nor touched the boss): it pours down out of the split and runs from there to the wall
		var sx: float = roundf(mouth().x + 6.0)
		var ln: ForestHazards.Lance = ForestHazards.Lance.spawn(get_parent(), bounds.x, sx + 3.0, top, bot, j, self)
		ln.floor_y_line = floor_y
		ln.src = Vector2(sx, roundf(global_position.y + 30.0))
	if id == &"seedlings":
		seed_cd = int(j.get("every_f", 1200))
	_since_drop = 0 if id == &"canopy_drop" else _since_drop + 1
	if id == &"canopy_drop":
		drop_ring = -1.0
		drop_lying = false
		_drop_marked.clear()
	if id == &"wither":
		wither_hot = false
	if id in [&"dash", &"triple_dash"]:
		_plan_dashes(int(j["count"]), int(j["tell_f"]), int(j["lock_f"]))
	if id == &"cage":
		dash_plan = 0
		dash_n = 0
		dash_moving = false
		cage_rows = 0
	if id == &"spiral":
		spiral_a = rng.randf() * TAU
	if id == &"swing":
		var hx: float = hero.global_position.x if hero != null else rest.x - 100.0
		swing_side = 1.0 if hx < rest.x else -1.0  # it pulls back on the side away from him and swings toward him
		_swing_from = _pos
		_swing_marked.clear()
	if id == &"sweep":
		var hx2: float = hero.global_position.x if hero != null else rest.x
		sweep_dir = 1.0 if hx2 > (bounds.x + bounds.y) * 0.5 else -1.0  # from the far wall toward him: the longest look at it
		sweep_x = bounds.x - 16.0 if sweep_dir > 0.0 else bounds.y + 16.0
		sweep_wave = 0
		_sweep_marked.clear()
	move_started.emit(id)


func _move_end_f(id: StringName) -> int:
	var j: Dictionary = move(id)
	match id:
		&"root_row":
			return int(j["tell_f"]) + (int(j["count"]) - 1) * int(j["link_f"]) + int(j["active_f"]) + 4
		&"slam", &"lance":
			return int(j["tell_f"]) + int(j["active_f"])
		&"volley":
			return int(j["tell_f"]) + (int(j.get("waves", 1)) - 1) * int(j.get("wave_gap_f", 0)) + 1
		&"ring":
			return int(j["tell_f"]) + (int(j.get("rings", 1)) - 1) * int(j.get("ring_gap_f", 0)) + 1
		&"rain":
			return int(j["tell_f"]) + (int(j["waves"]) - 1) * int(j["wave_gap_f"]) + 20
		&"spiral":
			return int(j["tell_f"]) + int(j["length_f"])
		&"dash", &"triple_dash", &"cage":
			return 1 << 20  # a dash move ends when its last dash lands (_tick_dash)
		&"swing":
			return int(j["tell_f"]) + int(j["passes"]) * int(j["pass_f"]) + int(j["back_f"])
		&"sweep":
			return int(j["tell_f"]) + _waves(j) * (_sweep_travel_f(j) + int(j["wave_gap_f"]))
		&"canopy_drop":
			return int(j["tell_f"]) + int(j["fall_f"]) + int(j["lie_f"]) + int(j["rise_f"])
		&"seeker", &"wither":
			return int(j["tell_f"]) + 2
		_:
			return int(j["tell_f"]) + 1


func _tick_attack() -> void:
	var t: int = state_f  # the move's tick: 0 on its first tick
	var j: Dictionary = move(attack_id)
	var colour_f: int = int(j.get("colour_f", 8))
	var tell: int = int(j.get("tell_f", 36))
	pose = &"tell" if t >= colour_f and t <= tell + 2 and attack_id != &"pod" else &"idle"
	match attack_id:
		&"dash", &"triple_dash":
			_tick_dash(j)
			return
		&"spiral":
			if t >= tell and t < tell + int(j["length_f"]):
				pose = &"tell"
				if (t - tell) % int(j["every_f"]) == 0:
					var arms: int = int(j.get("arms", 2))
					for arm: int in arms:
						var v: Vector2 = Vector2.RIGHT.rotated(spiral_a + TAU * float(arm) / float(arms)) * float(j["speed"])
						_spore(global_position + v.normalized() * 30.0, v, j)
					spiral_a += deg_to_rad(float(j["spin_deg"]))
		&"cage":
			if t == int(j["lock_f"]):
				cage_x = clampf(hero.global_position.x if hero != null else 320.0, bounds.x + 80.0, bounds.y - 80.0)
				var half: float = float(j["gap_px"]) * 0.5
				var k: int = 0
				var lx: float = bounds.x + 12.0
				var rx: float = bounds.y - 12.0
				while lx < cage_x - half or rx > cage_x + half:
					if lx < cage_x - half:
						ForestHazards.Spike.spawn(get_parent(), lx, floor_y, tell - t + k * int(j["link_f"]), j, self).no_crack = true
					if rx > cage_x + half:
						ForestHazards.Spike.spawn(get_parent(), rx, floor_y, tell - t + k * int(j["link_f"]), j, self).no_crack = true
					lx += float(j["step_px"])
					rx -= float(j["step_px"])
					k += 1
				cage_rows = k
			if t >= tell + maxi(0, cage_rows - 1) * int(j["link_f"]) and dash_plan == 0 and not dash_moving and dash_n == 0:
				_plan_dashes(1, int(j["dash_link_f"]), int(j["dash_lock_f"]))
			if dash_plan > 0 or dash_moving:
				_tick_dash(j)
				return
		&"volley":
			_drift_to(home() + _swing(t, colour_f, tell), 0.3)
			if t == int(j["lock_f"]) and hero != null:
				aim = ((hero.global_position + Vector2(0.0, -22.0)) - mouth()).normalized()
			for w: int in int(j.get("waves", 1)):
				if t == tell + w * int(j.get("wave_gap_f", 0)):
					# each wave a fan over the spread; every other wave turned half a step, so its spores sit in the last one's gaps
					var step: float = deg_to_rad(float(j["spread_deg"])) / float(maxi(1, int(j["count"]) - 1))
					_fan(int(j["count"]), deg_to_rad(float(j["spread_deg"])), step * 0.5 * float(w % 2), j)
		&"ring":
			_drift_to(home() + _swing(t, colour_f, tell), 0.3)
			if t == colour_f:
				spiral_a = rng.randf() * TAU
			for w: int in int(j.get("rings", 1)):
				if t == tell + w * int(j.get("ring_gap_f", 0)):
					var n3: int = int(j["count"])
					var turn: float = spiral_a + (PI / float(n3)) * float(w % 2)
					for i: int in n3:
						var ang2: float = turn + TAU * float(i) / float(n3) + deg_to_rad(rng.randf_range(-7.0, 7.0))  # uneven: never a dotted halo
						var v: Vector2 = Vector2.RIGHT.rotated(ang2) * float(j["speed"]) * (1.0 + 0.12 * float(w)) * rng.randf_range(0.9, 1.1)
						_spore(global_position + v.normalized() * rng.randf_range(62.0, 74.0), v, j)
		&"rain":
			_drift_to(home() + _swing(t, colour_f, tell), 0.2)
			if t >= colour_f and R35Combat.fair_on():
				pose = &"tell"  # Run 35 C (rule C6): the crimson pose stays up for the whole pour and the hold: the attack is on while a drop falls
			if t == int(j["lock_f"]):
				# clusters, not a grid: centres 56-80 px apart (a fixed hash), each a little fan of drops at staggered heights and speeds
				rain_cols.clear()
				rain_drops.clear()
				var lane_w: float = float(j["lane_px"])
				var lane_x: float = clampf(hero.global_position.x if hero != null else 320.0, bounds.x + lane_w, bounds.y - lane_w)
				lane_x += (rng.randf() - 0.5) * 120.0
				lane_x = clampf(lane_x, bounds.x + lane_w * 0.5, bounds.y - lane_w * 0.5)
				rain_lane = lane_x
				var x: float = bounds.x + 18.0 + rng.randf() * 20.0
				while x < bounds.y - 10.0:
					if absf(x - lane_x) > lane_w * 0.5 + 16.0:
						rain_cols.append(roundf(x))
						rain_drops.append(canopy_y + 10.0 + float(rng.randi_range(0, 10)))  # the drops leave from the drips on the canopy edge
					x += 56.0 + rng.randf() * 24.0
			for w: int in int(j["waves"]):
				if t == tell + w * int(j["wave_gap_f"]):
					for ci: int in rain_cols.size():
						var away: float = signf(rain_cols[ci] - rain_lane)
						for d: int in (int(j.get("per_cluster", 4)) - (1 if rng.randf() < 0.6 else 0)):
							# each drop lets go on its own tick within the wave (scattered timing, never neat columns)
							var dx: float = rng.randf_range(-14.0, 14.0)  # loose, never tidy pairs or columns
							var v: Vector2 = Vector2(away * rng.randf() * 0.22, float(j["speed"]) * (0.85 + rng.randf() * 0.3))
							rain_pending.append({"t": t + rng.randi_range(0, 18), "p": Vector2(rain_cols[ci] + dx, rain_drops[ci] + rng.randf_range(-4.0, 6.0)), "v": v,
								"small": rng.randf() < 0.45, "trail": rng.randi_range(2, 7)})
			for k3: int in range(rain_pending.size() - 1, -1, -1):
				if int(rain_pending[k3]["t"]) <= t:
					var sp: ForestHazards.Spore = _spore(rain_pending[k3]["p"] as Vector2, rain_pending[k3]["v"] as Vector2, j)
					sp.small = bool(rain_pending[k3]["small"])
					sp.z_index = -2  # behind the boss
					sp.trail_n = int(rain_pending[k3]["trail"])
					rain_pending.remove_at(k3)
		&"root_row":
			if t == int(j["lock_f"]):
				var x0: float = hero.global_position.x if hero != null else rest.x - 120.0
				var dir: float = -1.0 if x0 < global_position.x else 1.0
				if x0 + dir * float(j["step_px"]) * float(int(j["count"]) - 1) > bounds.y - 10.0 or x0 + dir * float(j["step_px"]) * float(int(j["count"]) - 1) < bounds.x + 10.0:
					dir = -dir
				for i: int in int(j["count"]):
					var x: float = clampf(x0 + dir * float(j["step_px"]) * float(i), bounds.x + 10.0, bounds.y - 10.0)
					ForestHazards.Spike.spawn(get_parent(), x, floor_y, tell - t + i * int(j["link_f"]), j, self)
		&"slam":
			_drift_to(rest, 0.1)
			if t == 0:
				_slam_draw = tell + int(j["active_f"]) + int(j["punish_f"])
				slam_x = hero.global_position.x if hero != null else rest.x - 100.0
			if t <= int(j["lock_f"]) and hero != null:
				slam_x = clampf(hero.global_position.x, bounds.x + 12.0, bounds.y - 12.0)
			if t < tell:
				var k: float = float(t) / float(tell)
				_slam_tip = Vector2(lerpf(global_position.x - 20.0, slam_x, k), global_position.y - 30.0 - 50.0 * sin(k * PI * 0.5))
			else:
				_slam_tip = Vector2(slam_x, floor_y)
			if t >= tell and t < tell + int(j["active_f"]):
				var w: float = float(j["w"])
				ForestHazards.hit_hero(get_tree(), Rect2(Vector2(slam_x - w * 0.5, floor_y - 64.0), Vector2(w, 64.0)), self, int(j["damage"]),
						Vector2(slam_x, floor_y - 64.0), Vector2(signf(slam_x - global_position.x) * -80.0, -120.0), _slam_marked)
			if t == tell:
				Events.camera_shake.emit(1, 6)
				FxSpawner.spawn_in(get_tree(), R29Fx.pick(&"dust_land", &"r29f_log_land"), Vector2(slam_x, floor_y), 1, 0.0)  # Run 29 F: bark rubble
		&"lance":
			_drift_to(rest, 0.1)
		&"swing":
			_tick_swing(t, j, tell)
		&"sweep":
			_tick_sweep(t, j, tell)
		&"pod":
			_drift_to(home() if r31_on() else rest, 0.1)
			pose = &"tell" if t >= 0 and t < int(j["launch_f"]) + 2 else &"idle"
			if t == int(j["launch_f"]):
				# beside him (on the heart's side), never on his legs: the gold reads apart from his drawing
				var hx: float = hero.global_position.x if hero != null else rest.x - 120.0
				var tx: float = clampf(hx + 26.0 * signf(global_position.x - hx), bounds.x + 16.0, bounds.y - 16.0)
				ForestHazards.Pod.spawn(get_parent(), mouth(), Vector2(tx, floor_y), j, self)
		&"seeker":
			_drift_to(home(), 0.08)
			if t == tell:
				ForestHazards.Bud.spawn(get_parent(), mouth() + Vector2(0.0, 12.0), j, self)
				r31_log.append("bud")
		&"wither":
			_drift_to(home(), 0.08)
			pose = &"idle"  # the tell is the ledge's own crack, not the heart
			if t == int(j["lock_f"]):
				wither_i = _wither_pick()
				wither_hot = wither_i >= 0
			if t == tell and wither_i >= 0:
				wither_hot = false
				_set_ledge(wither_i, false)
				wither_until = tick + int(j["gone_f"])
				Events.camera_shake.emit(1, 6)
				r31_log.append("wither:%d" % wither_i)
		&"canopy_drop":
			_tick_drop(t, j, tell)
		&"seedlings":
			_drift_to(rest, 0.1)
			if t == int(j["lock_f"]):
				seed_marks.clear()
				for i: int in int(j["count"]):
					seed_marks.append(clampf(global_position.x + (-50.0 if i % 2 == 0 else 30.0) - 30.0 * float(i / 2), bounds.x + 12.0, bounds.y - 12.0))
			if t == tell:
				seed_marks.clear()
				var n2: int = int(j["count"])
				for i: int in n2:
					var sx: float = clampf(global_position.x + (-50.0 if i % 2 == 0 else 30.0) - 30.0 * float(i / 2), bounds.x + 12.0, bounds.y - 12.0)
					var sd: ForestHazards.Seedling = ForestHazards.Seedling.spawn(get_parent(), sx, floor_y, data().get("seedling", {}) as Dictionary, self)
					sd.bounds = bounds + Vector2(8.0, -8.0)
	if t >= _move_end_f(attack_id):
		if R35Combat.rain_holds(self, t):  # Run 35 C (rule C6, lead's decision): the rain is not over while a drop still falls: the cast pose holds, no next move, then the shown gap
			pose = &"tell"
			return
		if attack_id == &"slam":
			_slam_marked.clear()
		set_state(&"idle")
		state_f = -1
		gap_f = maxi(int(j.get("punish_f", 30)), breath())


func _waves(j: Dictionary) -> int:
	return int(j.get("waves_p2", 2)) if phase == 2 or (r31_on() and stage >= 2) else int(j.get("waves", 1))  # Run 31: the wave comes back from stage 2


func _sweep_travel_f(j: Dictionary) -> int:
	return ceili((bounds.y - bounds.x + 32.0) / float(j["speed"]))


## The leash's pivot (the middle of the canopy over its rest) and the arc's point at angle `a` (0 = straight down).
func swing_point(a: float, j: Dictionary) -> Vector2:
	var piv: Vector2 = Vector2(rest.x, top_y)
	return piv + Vector2(sin(a), cos(a)) * float(j["len_px"])


func _tick_swing(t: int, j: Dictionary, tell: int) -> void:
	var amax: float = deg_to_rad(float(j["arc_deg"])) * swing_side
	var colour_f: int = int(j.get("colour_f", 8))
	_swing_taut = clampf(float(t - colour_f) / float(maxi(1, tell - colour_f)), 0.0, 1.0) if t < tell else 1.0
	if t < tell:
		var k: float = smoothstep(0.0, 1.0, float(t) / float(tell))
		_pos = (_swing_from if r31_on() else rest).lerp(swing_point(-amax, j), k)  # the pull: it rises back to one side, the roots going taut (the tell is the shape)
		return
	var u: int = t - tell
	var pass_f: int = int(j["pass_f"])
	var passes: int = int(j["passes"])
	if u < passes * pass_f:
		pose = &"tell"
		var a: float = -amax * cos(PI * float(u) / float(pass_f))  # a pendulum: fastest through the bottom, slow at each end
		_pos = swing_point(a, j)
		if u % pass_f == 0:
			_swing_marked.clear()  # each pass can hit once
		var r: float = float(j["hit_r"])
		ForestHazards.hit_hero(get_tree(), Rect2(_pos - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), self, int(j["damage"]), _pos,
				Vector2(signf(sin(a + 0.001) - sin(a - 0.001)) * 160.0 * swing_side, -140.0), _swing_marked)
		if absf(a) < 0.03:
			Events.camera_shake.emit(1, 4)  # the bottom of the arc: a whole-pixel thud
		return
	_swing_taut = 0.0
	_drift_to(rest, 0.12)


func _tick_sweep(t: int, j: Dictionary, tell: int) -> void:
	_drift_to(rest, 0.1)
	if t < tell:
		return
	var u: int = t - tell
	var per: int = _sweep_travel_f(j) + int(j["wave_gap_f"])
	var w: int = u / per
	var v: int = u % per
	if w >= _waves(j):
		return
	if w != sweep_wave:
		sweep_wave = w
		sweep_dir = -sweep_dir  # the second wave comes back
		_sweep_marked.clear()
	if v >= _sweep_travel_f(j):
		sweep_x = bounds.x - 400.0  # between waves: nothing on the floor
		return
	var start: float = bounds.x - 16.0 if sweep_dir > 0.0 else bounds.y + 16.0
	sweep_x = start + sweep_dir * float(v) * float(j["speed"])
	if v == 0:
		Events.camera_shake.emit(1, 6)  # it bursts out of the wall
	var hw: float = float(j["w"])
	var hh: float = float(j["h"])
	var x0: float = sweep_x - (hw if sweep_dir > 0.0 else 0.0)
	ForestHazards.hit_hero(get_tree(), Rect2(Vector2(x0, floor_y - hh), Vector2(hw, hh)), self, int(j["damage"]), Vector2(sweep_x, floor_y - hh),
			Vector2(sweep_dir * 120.0, -150.0), _sweep_marked)


## The sweep's drawing (in _draw): the crimson cracks along the floor in its tell, then the root itself from its wall to its head.
func _draw_sweep() -> void:
	if r31_on():
		_draw_r31()
	if not (state == &"attack" and attack_id == &"sweep"):
		return
	var j: Dictionary = move(&"sweep")
	var tell: int = int(j["tell_f"])
	var t: int = state_f
	var fy: float = floor_y - global_position.y
	var crimson: Color = Color("c02a5a")
	var dark: Color = Color("2c1a18")
	var wall: float = bounds.x - 16.0 if sweep_dir > 0.0 else bounds.y + 16.0
	if t >= int(j.get("colour_f", 8)) and t < tell:
		# the tell: ONE crack runs out of the starting wall along the walk line and reaches the far wall as the tell ends (solid and
		# jagged: a crimson core over a dark edge, never dotted); its length shows where the root will run
		var k: float = float(t - int(j.get("colour_f", 8))) / float(maxi(1, tell - int(j.get("colour_f", 8))))
		var reach: float = (bounds.y - bounds.x + 32.0) * k
		var x: float = 0.0
		var n: int = 0
		while x < reach:
			var wx: float = wall + sweep_dir * x - global_position.x
			var dy: float = float((n * 5 + (n / 3)) % 3 - 1)
			sweep_layer.draw_rect(Rect2(Vector2(wx - 1.0, fy - 2.0 + dy), Vector2(4.0, 1.0)), crimson)
			sweep_layer.draw_rect(Rect2(Vector2(wx - 1.0, fy - 1.0 + dy), Vector2(4.0, 1.0)), dark)
			x += 3.0
			n += 1
		return
	if sweep_x < bounds.x - 100.0:
		return
	var head: Vector2 = Vector2(sweep_x, floor_y - float(j["h"]) * 0.5) - global_position
	var back: Vector2 = head - Vector2(sweep_dir * 56.0, -4.0)
	var tail: Vector2 = Vector2(wall - global_position.x, fy - 3.0)
	if absf(back.x - tail.x) > 8.0 and signf(back.x - tail.x) == sweep_dir:
		_root(tail, back, -2.0, 0.0, 6, 9, body.modulate, false, 31, sweep_layer)  # the body: bark, dark
	_root(back, head, -2.0, 0.0, 9, 13, body.modulate, true, 37, sweep_layer)  # the head: the danger, crimson


var _slam_marked: Array[Hurtbox] = []
var cage_rows: int = 0
var rain_cols: Array[float] = []  ## the rain's columns (x) this move; the lane is the gap
var rain_lane: float = 0.0
var rain_pending: Array[Dictionary] = []  ## drops waiting for their own tick
var rain_drops: Array[float] = []  ## each cluster's drip height on the canopy (its tell)
var seed_marks: Array[float] = []  ## where the seedlings will drop (the cracks show from the tell's 8th tick)


func _spore(at: Vector2, v: Vector2, j: Dictionary) -> ForestHazards.Spore:
	var s: ForestHazards.Spore = ForestHazards.Spore.spawn(get_parent(), at, v, j, self)
	s.arena = Rect2(bounds.x, top_y, bounds.y - bounds.x, floor_y + 8.0 - top_y)
	return s


## A fan of `n` spores over `spread` (radians) round the locked aim, turned by `turn`.
func _fan(n: int, spread: float, turn: float, j: Dictionary) -> void:
	for i: int in n:
		# each dart leaves a little apart in angle, distance and speed (the critic: an even half-ring of dashes read as a gauge)
		var a: float = turn - spread * 0.5 + spread * float(i) / float(maxi(1, n - 1)) + deg_to_rad(rng.randf_range(-2.5, 2.5))
		var dir: Vector2 = aim.rotated(a)
		_spore(mouth() + dir * rng.randf_range(44.0, 58.0), dir * float(j["speed"]) * rng.randf_range(0.88, 1.12), j)  # from the wound's edge, out of the body


## Where it hangs: phase 1 at its rest in front of the hollow; phase 2 above him on one side (it follows, never off screen).
func home() -> Vector2:
	if phase == 1 and r31_on() and wide:
		# Run 31: it hangs high and sways on its roots (a slow pendulum over the left ledge, the middle, the right ledge)
		var sw: Dictionary = data().get("sway", {}) as Dictionary
		var per: float = float(sw.get("period_f", [720, 540])[mini(stage, 2) - 1])
		return Vector2(rest.x + float(sw.get("px", 120.0)) * sin(TAU * sway_t / per), float(sw.get("y", 112.0)))
	if phase == 1 or hero == null:
		return rest
	var f: Dictionary = data().get("follow", {}) as Dictionary
	var x: float = hero.global_position.x + side * float(f.get("side_px", 170))
	if x > bounds.y - 70.0 or x < bounds.x + 70.0:
		side = -side
		x = hero.global_position.x + side * float(f.get("side_px", 170))
	return Vector2(clampf(x, bounds.x + 70.0, bounds.y - 70.0), clampf(hero.global_position.y - float(f.get("above_px", 150)), top_y + 100.0, floor_y - 130.0))


## Plan `n` dashes: the first winds up for `first_f` ticks (its tell), each later one for its link; the aim locks `lock` ticks into the first.
func _plan_dashes(n: int, first_f: int, lock: int) -> void:
	dash_plan = n
	dash_n = 0
	dash_moving = false
	dash_wind = 0
	dash_wind_f = first_f
	dash_lock_at = lock
	_dash_marked.clear()
	dash_log.append({"start": tick, "wind": first_f, "lock": lock, "hit_on": -1})


## A dash: wind up (pull back, the tell pose, the aim follows him until the lock), then fly in a straight line through his locked spot at
## `speed` px a tick to `reach_px` past it (inside the arena), its body hurting while it flies; the next dash winds up for its link.
func _tick_dash(j: Dictionary) -> void:
	if dash_moving:
		pose = &"dash"
		var step: Vector2 = (dash_to - _pos).limit_length(float(j.get("speed", 9.0)))
		_pos += step
		ForestHazards.hit_hero(get_tree(), Rect2(_pos + Vector2(-40.0, -60.0), Vector2(80.0, 120.0)), self, int(j.get("damage", 1)), _pos,
				Vector2(signf(step.x) * 160.0, -80.0), _dash_marked)
		if _pos.distance_to(dash_to) < 1.0:
			dash_moving = false
			dash_n += 1
			dash_plan -= 1
			Events.camera_shake.emit(1, 6)
			if dash_plan > 0:
				dash_wind = 0
				dash_wind_f = int(j.get("link_f", 26))
				dash_lock_at = int(j.get("link_lock_f", 16))
				_dash_marked.clear()
				dash_log.append({"start": tick, "wind": dash_wind_f, "lock": dash_lock_at, "hit_on": -1})
			else:
				side = -1.0 if _pos.x > (hero.global_position.x if hero != null else 320.0) else 1.0
				set_state(&"idle")
				state_f = -1
				gap_f = maxi(int(j.get("punish_f", 50)), breath())
		return
	pose = &"tell" if dash_wind >= int(j.get("colour_f", 8)) or dash_n > 0 else &"idle"
	if hero != null and dash_wind <= dash_lock_at:
		var target: Vector2 = hero.global_position + Vector2(0.0, -24.0)
		var dir: Vector2 = (target - _pos).normalized()
		dash_from = _pos
		dash_to = target + dir * float(j.get("reach_px", 150))
		dash_to = Vector2(clampf(dash_to.x, bounds.x + 50.0, bounds.y - 50.0), clampf(dash_to.y, top_y + 70.0, floor_y - 70.0))
		_pos -= dir * 0.6  # it pulls back on its roots while it aims
	dash_wind += 1
	if dash_wind >= dash_wind_f:
		dash_moving = true
		dash_log[dash_log.size() - 1]["hit_on"] = tick


## The swing on its roots while it fires (the critic: "the heart SWINGS/LUNGES"): it draws back away from him and up through the tell,
## lunges toward him as the volley leaves, and settles back over 22 ticks. Whole pixels via _place.
func _swing(t: int, colour_f: int, tell: int) -> Vector2:
	var dir: float = signf((hero.global_position.x if hero != null else 0.0) - _pos.x)
	if dir == 0.0:
		dir = -1.0
	if t < colour_f:
		return Vector2.ZERO
	if t < tell:
		var k: float = _ease(float(t - colour_f) / float(maxi(1, tell - colour_f)))
		return Vector2(-dir * 22.0 * k, -10.0 * k)
	if t < tell + 8:
		var k2: float = float(t - tell) / 8.0
		return Vector2(lerpf(-22.0, 20.0, k2) * dir, lerpf(-10.0, 4.0, k2))
	var k3: float = minf(1.0, float(t - tell - 8) / 22.0)
	return Vector2(lerpf(20.0, 0.0, k3) * dir, lerpf(4.0, 0.0, k3))


static func _ease(k: float) -> float:
	var c: float = clampf(k, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


## The mouth: the slit's centre on its hero-side edge (where spores and pods leave).
func mouth() -> Vector2:
	return global_position + Vector2(-18.0, 10.0)


## Ease the centre toward `p` (whole pixels on screen; the exact position is kept).
func _drift_to(p: Vector2, k: float) -> void:
	_pos = _pos.lerp(p, k)


func _place() -> void:
	global_position = _pos.round()
	visual.position = Vector2.ZERO
	body.flip_h = false
	var open: bool = pose == &"tell" or pose == &"dash"
	if not state in [&"kill", &"done"]:  # (the kill drives its own light: the sap pool on the floor)
		slit_light.set(&"light_color", Color(1.0, 0.25, 0.5) if open else Color(0.62, 0.22, 0.12))
		# small and low on purpose (a round wash behind it read as an orb, GG's taste list #3): it reaches the trunk beside it and its own plates
		slit_light.set(&"light_energy", 0.55 if open else 0.0)  # at rest no light: the additive light made the dim slit glow orange (take 8)
		slit_light.set(&"light_radius_px", 64 if open else 40)
	match pose:
		&"tell":
			body.texture = tex[&"tell"]
		&"dead":
			body.texture = tex[&"dead"]
		&"dash":
			body.texture = tex[&"dash"]
			body.flip_h = dash_to.x > _pos.x  # the dash drawing leans left; flip_h only
		_:
			body.texture = tex[&"idle_a"] if (tick / 24) % 2 == 0 else tex[&"idle_b"]
	queue_redraw()


# ------------------------------------------------------------------ hits
func _on_hit(info: HitInfo) -> bool:
	if state in [&"intro", &"kill", &"spare", &"done"]:
		return false
	if state == &"plea":
		_begin_kill()
		return true
	var mult: float = float(data().get("open_mult", 2.0)) if state == &"open" else 1.0
	if r31_on() and (state == &"sag" or (state == &"attack" and attack_id == &"canopy_drop" and drop_lying)):
		mult = float(data().get("sag_mult", 1.5))
	var dealt: int = health.take(maxi(1, ceili(float(info.damage) * mult)))
	if dealt > 0:
		hits_taken += 1
		last_hit_tick = tick
		if HitFeedback.on():
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})  # no damage digits (GG); the crunch and the flash stay
	if health.hp <= int(data().get("plea_hp", 1)) and state != &"plea":
		_begin_plea()
	elif r31_on():
		if stage == 1 and state != &"sag" and hp_ratio() <= float(data().get("sag_at", 0.66)):
			_begin_sag()
		elif stage == 2 and state != &"tear" and hp_ratio() <= float(data().get("tear_at", 0.33)) and Sapheart.phase2_on():
			HitFeedback.phase_beat(self)
			R35Combat.boss_moment(self, &"phase")  # Run 35 C item 8
			_begin_tear()
	elif phase == 1 and state != &"tear" and hp_ratio() <= float(data().get("phase2_at", 0.5)) and Sapheart.phase2_on():
		_begin_tear()
	return true


## Phase 2 is on with the boss (F2 FOREST BOSS > R28 SAPHEART PHASE 2, default ON: off = phase 1 to the end, as the first head).
static func phase2_on() -> bool:
	return F2Tunables.get_b(&"r28_sapheart_p2", true)


## The tear (at half health; authored, no damage): the three tendrils snap out of the trunk one by one, it drops, catches itself and rises
## free. Every hazard goes first (one thing at a time).
func _begin_tear() -> void:
	ForestHazards.clear(get_tree())
	_regrow_all()
	set_state(&"tear")
	state_f = -1
	snapped = 0
	health.invulnerable = true
	_slam_draw = 0


func _tick_tear() -> void:
	var t: int = state_f
	pose = &"idle" if spec_on() else &"tell"  # Run 29 F: the tear hurts nobody: amber at rest (the B1 walk: crimson in every tile after it)
	for k: int in 3:
		var snap_at: int = 22 + k * 20
		if t >= snap_at - 16 and t < snap_at:
			# the strain: it pulls away from the trunk, the root goes taut and thin, the heart shivers
			strain[k] = float(t - (snap_at - 16)) / 16.0
			_pos += (global_position - anchors[k]).normalized() * 0.9 + Vector2(float((t % 2) * 2 - 1), 0.0) * 0.6
		if t == snap_at:
			strain[k] = 0.0
			snap_tick[k] = tick
			snapped = k + 1
			Events.camera_shake.emit(2, 8)  # (no puff at the anchor: dust in mid-air read as white specks in the strip)
			add_hitstop(6)  # the snap holds a beat
			_spray(anchors[k], (global_position - anchors[k]).normalized())
	if t >= 82 and t < 92:
		_pos += Vector2(0.0, 3.0)  # the drop
		if t == 91:
			Events.camera_shake.emit(2, 8)
			if R29Fx.on():
				_fx_once(&"r29f_log_land", Vector2(_pos.x, floor_y), 1)  # Run 29 F: the drop's rubble (no code dust banks)
			else:
				_dust_f = 0
				_dust_x = _pos.x
			_spray(Vector2(_pos.x, _pos.y + 80.0), Vector2.UP)
	elif t >= 92 and t < 98:
		_pos += Vector2(0.0, -2.0)  # the bounce
	elif t >= 98:
		_drift_to(home(), 0.1)
	if t >= int(data().get("tear_f", 112)):
		torn = true
		phase = 2
		if r31_on():
			stage = 3
			_since_drop = 1  # the second move after the tear may already be the drop
			r31_log.append("stage:3")
		health.invulnerable = false
		phase_changed.emit(2)
		set_state(&"idle")
		state_f = -1
		gap_f = 40


func feedback_weight() -> StringName:
	return &"boss"


func feedback_flash(tail: int, gold: bool) -> void:
	var r: HitReaction = HitReaction.of(self)
	if spec_on():
		r.max_flash_f = 2  # Run 29 F (the lead, B1 walk: the rim read as a full white outline): 2 frames at most
		r.fill_f = 0  # Run 29 F (the sequence critic, 2.5/5: "a full white hit flash on the boss covers the hero"): on a 121 x 180 body the flash is the 1 px rim only, like Desire's
	r.flash(body, tail, gold)


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_worm"  # an existing wet, organic hurt layer (sounds are locked: no new sound without GG)


## The pod came back into the slit (a perfect parry): the heart falls open for the window.
func on_pod_parried(_pod: Node) -> void:
	if state in [&"plea", &"kill", &"spare", &"done"]:
		return
	opens += 1
	set_state(&"open")
	state_f = -1
	Events.camera_shake.emit(2, 8)


func _tick_open() -> void:
	pose = &"idle" if r31_on() else &"tell"  # Run 31: crimson only on a wind-up; fallen open, its veins are amber
	var base: Vector2 = home() if r31_on() else (rest if phase == 1 else home())
	_drift_to(base + Vector2(-10.0, 34.0), 0.12)
	if state_f >= int(data().get("open_f", 120)):
		set_state(&"idle")
		state_f = -1
		gap_f = 40


# ------------------------------------------------------------------ Run 31: the break, the drop, the withering ledge
## Run 31 (F's death-loop finding: FxSpawner never frees a LOOPING sheet, R29Fx hands it back unowned): an R29 effect played once, then gone.
func _fx_once(id: StringName, at: Vector2, facing: int = 1, over_boss: bool = false) -> void:
	var sp: AnimatedSprite2D = R29Fx.spawn(get_tree(), id, at, facing, over_boss)
	if sp != null and sp.sprite_frames != null and sp.sprite_frames.get_animation_loop(sp.animation):
		sp.animation_looped.connect(sp.queue_free)


## Break 1 (66 %): the roots slip and it sags to head height for sag_f ticks (x1.5, no attack: False Knight's stagger), then rises: stage 2.
func _begin_sag() -> void:
	ForestHazards.clear(get_tree())
	set_state(&"sag")
	state_f = -1
	HitFeedback.phase_beat(self)  # the blow that crossed the share lands hard: a freeze, the rim, a 4 px whole-pixel shake
	R35Combat.boss_moment(self, &"phase")  # Run 35 C item 8: + the pixelfx burst of a kill, the hero holds with it
	r31_log.append("sag")


func _tick_sag() -> void:
	var f: int = int(data().get("sag_f", 180))
	pose = &"tell" if state_f < 12 else &"idle"
	if state_f < f - 40:
		_drift_to(Vector2(home().x, floor_y - float(data().get("sag_y_px", 118.0))), 0.12)
	else:
		_drift_to(home(), 0.08)
	if state_f >= f:
		stage = 2
		r31_log.append("stage:2")
		set_state(&"idle")
		state_f = -1
		gap_f = 50


## The canopy drop: the canopy shakes and it strains (the tell), it falls to the floor, a ring of roots runs out both ways along the floor
## (jump it), it lies open (x1.5) and then rises back.
func _tick_drop(t: int, j: Dictionary, tell: int) -> void:
	var fall_f: int = int(j["fall_f"])
	var lie_f: int = int(j["lie_f"])
	var lie_y: float = floor_y - float(j.get("lie_y_px", 92.0))
	if t < tell:
		pose = &"tell" if t >= int(j.get("colour_f", 8)) else &"idle"
		if t == 0:
			drop_x = clampf(hero.global_position.x if hero != null else _pos.x, bounds.x + 90.0, bounds.y - 90.0)
		if t < int(j["lock_f"]) and hero != null:
			drop_x = clampf(hero.global_position.x + signf(_pos.x - hero.global_position.x + 0.01) * 70.0, bounds.x + 90.0, bounds.y - 90.0)
		_drift_to(Vector2(drop_x, floor_y - float(j.get("hang_px", 230.0))), 0.06)  # it rises over where it will land (beside him, never on him), on screen
		_pos.x += float((t % 4) / 2 * 2 - 1) * (1.0 if t > tell / 2 else 0.0)  # it shivers in the second half
		if t == 0 or t == tell / 2:
			Events.camera_shake.emit(1, 8)  # the canopy shakes (whole pixels)
		return
	var u: int = t - tell
	if u < fall_f:
		pose = &"dash"
		_pos = Vector2(drop_x, lerpf(_pos.y, lie_y, clampf(float(u + 1) / float(fall_f), 0.0, 1.0)))
		if u == fall_f - 1:
			Events.camera_shake.emit(2, 12)
			add_hitstop(4)
			drop_ring = 0.0
			r31_log.append("drop")
			if R29Fx.on():
				_fx_once(&"r29f_log_land", Vector2(drop_x, floor_y), 1)
		return
	pose = &"idle"  # landed: the ring's crimson heads are the danger; the heart lies amber (crimson only on a wind-up)
	if drop_ring >= 0.0:
		drop_ring += float(j.get("ring_speed", 5.0))
		var hh: float = float(j.get("ring_h", 20.0))
		for sd: float in [-1.0, 1.0]:
			var hx: float = drop_x + sd * drop_ring
			ForestHazards.hit_hero(get_tree(), Rect2(Vector2(hx - 10.0, floor_y - hh), Vector2(20.0, hh)), self, int(j["damage"]), Vector2(hx, floor_y - hh),
					Vector2(sd * 120.0, -150.0), _drop_marked)
		if drop_ring > float(j.get("ring_px", 420.0)):
			drop_ring = -1.0
	if u < fall_f + lie_f:
		drop_lying = true
		_drift_to(Vector2(drop_x, lie_y), 0.2)
	else:
		drop_lying = false
		drop_ring = -1.0
		_drift_to(home(), 0.07)


## The ledge to wither: the one he stands on, else the nearest to him (never one already gone).
func _wither_pick() -> int:
	if ledges.is_empty() or hero == null:
		return -1
	var best: int = -1
	var best_d: float = INF
	for i: int in ledges.size():
		var r: Rect2 = ledges[i]
		var on: bool = hero.is_on_floor() and absf(hero.global_position.y - r.position.y) < 6.0 and hero.global_position.x >= r.position.x - 4.0 and hero.global_position.x <= r.end.x + 4.0
		if on:
			return i
		var under: bool = hero.global_position.x >= r.position.x - 4.0 and hero.global_position.x <= r.end.x + 4.0 and r.position.y >= hero.global_position.y - 4.0
		var d: float = (r.get_center() - hero.global_position).length() - (400.0 if under else 0.0)  # in the air over a ledge: that ledge
		if d < best_d:
			best_d = d
			best = i
	return best


func _set_ledge(i: int, solid: bool) -> void:
	if i < 0 or i >= ledge_bodies.size() or not is_instance_valid(ledge_bodies[i]):
		return
	for c: Node in ledge_bodies[i].get_children():
		var cs: CollisionShape2D = c as CollisionShape2D
		if cs != null:
			cs.set_deferred(&"disabled", not solid)


func _regrow_all() -> void:
	if wither_i >= 0:
		_set_ledge(wither_i, true)
	wither_i = -1
	wither_until = -1
	wither_hot = false


## Run 31's floor drawings (in the sweep layer, over the play art): the withering ledge's crack and its dead wood, the drop's ring.
func _draw_r31() -> void:
	var crimson: Color = Color("c02a5a")
	var dark: Color = Color("2c1a18")
	var dead: Color = Color("1a1210")
	if wither_i >= 0 and wither_i < ledges.size():
		var r: Rect2 = Rect2(ledges[wither_i].position - global_position, ledges[wither_i].size)
		var j: Dictionary = move(&"wither")
		if wither_hot and state == &"attack" and attack_id == &"wither":
			# the tell: ONE crack runs along the ledge from its middle out to both ends (solid, jagged; crimson from tick 8)
			var k: float = clampf(float(state_f - int(j.get("colour_f", 8))) / float(maxi(1, int(j["tell_f"]) - int(j.get("colour_f", 8)))), 0.0, 1.0)
			var half: float = r.size.x * 0.5 * k
			var x: float = -half
			var n: int = 0
			while x < half:
				var dy: float = float((n * 5 + n / 3) % 3 - 1)
				sweep_layer.draw_rect(Rect2(Vector2(r.get_center().x + x - 1.0, r.position.y + 1.0 + dy), Vector2(5.0, 2.0)), crimson if state_f >= int(j.get("colour_f", 8)) else dark)
				sweep_layer.draw_rect(Rect2(Vector2(r.get_center().x + x - 1.0, r.position.y + 3.0 + dy), Vector2(5.0, 1.0)), dark)
				x += 3.0
				n += 1
		elif not wither_hot:
			# withered: the ledge's top crumbles to dead wood (an ordered dither of dark over it, never alpha), bits falling below
			for yy: int in 10:
				for xx: int in int(r.size.x):
					if (xx + yy * 3) % 4 < 2 + int(yy < 4):
						sweep_layer.draw_rect(Rect2(Vector2(r.position.x + float(xx), r.position.y - 2.0 + float(yy)), Vector2(1.0, 1.0)), dead)
			var fall: float = float((tick - (wither_until - int(j["gone_f"]))) % 40)
			for b: int in 4:
				sweep_layer.draw_rect(Rect2(Vector2(r.position.x + 10.0 + float(b) * r.size.x / 4.0, r.position.y + 10.0 + fall * (1.0 + 0.3 * float(b))), Vector2(2.0, 2.0)), dark)
	if state == &"attack" and attack_id == &"canopy_drop" and state_f < int(move(&"canopy_drop")["tell_f"]):
		# the landing mark: a crack opens in the floor where it will fall (shape first; crimson from tick 8)
		var jd: Dictionary = move(&"canopy_drop")
		var kk: float = clampf(float(state_f) / float(int(jd["tell_f"])), 0.0, 1.0)
		var hw: float = roundf(16.0 + 30.0 * kk)
		var fy2: float = floor_y - global_position.y
		var xx2: float = -hw
		var n2: int = 0
		while xx2 < hw:
			var dy2: float = float((n2 * 5 + n2 / 3) % 3 - 1)
			var cx: float = drop_x - global_position.x + xx2
			sweep_layer.draw_rect(Rect2(Vector2(cx - 1.0, fy2 - 3.0 + dy2), Vector2(5.0, 2.0)), crimson if state_f >= int(jd.get("colour_f", 8)) else dark)
			sweep_layer.draw_rect(Rect2(Vector2(cx - 1.0, fy2 - 1.0 + dy2), Vector2(5.0, 1.0)), dark)
			xx2 += 3.0
			n2 += 1
	if drop_ring >= 0.0:
		var fy: float = floor_y - global_position.y
		var hh: float = float(move(&"canopy_drop").get("ring_h", 20.0))
		for sd: float in [-1.0, 1.0]:
			var head: Vector2 = Vector2(drop_x + sd * drop_ring - global_position.x, fy - hh * 0.5)
			var back: Vector2 = head - Vector2(sd * 40.0, -4.0)
			var tail: Vector2 = Vector2(drop_x - global_position.x, fy - 3.0)
			if absf(back.x - tail.x) > 8.0:
				_root(tail, back, -2.0, 0.0, 5, 8, body.modulate, false, 41, sweep_layer)
			_root(back, head, -2.0, 0.0, 8, 11, body.modulate, true, 43, sweep_layer)


# ------------------------------------------------------------------ the end: kill or spare
func _begin_plea() -> void:
	_regrow_all()
	drop_ring = -1.0
	_plea_x = choose_plea_x(hero.global_position.x if hero != null else 0.0)
	# R61B begin
	if R61Scope.no_choice():
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no plea at all (no plea state, no drop cue): its own death
		return
	# R61B end
	if not torn:
		# it falls: whatever roots still hold it rip out of the trunk (stumps stay, swinging; sap at each break)
		for k: int in anchors.size():
			if snap_tick[k] < 0:
				snap_tick[k] = tick
				_spray(anchors[k], (global_position - anchors[k]).normalized())
		torn = true
	set_state(&"plea")
	state_f = -1
	hold_f = 0
	ForestHazards.clear(get_tree())
	_slam_draw = 0
	GameState.music_cue.emit(&"drop")
	R35Combat.boss_moment(self, &"plea")  # Run 35 C item 8: the last blow lands like a kill, then one beat of stillness before the choice


func plea_spot() -> Vector2:
	if _plea_x < 0.0:
		_plea_x = choose_plea_x(hero.global_position.x if hero != null else 0.0)
	return Vector2(_plea_x, floor_y - 86.0)


## Where it may fall (take 11, the critic: "it drops onto him and he vanishes"): one of the three floor gaps between the walls, the shelves
## and the trunk (never on a platform), the one farthest from him; it keeps >= 92 px between centres (its drawn half 60 + his 8 + 24 clear).
func choose_plea_x(hero_x: float) -> float:
	var xs: Array[float] = PLEA_XS_WIDE if (r31_on() and wide) else PLEA_XS  # Run 31: the wide arena's three floor gaps (between the low ledges)
	var best: float = xs[0]
	var best_d: float = -1.0
	for x: float in xs:
		var d: float = absf(x - hero_x)
		if d > best_d:
			best_d = d
			best = x
		if d >= 92.0 and absf(x - _pos.x) < absf(best - _pos.x) and best_d >= 92.0:
			best = x  # of the clear spots, the nearest one to where it is
	return best


func _tick_plea() -> void:
	pose = &"idle" if spec_on() else &"tell"  # Run 29 F: fallen and harmless, the slit at rest (dim amber): crimson only on a tell
	if tick < r35_still_until:  # Run 35 C item 8: one beat of stillness before it moves and the choice opens
		return
	_drift_to(plea_spot(), 0.12)
	if hero == null:
		return
	hold_f = BossChoice.spare_tick(hero, global_position, hold_f, data())  # Run 29 F: the shared rule (data/bosses/choice.json; this boss's own hold / range)
	if BossChoice.spared(hold_f, data()):
		_begin_spare()


func _begin_kill() -> void:
	_burst_bits()
	if hero != null and absf(plea_spot().x - hero.global_position.x) < 92.0:
		_plea_x = choose_plea_x(hero.global_position.x)  # it collapses beside him, never on him
	torn = true
	_fall_v = 0.0
	set_state(&"kill")
	state_f = -1
	result = &"killed"
	hurtbox.enabled = false
	ForestHazards.clear(get_tree())
	GameState.music_cue.emit(&"killed")
	if BossDeath.on():
		_death = BossDeath.begin(self, &"sapheart", hero)  # Run 45 B: freeze, every shot gone, the hero safe, a heavy shake + a light flash
		_death.control_returned.connect(_death_over)
	else:
		Events.camera_shake.emit(3, 16)


## Run 45 B: the Sapheart's death on the one system: it falls (gravity), then the poses on their ticks: 0 the recoil as the wound bursts (the tell drawing), 1 the sag with the light
## half out, 2 the dead drawing with every ember out; then the dither eats it into Ichor.
func _tick_kill_r45() -> void:
	_death.tick()
	var ground: float = floor_y - 86.0
	if _pos.y < ground - 0.5:
		_fall_v += 0.6
		_pos.y = minf(ground, _pos.y + _fall_v)
		_pos.x = lerpf(_pos.x, plea_spot().x, 0.08)
	var pz: int = _death.pose_index()
	pose = &"tell" if pz == 0 else (&"idle" if pz == 1 else (&"dead" if tex.get(&"dead") != null else &"idle"))
	body.modulate = Color(0.8, 0.77, 0.8) if pz == 1 else Color.WHITE
	slit_light.set(&"light_energy", 0.8 if pz == 0 else (0.35 if pz == 1 else 0.0))
	slit_light.set(&"light_color", Color(0.9, 0.2, 0.4))
	slit_light.position = Vector2(0.0, 86.0)
	_pool = minf(1.0, _pool + 0.012)
	_death.apply_dissolve(body, global_position.y + 96.0, 192.0)
	if _death.gone:
		visible = false
		set_state(&"done")


func _tick_kill() -> void:
	if _death != null:
		_tick_kill_r45()
		return
	pose = &"idle"
	var ground: float = floor_y - 86.0
	if _pos.y < ground - 0.5 and _kill_land < 0:
		# it falls (gravity, no float)
		_fall_v += 0.6
		_pos.y = minf(ground, _pos.y + _fall_v)
		_pos.x = lerpf(_pos.x, plea_spot().x, 0.08)
		pose = &"tell"
		if _pos.y >= ground - 0.5:
			_kill_land = state_f
	elif _kill_land < 0:
		_kill_land = state_f
	if _kill_land >= 0:
		# the death, about 2.5 s of motion (take 14, the critic: "still for ~40 frames"): a recoil, the sag on what is left of its roots, the
		# thud, the split's light dying in three steps, a last drip, spores drifting down the whole time
		var k: int = state_f - _kill_land
		_pool = minf(1.0, _pool + 0.012)
		pose = &"dead" if tex.get(&"dead") != null else &"tell"
		if k < 8:
			_pos.y = ground - float(k) * 0.5  # the recoil as the wound bursts
			pose = &"tell"
		elif k < 40:
			_pos.y = ground - 4.0 + float(k - 8) * 0.28  # it sags
			_pos.x += 0.08 * (1.0 if _pos.x < 320.0 else -1.0)  # and leans
		elif k == 40 and R29Fx.on():
			Events.camera_shake.emit(2, 8)  # the thud
			_fx_once(&"r29f_log_land", Vector2(_pos.x, floor_y), 1)
		elif k == 40:
			Events.camera_shake.emit(2, 8)  # the thud
			_spray(Vector2(_pos.x, floor_y - 3.0), Vector2.UP)
			_bits.append({"p": Vector2(_pos.x - 30.0, floor_y - 2.0), "v": Vector2(-0.6, -0.3), "c": TEAL, "life": 40, "s": Vector2(2, 1), "g": 0.0})
			_bits.append({"p": Vector2(_pos.x + 30.0, floor_y - 2.0), "v": Vector2(0.6, -0.3), "c": TEAL, "life": 40, "s": Vector2(2, 1), "g": 0.0})
		if k == 110 and not R29Fx.on():
			_bits.append({"p": global_position + Vector2(-4.0, 88.0), "v": Vector2(0.0, 0.4), "c": Color("c02a5a"), "life": 30, "s": Vector2(1, 3), "g": 0.06})
		if k % 9 == 0 and k < 140 and not R29Fx.on():
			_bits.append({"p": global_position + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-60.0, 20.0)), "v": Vector2(rng.randf_range(-0.2, 0.2), 0.25),
				"c": MOULD if k % 2 else TEAL, "life": 120, "s": Vector2(1, 2), "g": 0.0})
		# the light dies in three steps
		var step: float = 1.0 if k < 50 else (0.55 if k < 75 else (0.25 if k < 100 else 0.0))
		slit_light.set(&"light_energy", 0.8 * step)
		var out_tint: Color = Color(0.8, 0.77, 0.8) if r31_on() else Color(0.5, 0.48, 0.52)  # Run 31: the new body's dead pose has its embers out already; at 0.5 it read as a black blob
		body.modulate = Color.WHITE.lerp(out_tint, 1.0 - step) if pose == &"dead" else Color.WHITE
	else:
		body.modulate = Color.WHITE
	slit_light.set(&"light_color", Color(0.9, 0.2, 0.4))
	slit_light.position = Vector2(0.0, 86.0)
	if state_f == 24:
		GameState.record_sapheart(&"killed")
		fight_over.emit(&"killed")
		Events.boss_defeated.emit(self, &"killed")
	if state_f >= 170:
		set_state(&"done")


func _begin_spare() -> void:
	_pool = 0.0
	set_state(&"spare")
	state_f = -1
	result = &"spared"
	hurtbox.enabled = false
	ForestHazards.clear(get_tree())
	GameState.record_sapheart(&"spared")
	GameState.music_cue.emit(&"spared")
	_fx_once(&"r29f_spare_bloom", global_position + Vector2(-16.0, 60.0), 1, true)  # Run 29 F: nature/healing-bloom in cold teal


func _tick_spare() -> void:
	pose = &"idle"
	# it rises straight up first, then goes home above his head (it never passes through him on the way back to the hollow)
	if _pos.y > rest.y + 12.0:
		_drift_to(Vector2(_pos.x, rest.y), 0.06)
	else:
		_drift_to(rest, 0.05)
	_spare_bind = minf(1.0, float(state_f) / 90.0)
	body.modulate = Color.WHITE.lerp(SPARE_TINT, _spare_bind)
	if state_f == 90:
		fight_over.emit(&"spared")
		Events.boss_defeated.emit(self, &"spared")
	if state_f >= 150:
		set_state(&"done")


## A finished fight on re-entering the arena: the heart is where the choice left it, still.
func set_done(res: StringName) -> void:
	result = res
	started = false
	hurtbox.enabled = false
	set_state(&"done")
	if res == &"killed":
		torn = true
		_pool = 1.0
		_pos = plea_spot()
		pose = &"dead" if tex.get(&"dead") != null else &"idle"
		body.modulate = Color.WHITE if tex.get(&"dead") != null else KILL_TINT
		if BossDeath.on():
			visible = false  # Run 45 B: it dissolved into Ichor; the arena is empty on re-entry
	else:
		_pos = rest
		body.modulate = SPARE_TINT
		_spare_bind = 1.0
	_place()
	bind_layer.queue_redraw()


# ------------------------------------------------------------------ the tendrils and the marks (drawn in code, whole pixels, behind the heart)
func _draw() -> void:
	var tint: Color = body.modulate
	if _dust_f >= 0:
		# the tear's landing: dust runs out along the floor both ways (two low banks of grey-teal flecks, 3 px a tick, thinning)
		var fy: float = floor_y - global_position.y
		for side: float in [-1.0, 1.0]:
			var x0: float = _dust_x - global_position.x + side * (20.0 + float(_dust_f) * 3.0)
			for k: int in maxi(1, 8 - _dust_f / 4):
				var dx: float = side * float(k) * 4.0
				var h: float = float(maxi(1, 4 - _dust_f / 8 - k / 3))
				draw_rect(Rect2(Vector2(x0 - dx, fy - h - float(k % 2)), Vector2(3.0, h)), Color("507a76") if k % 2 else Color("3b666a"))
	if _pool > 0.0:
		# the sap pool (take 14: no straight line): uneven blots soaking into the root floor under the split, spreading; dark crimson with a
		# few lit pixels, its edge broken
		var half: float = roundf(16.0 + 40.0 * _pool)
		var y0: float = floor_y - global_position.y - 1.0
		var xx: float = -half
		var nb: int = 0
		while xx < half:
			var wb: float = 3.0 + float((nb * 7) % 6)
			var hb: float = 1.0 + float((nb * 5) % 3)
			if (nb * 11) % 9 != 4:
				draw_rect(Rect2(Vector2(xx, y0 - hb + 2.0 + float(nb % 2)), Vector2(wb, hb)), Color("5a1e2e") if nb % 3 else Color("7a1e3a"))
				if nb % 4 == 1:
					draw_rect(Rect2(Vector2(xx + 1.0, y0 - hb + 2.0 + float(nb % 2)), Vector2(1.0, 1.0)), Color("c02a5a"))
			xx += wb + float((nb * 3) % 3)
			nb += 1
	var tie: Array[Vector2] = [Vector2(-6.0, -78.0), Vector2(18.0, -70.0), Vector2(40.0, -40.0)]  ## the root stumps on its crown and back
	if true:
		for i: int in anchors.size():
			var sway: float = roundf(3.0 * sin(float(tick) * 0.035 + float(i) * 1.7))
			var cut: bool = torn or phase == 2 or (state == &"tear" and snapped > i)
			if cut:
				# the torn stump stays in the trunk, swinging after the snap (the swing dies away over ~1 s), its torn end raw crimson
				var since: float = float(tick - snap_tick[i]) if snap_tick[i] >= 0 else 999.0
				var swing: float = 0.6 * sin(since * 0.32) * exp(-since / 45.0)
				var hang: Vector2 = Vector2(-16.0 - float(i) * 4.0, 30.0 + float(i) * 6.0).rotated(swing)
				var dead: Color = tint * Color(0.62, 0.58, 0.56) if since > 120.0 else tint  # after ~2 s the stump is dead wood
				_root(anchors[i] - global_position, anchors[i] - global_position + hang, 3.0, sway * 0.5, 13, 5, dead, since < 60.0, i * 5 + 3)
			if not cut and state != &"spare":
				# taut before it snaps: the sag goes out of it and it thins
				var st: float = strain[i] if state == &"tear" else (_swing_taut if state == &"attack" and attack_id == &"swing" else 0.0)
				var thick: int = 4 if r31_on() else 0  # Run 31 (the lead: "the hanging cords read as thin lines"): roots with body
				_root(tie[i], anchors[i] - global_position, lerpf(-26.0 + float(i) * 22.0, 0.0, st), sway * (1.0 - st), maxi(3, 7 + thick - roundi(st * 3.0)),
						maxi(5, 12 + thick + 2 - roundi(st * 5.0)), tint, st > 0.6, i * 13)
			elif state == &"spare" and not cut:
				_root(tie[i], anchors[i] - global_position, -26.0 + float(i) * 22.0, sway, 7, 12, tint, false, i * 13)
			else:
				# torn: the root hangs and drags behind where it has been (its end follows the trail, sagging)
				var back: Vector2 = _trail[mini(_trail.size() - 1, 14 + i * 10)] if not _trail.is_empty() else _pos
				var lag: Vector2 = (back - global_position).limit_length(22.0)  # short torn remnants: it tore free, nothing reaches back to the trunk
				var end: Vector2 = tie[i] + lag + Vector2(10.0 + float(i) * 6.0, 26.0 + float(i) * 6.0)
				_root(tie[i], end, 6.0, sway, 6, 3, tint * Color(0.8, 0.76, 0.74), false, i * 13)
		if _slam_draw > 0 and state in [&"attack", &"idle"]:
			var hot: bool = state == &"attack" and attack_id == &"slam" and state_f >= int(move(&"slam").get("colour_f", 8)) and state_f < int(move(&"slam")["tell_f"]) + int(move(&"slam")["active_f"])
			_root(Vector2(-30.0, 40.0), _slam_tip - global_position, -14.0, 0.0, 9, 5, tint, hot, 7)
	if state == &"attack" and attack_id == &"rain" and state_f >= int(move(&"rain")["colour_f"]) and state_f < int(move(&"rain")["tell_f"]):
		# the tell: a hanging root over each cluster (a dark 2 px root down from the canopy, swaying a pixel) with a bead of sap swelling at its
		# tip, crimson, a hot pixel in the last 12 ticks; one bead per root (two side by side read as eyes); the lane's canopy stays bare
		var hot_tip: bool = int(move(&"rain")["tell_f"]) - state_f <= 12
		for ci: int in rain_cols.size():
			# sap gathering on the canopy's lower edge into a drip that lengthens and swells (take 11, the critic: no threads, no dot tips):
			# a 3 px neck, a 5 px foot, crimson with a lit pink side, an ink outline; no glow
			var bx: float = rain_cols[ci] - global_position.x + float((ci + tick / 20) % 2)
			var by: float = canopy_y - global_position.y + float((ci * 5) % 7)
			var drip: float = float(mini(9, 2 + (state_f - int(move(&"rain")["colour_f"])) / 3))
			draw_rect(Rect2(Vector2(bx - 2.0, by - 1.0), Vector2(5.0, drip + 1.0)), ForestHazards.INK)
			draw_rect(Rect2(Vector2(bx - 1.0, by), Vector2(3.0, drip)), ForestHazards.RED_LO)
			draw_rect(Rect2(Vector2(bx - 3.0, by + drip - 2.0), Vector2(7.0, 6.0)), ForestHazards.INK)
			draw_rect(Rect2(Vector2(bx - 2.0, by + drip - 1.0), Vector2(5.0, 4.0)), ForestHazards.RED_MID)
			draw_rect(Rect2(Vector2(bx - 1.0, by + drip - 1.0), Vector2(1.0, 2.0)), ForestHazards.RED_HOT if hot_tip else ForestHazards.PINK)
	if state == &"attack" and attack_id == &"cage" and state_f >= int(move(&"cage")["colour_f"]) and not dash_moving and dash_plan == 0:
		# the cage's tell: ONE crack runs in from each wall to the gap's edge (not a row of dashes), widening as it comes
		var half2: float = float(move(&"cage")["gap_px"]) * 0.5
		var k4: float = clampf(float(state_f - int(move(&"cage")["colour_f"])) / 36.0, 0.0, 1.0)
		var fy2: float = floor_y - global_position.y
		for side2: int in 2:
			var x_from: float = (bounds.x + 4.0) if side2 == 0 else (bounds.y - 4.0)
			var x_to: float = (cage_x - half2) if side2 == 0 else (cage_x + half2)
			var x_end: float = lerpf(x_from, x_to, k4)
			var lo: float = minf(x_from, x_end) - global_position.x
			var wd: float = absf(x_end - x_from)
			var late2: bool = int(move(&"cage")["tell_f"]) - state_f <= 12
			ForestHazards.draw_crack(self, lo, lo + wd, fy2, side2 * 5 + 1, late2)
			var fx2: float = lo + 5.0
			var nf: int = 0
			while fx2 < lo + wd - 4.0:  # forks off the crack, irregular
				draw_rect(Rect2(Vector2(fx2, fy2 - 4.0 - float(nf % 2)), Vector2(2.0, 1.0)), ForestHazards.RED_MID)
				fx2 += 9.0 + float((nf * 7) % 11)
				nf += 1
	if state == &"attack" and attack_id == &"seedlings" and state_f >= int(move(&"seedlings")["colour_f"]):
		for sx: float in seed_marks:  # a crimson crack where each seedling will drop
			var o: Vector2 = Vector2(sx, floor_y) - global_position
			draw_rect(Rect2(o + Vector2(-7.0, -1.0), Vector2(14.0, 1.0)), ForestHazards.RED_MID)
			draw_rect(Rect2(o + Vector2(-3.0, -2.0), Vector2(6.0, 1.0)), ForestHazards.RED_HOT)
	if pose == &"tell" and state not in [&"kill", &"done"]:
		pass
	if state == &"plea" and state_f >= 30:
		# the choice, readable in one still: two key caps over the fallen heart (ATTACK ends it; HOLD the interact key binds it)
		# left of the fallen heart, clear of its drawing and its roots (the lead: the caps sat over the roots)
		# above its crown, clear of the fungus shelves and the roots
		BossChoice.prompts(self, Vector2(0.0, -116.0), {"prompt_spare": "HOLD: BIND IT"})  # Run 29 F: the shared kill / spare caps (keys from the input map)


## The spare: its own roots close over it like ribs (drawn in as the bind grows, over the heart, in bark with a cold teal lit edge: purified).
## The kill (take 8, the critic: the hero's white rings read as letters): a sap burst out of the slit, bark splinters thrown and falling,
## and dull spores drifting down from it: little drawn bits on whole pixels, gravity, no glow, gone in about 3 s.
func _burst_bits() -> void:
	if R29Fx.on():
		_fx_once(&"r29f_kill_leaves", global_position + Vector2(-16.0, 40.0), 1, true)  # Run 29 F: nature/leaf-storm in bark
		_fx_once(&"r29f_hit_kill", global_position + Vector2(-16.0, 4.0), 1, true)
		return
	var at: Vector2 = global_position + Vector2(-16.0, 4.0)
	for i: int in 16:
		var a: float = -PI * 0.5 + (rng.randf() - 0.5) * 2.6
		_bits.append({"p": at, "v": Vector2.RIGHT.rotated(a) * (1.4 + rng.randf() * 2.2), "c": Color("8a6a52") if i % 3 else Color("6b4230"), "life": 90 + rng.randi_range(0, 60),
			"s": Vector2(4, 2) if i % 2 else Vector2(2, 4), "g": 0.12})
	for i: int in 12:
		var a2: float = -PI * 0.5 + (rng.randf() - 0.5) * 2.0
		_bits.append({"p": at, "v": Vector2.RIGHT.rotated(a2) * (2.0 + rng.randf() * 2.0), "c": Color("c02a5a") if i % 2 else Color("7a1e3a"),
			"life": 70 + rng.randi_range(0, 40), "s": Vector2(2, 2), "g": 0.16})
	for i: int in 3:  # the fungus shelves break off its shoulder and fall (they stay on the floor a while)
		_bits.append({"p": global_position + Vector2(20.0 + float(i) * 8.0, -40.0 + float(i) * 14.0), "v": Vector2(rng.randf_range(0.3, 1.1), -0.5),
			"c": MOULD if i % 2 else TEAL, "life": 200, "s": Vector2(10, 3), "g": 0.18, "keep": true, "shelf": true})
	for i: int in 14:
		_bits.append({"p": global_position + Vector2(rng.randf_range(-50.0, 50.0), rng.randf_range(-70.0, 40.0)),
			"v": Vector2(rng.randf_range(-0.2, 0.2), 0.2 + rng.randf() * 0.25), "c": MOULD if i % 2 else TEAL, "life": 160 + rng.randi_range(0, 80),
			"s": Vector2(1, 2), "g": 0.0})


## Sap thrown at a break (the tear's snap, the kill's landing): a short fan of crimson drops in direction `dir`.
func _spray(at: Vector2, dir: Vector2) -> void:
	if R29Fx.on():
		_fx_once(&"r29f_tear", at, 1 if dir.x >= 0.0 else -1)  # Run 29 F: nature/vine-whip in bark (no code sap drops)
		return
	for i: int in 10:
		var a: float = dir.angle() + (rng.randf() - 0.5) * 1.4
		_bits.append({"p": at, "v": Vector2.RIGHT.rotated(a) * (1.2 + rng.randf() * 2.4), "c": Color("c02a5a") if i % 2 else Color("7a1e3a"),
			"life": 50 + rng.randi_range(0, 30), "s": Vector2(2, 2), "g": 0.15})


func _step_bits() -> void:
	for i: int in range(_bits.size() - 1, -1, -1):
		var b: Dictionary = _bits[i]
		var v: Vector2 = b["v"]
		v.y += float(b["g"])
		var p: Vector2 = (b["p"] as Vector2) + v
		if p.y > floor_y - 1.0:
			p.y = floor_y - 1.0
			v = Vector2(v.x * 0.5, 0.0)
			if not bool(b.get("keep", false)):
				b["life"] = mini(int(b["life"]), 6)  # a landed bit soaks in at once (a row of them on the floor read as a dotted line)
		b["v"] = v
		b["p"] = p
		b["life"] = int(b["life"]) - 1
		if int(b["life"]) <= 0:
			_bits.remove_at(i)


func _draw_bind() -> void:
	if pose == &"tell" and not state in [&"kill", &"done", &"spare"]:
		# two dark veins across the open split (the round edge of its glow, broken: it reads as torn flesh, not a lamp)
		var vc: Color = Color("3b221f")
		for v: int in 2:
			var vx: float = -34.0 + float(v) * 10.0
			for t2: int in 26:
				var vy: float = -36.0 + float(t2) * 3.0 + float(v) * 9.0
				var wob: float = roundf(2.0 * sin(float(t2) * 0.6 + float(v) * 2.0))
				bind_layer.draw_rect(Rect2(Vector2(vx + float(t2) * 0.9 + wob, vy), Vector2(1.0, 3.0)), vc)
	for b: Dictionary in _bits:
		var sz: Vector2 = b["s"]
		var o: Vector2 = ((b["p"] as Vector2) - global_position).round()
		if bool(b.get("shelf", false)):
			# a broken fungus shelf: a little cap (a lit rim on top, gills under), not a bar
			bind_layer.draw_rect(Rect2(o + Vector2(1.0, -1.0), Vector2(8.0, 5.0)), Color("0b0912"))
			bind_layer.draw_rect(Rect2(o + Vector2(0.0, 0.0), Vector2(10.0, 3.0)), Color("0b0912"))
			bind_layer.draw_rect(Rect2(o + Vector2(2.0, 0.0), Vector2(6.0, 1.0)), Color("8aa28f"))
			bind_layer.draw_rect(Rect2(o + Vector2(1.0, 1.0), Vector2(8.0, 1.0)), b["c"] as Color)
			bind_layer.draw_rect(Rect2(o + Vector2(2.0, 2.0), Vector2(6.0, 1.0)), Color("2c545b"))
			continue
		bind_layer.draw_rect(Rect2(o - Vector2.ONE, sz + Vector2(2, 2)), Color("0b0912"))  # an ink rim so a bit reads on the dark heart
		bind_layer.draw_rect(Rect2(o, sz), b["c"] as Color)
	if _spare_bind <= 0.0:
		return
	var n: int = roundi(_spare_bind * 5.0)
	for k: int in n:
		var y: float = -58.0 + float(k) * 26.0
		var half: float = 34.0 + 20.0 * sin(PI * (float(k) + 0.5) / 5.0)
		# each band is one of its own roots, curving round its front (drawn like the tendrils), lit a cold teal
		_root(Vector2(-half, y - 4.0), Vector2(half, y + 4.0), 12.0, 0.0, 5, 6, Color(0.8, 1.0, 1.0), false, k * 7, bind_layer)


## A root from `a` to `b` (local), drawn as a living tube (take 8, the critic: "even-width bars with right-angle bends"): a cubic S-curve
## sagging by `sag` and swaying by `sway`, its thickness tapering from `w0` to `w1` with a swell and pinch along it and a slow sap pulse that
## travels down it (a slightly fatter, redder band); every cross-section is a disc stamped in horizontal spans (an ink rim, the bark, a dark
## underside and a lit side that follows the curve's own normal), a knot every ~16 px with a mould fleck. Whole pixels; `ci` draws elsewhere.
func _root(a: Vector2, b: Vector2, sag: float, sway: float, w0: int, w1: int, tint: Color, hot: bool, seed: int, ci: CanvasItem = null) -> void:
	var cv: CanvasItem = ci if ci != null else self
	var d: Vector2 = b - a
	var c1: Vector2 = a + d * 0.30 + Vector2(0.0, sag + sway) + d.orthogonal().normalized() * 34.0
	var c2: Vector2 = a + d * 0.70 + Vector2(0.0, -sag * 0.5 - sway) - d.orthogonal().normalized() * 30.0
	var length: float = a.distance_to(b) + absf(sag)
	var steps: int = maxi(4, int(length / 2.0))
	var pulse: float = fmod(float(tick) * 0.012 + float(seed) * 0.07, 1.0)
	var ink: Color = Color("0b0912") * tint
	var stamps: Array[Vector3] = []  ## x, y, radius
	var cols: Array[Color] = []
	var lits: Array[Vector2] = []
	var last: Vector2i = Vector2i(999999, 999999)
	for s: int in steps + 1:
		var t: float = float(s) / float(steps)
		var u: float = 1.0 - t
		var p: Vector2 = a * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + b * t * t * t
		var tan: Vector2 = (3.0 * u * u * (c1 - a) + 6.0 * u * t * (c2 - c1) + 3.0 * t * t * (b - c2)).normalized()
		var q: Vector2i = Vector2i(roundi(p.x), roundi(p.y))
		if q == last:
			continue
		last = q
		var w: float = lerpf(float(w0), float(w1), t) + 1.5 * sin(t * PI * 3.0 + float(seed))
		var at_pulse: bool = absf(t - pulse) < 0.05
		if at_pulse:
			w += 1.0
		var knot: bool = ((s + seed) % 8) == 0
		if knot:
			w += 1.5
		var r: float = maxf(1.5, w * 0.5)
		stamps.append(Vector3(float(q.x), float(q.y), r))
		var red: bool = hot and t > 0.78
		var body_c: Color = ForestHazards.RED_MID if red else (Color("5e2418") if at_pulse else (BARK_HI if ((s * 7 + seed) % 13) < 2 else BARK))
		cols.append(body_c * tint)
		var nrm: Vector2 = tan.orthogonal()
		if nrm.y > 0.0:
			nrm = -nrm  # the lit side faces up (the canopy's light)
		lits.append(nrm * r * 0.45)
	for i: int in stamps.size():
		_disc(cv, Vector2(stamps[i].x, stamps[i].y), stamps[i].z + 1.0, ink)
	for i: int in stamps.size():
		_disc(cv, Vector2(stamps[i].x, stamps[i].y) - lits[i] * 0.35, stamps[i].z, BARK_LO * tint)
	for i: int in stamps.size():
		_disc(cv, Vector2(stamps[i].x, stamps[i].y) + lits[i] * 0.3, stamps[i].z - 0.8, cols[i])
	for i: int in stamps.size():
		if (i + seed) % 3 != 0:
			# fibrous light: a short streak along the lit side (never a dot or a cross), its length varying
			var lc: Color = (ForestHazards.RED_MID if hot and float(i) / float(stamps.size()) > 0.88 else (MOULD if (i + seed) % 17 == 0 else BARK_HI)) * tint
			var lp: Vector2 = (Vector2(stamps[i].x, stamps[i].y) + lits[i]).round()
			cv.draw_rect(Rect2(lp - Vector2(1.0, 0.0), Vector2(2.0 + float((i * 5 + seed) % 3), 1.0)), lc)


## A filled disc of radius `r` at `c` in horizontal spans (whole pixels).
func _disc(cv: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var ri: int = int(ceilf(r))
	var cx: float = roundf(c.x)
	var cy: float = roundf(c.y)
	for dy: int in range(-ri, ri + 1):
		var hw: float = floorf(sqrt(maxf(0.0, r * r - float(dy * dy))))
		if hw < 0.0:
			continue
		cv.draw_rect(Rect2(Vector2(cx - hw, cy + float(dy)), Vector2(hw * 2.0 + 1.0, 1.0)), col)
# R54 begin


## Run 54 lane B (B5): the boss bar's marks at its own stage lines (R31 REBUILT: the sag at sag_at 0.66, the tear at tear_at 0.33; else the tear at phase2_at).
static func r54_phase_lines() -> Array:
	var out: Array = []
	if r31_on():
		out.append(float(data().get("sag_at", 0.66)))
		if Sapheart.phase2_on():
			out.append(float(data().get("tear_at", 0.33)))
	elif Sapheart.phase2_on():
		out.append(float(data().get("phase2_at", 0.5)))
	return out

# R54 end
