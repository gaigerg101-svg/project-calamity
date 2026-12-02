class_name BossDeath
extends RefCounted
## Run 45 lane B (GG, 22 Nov: "a cinematic death animation for all these bosses ... it just stays smiling and stays up"): the ONE boss death.
## A boss's kill state creates one of these (`BossDeath.begin(boss, &"rot_serpent", hero)`) on the killing blow and calls `tick()` once per boss tick; the
## boss draws its own collapse poses (`pose_index()`), applies the dissolve (`apply_dissolve()`) and hands the room its `fight_over` when `finished` fires.
## The timeline (data/bosses/boss_death.json; whole ticks of BOSS time: it freezes with the boss; law: docs/goal45/research/boss_death_and_ai.md 1-9):
##   blow      the boss and the hero freeze `freeze_f` (14-20) ticks: nothing moves but the sparks; every hostile shot and hazard is gone on this tick and the hero cannot be
##             hurt from here on; a light flash (a pixelfx burst + W's Juice flash, never a full screen) and a heavy shake (6 px / 20 ticks)
##   t = 0     the freeze is over: Beats plays `boss_kill` (0.4x for 30 ticks, 0.65x for 8, 0.85x for 8: whole ticks, eased back, music kept)
##   pose_at   the drawn collapse: index 0, 1, 2 (>= 3) at the data's ticks, none held more than 30
##   dissolve  a dithered dissolve (game/bosses/boss_dissolve.gdshader: ordered 4x4, opaque ember colours, alpha 0/255) into Ichor
##   ichor_at  the Ichor leaves the body (M's IchorPickup.burst: it flies to him)
##   control   the hero gets his controls back at `control_back_f` (a decision stated in data, not an accident); the boss is gone at `gone_at_f`
## A boss NEVER stands or smiles after 0 hp: from the blow on its state is the kill state, the idle drawing is never played again (the boss's own tests pin it).
## Desire is not touched: it has its own authored death (rooms/finale).

const DATA_PATH: String = "res://data/bosses/boss_death.json"
const SHADER_PATH: String = "res://game/bosses/boss_dissolve.gdshader"
const LOCK: StringName = &"boss_death"
const HAZARD_GROUPS: Array[StringName] = [&"forest_hazard", &"worm_hazard", &"golem_hazard", &"rimefang_hazard"]
const AMBER: Color = Color("e08a14")  ## Ichor's colour in the fallback burst (never gold: gold is the parry)
const JUICE_PATH: String = "res://game/combat/juice.gd"
const ICHOR_PATH: String = "res://game/enemies/ichor_pickup.gd"

const ROW: StringName = &"r45b_boss_death"
const TAB: String = "FOREST BOSS"
const DEFAULT_ON: bool = true  ## ON since the lead played it (22 Nov, MIGRATIONS[7] r45b_boss_death false -> true)

signal pose_changed(index: int)
signal ichor_released(at: Vector2, amount: int)
signal control_returned()
signal finished()

static var _cfg: Dictionary = {}
static var _active: Array[BossDeath] = []
static var log: Array[Dictionary] = []  ## {boss, ev, t, tick}: tests and the report
static var shader: Shader = null

var boss: Node2D = null
var id: StringName = &""
var hero: Hero = null
var cfg: Dictionary = {}
var t: int = 0  ## boss ticks since the freeze ended
var pose: int = -1
var cleared: int = 0  ## hostile things removed on the blow
var control_back: bool = false
var gone: bool = false
var ichor_out: bool = false
var begun_tick: int = 0
var _iframes_before: bool = false
var _locked: bool = false
var _slow_played: bool = false
var _material: ShaderMaterial = null


# ------------------------------------------------------------------ the switch (registered in setup by each boss's own registrar)
static func register_f2() -> void:
	F2Tunables.section_of_tab[TAB] = "BOSSES"
	F2Tunables.add_toggle(TAB, ROW, "R45 BOSS DEATH (ALL BOSSES)", "ON (Run 45 B, GG 'a cinematic death for all these bosses ... it just stays smiling and stays up'): the killing blow freezes 16 ticks, every shot is gone, a slow fall at 0.4x, a drawn collapse and a dither into Ichor, the controls back at a stated tick; the plea is drawn beaten (mouth shut, eye dim). OFF: Run 44's kill exactly", DEFAULT_ON)


static func on() -> bool:
	return F2Tunables.get_b(ROW, DEFAULT_ON)


# ------------------------------------------------------------------ data
static func data() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_cfg = parsed if parsed is Dictionary else {}
	return _cfg


## The default row with `id`'s own numbers on top.
static func config_of(boss_id: StringName) -> Dictionary:
	var d: Dictionary = (data().get("default", {}) as Dictionary).duplicate(true)
	var own: Variant = data().get(String(boss_id), null)
	if own is Dictionary:
		d.merge(own as Dictionary, true)
	return d


static func limits() -> Dictionary:
	return data().get("limits", {}) as Dictionary


## Every ticking death is let go (a freed room, a test): the hero is never left locked.
static func release_all() -> void:
	for d: BossDeath in _active.duplicate():
		d.release()
	_active.clear()


static func active() -> Array[BossDeath]:
	return _active


# ------------------------------------------------------------------ the blow
## The killing blow: freeze both, clear every hostile thing, protect and lock the hero, flash, shake. Returns the death the boss then ticks.
static func begin(b: Node2D, boss_id: StringName, h: Hero) -> BossDeath:
	var d: BossDeath = BossDeath.new()
	d.boss = b
	d.id = boss_id
	d.hero = h
	d.cfg = config_of(boss_id)
	d.begun_tick = Engine.get_physics_frames()
	_active.append(d)
	var tree: SceneTree = b.get_tree() if b != null and b.is_inside_tree() else null
	var freeze: int = int(d.cfg.get("freeze_f", 16))
	if b is Actor:
		(b as Actor).add_hitstop(freeze)
	if h != null:
		h.add_hitstop(freeze)
	if tree != null:
		d.cleared = clear_hostile(tree, b)
	d._take_hero()
	d._flash_and_shake()
	d._note("blow")
	# R57S begin
	StoryHook.fire(StringName("hook_death_" + String(boss_id)), h, b)  # Run 57 S: the partner's death beat (an empty line key: nothing is said or added until data/story/lines.json has it)
	# R57S end
	return d


## Every hostile shot, hazard and add of the fight, now. The boss's own `_clear_hazards()` (Rimefang's fire, bits, smears) runs too. Returns how many nodes went.
static func clear_hostile(tree: SceneTree, b: Node = null) -> int:
	var n_cleared: int = 0
	for g: StringName in HAZARD_GROUPS:
		for n: Node in tree.get_nodes_in_group(g):
			if not n.is_queued_for_deletion():
				n.queue_free()
				n_cleared += 1
	for n: Node in tree.get_nodes_in_group(&"projectiles"):
		if n.is_queued_for_deletion():
			continue
		if n.get(&"team") == &"hero":
			continue
		n.set(&"active", false)
		n.queue_free()
		n_cleared += 1
	if b != null and b.has_method(&"clear_hazards_for_death"):
		b.call(&"clear_hazards_for_death")
	return n_cleared


func _take_hero() -> void:
	if hero == null or not is_instance_valid(hero) or _locked:
		return
	_locked = true
	_iframes_before = hero.extra_iframes
	hero.extra_iframes = true  # nothing hurts him from the blow on (rule 2)
	hero.input.set_lock(LOCK, true)


## Hands the controls back (idempotent). Called at `control_back_f`, and by release_all.
func release() -> void:
	if _locked and hero != null and is_instance_valid(hero):
		hero.input.set_lock(LOCK, false)
		hero.extra_iframes = _iframes_before
		if not _iframes_before:
			hero.hurt_iframes = false
	_locked = false
	if not control_back:
		control_back = true
		control_returned.emit()
		_note("control")
	_active.erase(self)
	if is_instance_valid(boss):
		boss.set_meta(&"boss_death_done", true)


func hero_locked() -> bool:
	return _locked


# ------------------------------------------------------------------ the tick
## Once per boss tick in its kill state (the boss's hit-stop holds it, so the freeze is real).
func tick() -> void:
	if gone:
		return
	if t == 0 and not _slow_played:
		_slow_played = true
		_play_slow()
		_note("slow")
		_set_pose(0)
	t += 1
	var at: Array = cfg.get("pose_at_f", [0, 30, 62]) as Array
	for i: int in at.size():
		if t >= int(at[i]) and i > pose:
			_set_pose(i)
	if not ichor_out and t >= int(cfg.get("ichor_at_f", 100)):
		ichor_out = true
		_release_ichor()
	if not control_back and t >= int(cfg.get("control_back_f", 112)):
		# R62B begin
		_r62b_leave()  # the Headmaster and Rimefang end their fight on control_returned: the remnant is left here, behind the body still dissolving
		# R62B end
		release()
	if t >= int(cfg.get("gone_at_f", 150)):
		gone = true
		_note("gone")
		# R62B begin
		_r62b_leave()  # Run 62 B (BOSSES > R62 BOSS ENDS): something left where it died (OFF: nothing)
		# R62B end
		finished.emit()


# R62B begin
var _r62b_left: bool = false


## Run 62 B: the remnant once per death, when control comes back (a fight that ends on control_returned never reaches "gone") or at "gone".
func _r62b_leave() -> void:
	if _r62b_left:
		return
	_r62b_left = true
	R62BRemnant.place(boss, id)
# R62B end


func _set_pose(i: int) -> void:
	pose = i
	_note("pose%d" % i)
	pose_changed.emit(i)


func pose_index() -> int:
	return maxi(0, pose)


func pose_count() -> int:
	return (cfg.get("pose_at_f", []) as Array).size()


## 0 .. 1: how far the dither has eaten the body (0 before `dissolve_at_f`).
func dissolve() -> float:
	var a: int = int(cfg.get("dissolve_at_f", 92))
	var n: int = maxi(1, int(cfg.get("dissolve_f", 56)))
	return clampf(float(t - a) / float(n), 0.0, 1.0)


## Puts the dither on a CanvasItem (the boss's body sprite, or the boss itself when it draws in code) and drives it; `feet_y` is world y of its feet.
func apply_dissolve(item: CanvasItem, feet_y: float, height_px: float) -> void:
	if item == null:
		return
	var p: float = dissolve()
	if p <= 0.0:
		if item.material == _material and _material != null:
			item.material = null
		return
	if shader == null:
		shader = load(SHADER_PATH) as Shader
	if shader == null:
		return
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = shader
	item.material = _material
	_material.set_shader_parameter(&"progress", p)
	_material.set_shader_parameter(&"feet_y", feet_y)
	_material.set_shader_parameter(&"height_px", height_px)


# ------------------------------------------------------------------ the pieces (the others' calls are looked up by name until they land)
func _flash_and_shake() -> void:
	var px: int = int(cfg.get("shake_px", 6))
	var ticks: int = int(cfg.get("shake_f", 20))
	var weight: StringName = StringName(String(cfg.get("shake_weight", "boss_kill")))
	var at: Vector2 = boss.global_position + Vector2(0.0, -24.0) if boss != null and boss.is_inside_tree() else Vector2.INF
	# W's Juice (Run 45 W, commit 4af33672e): shake(&"boss_kill") = 6 px / 20 ticks, flash(at, radius_px, ticks, colour) = a short LIGHT, never full screen. Both land
	# together, so `flash` marks the new API; before it merges the old Events.camera_shake carries the same numbers.
	var new_juice: bool = _has_static(JUICE_PATH, &"flash")
	if new_juice:
		_static_call(JUICE_PATH, &"shake", [weight])
		_static_call(JUICE_PATH, &"flash", [at, int(cfg.get("flash_radius_px", 110)), int(cfg.get("flash_f", 3)) + 5, Color(1.0, 0.78, 0.5)])
	else:
		Events.camera_shake.emit(px, ticks)
	if boss != null and boss.is_inside_tree():
		var sp: StringName = R29Fx.crunch_spark(String(cfg.get("spark", "boss_big")), &"hit_spark")
		if FxSpawner.has_fx(sp):
			FxSpawner.spawn_in(boss.get_tree(), sp, boss.global_position.round(), 1, 0.0)


func _play_slow() -> void:
	var beat: StringName = StringName(String(cfg.get("slow_beat", "boss_kill")))
	if boss == null or not boss.is_inside_tree():
		return
	Beats.play(beat, {"boss": boss})  # off in a headless run and when the BEATS master row is off: the death then runs at full speed, the same ticks


func _release_ichor() -> void:
	if boss == null or not boss.is_inside_tree():
		return
	var at: Vector2 = boss.global_position + Vector2(0.0, -24.0)
	var amount: int = int(cfg.get("ichor", 0))
	_note("ichor")
	ichor_released.emit(at, amount)
	if not _static_call(ICHOR_PATH, &"burst", [at, amount]):
		IchorBurst.spawn(boss.get_tree(), at, AMBER, 2.0)


static func _has_static(path: String, method: StringName) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var s: Script = load(path) as Script
	return s != null and s.has_method(method)


## A static function of another lane's class, by script path and name: false when it is not there yet (so this file parses and runs before they merge).
static func _static_call(path: String, method: StringName, args: Array) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var s: Script = load(path) as Script
	if s == null or not s.has_method(method):
		return false
	s.callv(method, args)
	return true


func _note(ev: String) -> void:
	log.append({"boss": String(id), "ev": ev, "t": t, "tick": Engine.get_physics_frames()})
	if log.size() > 120:
		log.pop_front()
