class_name Mawroot
extends IchorEnemy
## Run 28 lane F, the Forest's enemy #1 (game/enemies/forest/forest_mawroot.json; docs/goal28/research/forest_enemies.md rank 1): the PARRY
## teacher. A rotted stump whose crown is a jaw. Rooted: it never moves, never chases, is never pushed (crunch_push_mult 0).
##   * within engage_px (70) it REARS: the tell clip's 6 drawings over the 36-tick tell, the crown lifting and the maw opening (the shape
##     first); from gold_from_f (24) the throat glints GOLD (drawn in tell drawings 4-5, and the tell mark): the parry window;
##   * the BITE: 10 active ticks, the crown slams forward over the ground in front of it (its hitbox = the drawn crown);
##   * missed: the crown is buried (stuck, 44 ticks: the punish), then it re-roots (30 ticks); it tries again every 90 ticks;
##   * parried: the maw is knocked open for parry_stagger_f (100) ticks and every blow does x3.
## Drawings: assets/enemies/forest/mawroot/ (tools/r28/f_mawroot_build.py: one PixelLab drawing, rig-baked).

const STUCK_F: int = 44
const SWAY_F: int = 8  ## a held pose trades two drawings every 8 ticks (nothing held over 12)

var _parried_open: bool = false
var bites: int = 0  ## tests
var roots: int = 0  ## tests: root-spike rows raised (Run 45 M)
var _roots: RootSpikes = null
## The PARRY lesson (the brief: the first enemy teaches PARRY with the key cap): the first Mawroot's tells show the opening's drawn PARRY
## key cap over his head (OpeningKeyPrompt, the same caps as the spar's lessons) until he parries one, it dies, or TEACH_TELLS tells passed.
## Once per session (parry_taught); data "teach_parry" false turns it off for a Mawroot.
const TEACH_TELLS: int = 2  ## Run 30 (the lead): the cap shows for the first (held) tell and one more, and goes at the first parry
static var parry_taught: bool = false
var _keys: OpeningKeyPrompt = null
var _keys_layer: CanvasLayer = null
var _tells: int = 0
var dormant: bool = false  ## Run 30 F (ForestLevel's wake): a stump in the ground until the camera has shown it rising
var lesson_hold_f: int = 0
## Run 31 F (W's join, ROUTE.md: rot creatures hunt Ichor): before its first bite it turns to his eye's glow and holds there SNIFF_F ticks
## (F2 FX > R31 MAWROOT SNIFF, ON; OFF = Run 30: the first tell at once).
const SNIFF_ROW: StringName = &"r31_maw_sniff"
const SNIFF_F: int = 16
# R56A begin (lane T's first-meeting hook, ANSWERS 6): while > 0 its FIRST tell waits until the hero is on the floor, facing it and within this many
## px (0 = today: Run 55's engage). Lane T sets it per placed stump (R56Lessons.apply_forest: this var, or the data key "first_meet_wait_px").
var first_meet_wait_px: float = 0.0
const FIRST_MEET_MIN_TELL_F: int = 30  ## the first-met tell is never under 30 ticks (DESIRE_FIGHT fairness; the bite's own tell is 36)


func first_meet_wait() -> float:
	return first_meet_wait_px if first_meet_wait_px > 0.0 else float(data.get("first_meet_wait_px", 0.0))


## True when the first tell may start (always true once a tell has been seen, or with the field at 0).
func first_meet_ready() -> bool:
	var w: float = first_meet_wait()
	if w <= 0.0 or _tells > 0 or hero == null:
		return true
	var faces_me: bool = signi(hero.facing) == signi(int(signf(global_position.x - hero.global_position.x)))
	return hero.is_on_floor() and faces_me and hero_dist() <= w
# R56A end
var sniff_f: int = -1  ## -1 = not yet; counts up while it sniffs; done at SNIFF_F  ## Run 30 F: the first gold tell is held this many ticks (the parry lesson: shown before it is ever needed)


func _setup() -> void:
	speed_px_s = 0.0
	if motes != null:
		motes.color = aura_color


func _think() -> void:
	velocity.x = 0.0
	if hero == null or dormant:
		return
	if _keys != null and hero_dist() > 220.0:  # Run 30: the PARRY cap never follows him away from it
		_unteach()
	face_hero()
	var engage: float = float(data.get("r35_engage_px", data.get("engage_px", 70))) if R35Combat.fair_on() else float(data.get("engage_px", 70))  # Run 35 C (rule C8): it rears before his sword's arc reaches it
	if r45_on and cooldown_f <= 0 and bites >= int(data.get("roots_after_bites", 2)) and hero_dist() > float(data.get("roots_min_px", 70)) and hero_dist() <= float(data.get("roots_max_px", 190)) and absf(hero.global_position.y - global_position.y) < 40.0:
		begin_attack(&"roots")  # Run 45 M (GG 22 Nov: "more challenging, and have effects"): from his second bite on, a hero beyond its reach gets a ROW of root spikes along the floor (RootSpikes)
		return
	# R56A begin (first-meeting hook: with first_meet_wait_px > 0 the first tell's reach is that field and it waits for him grounded and facing it)
	if first_meet_wait() > 0.0 and _tells == 0:
		engage = first_meet_wait()
		if not first_meet_ready():
			if state != &"idle":
				set_state(&"idle")
			return
	# R56A end
	if cooldown_f <= 0 and hero_dist() <= engage and absf(hero.global_position.y - global_position.y) < 40.0:
		if sniff_f < SNIFF_F and F2Tunables.get_b(SNIFF_ROW, true):
			sniff_f = maxi(sniff_f, 0) + 1  # it turns to the light and holds (the idle drawing faces him: face_hero above)
			return
		begin_attack(&"bite")
		return
	if state != &"idle":
		set_state(&"idle")


func _on_tell_start(_id: StringName) -> void:
	velocity.x = 0.0
	if _id == &"roots":
		var spec: Dictionary = data.get("roots", {}) as Dictionary
		_roots = RootSpikes.spawn(get_parent(), global_position, facing, spec, self)
		_roots.warn_f = int(atk.get("tell_f", 36))  # the bar shows through the whole tell; the first spike erupts on the slam
	_tells += 1
	if Kit.has(&"parry") and not _r45_teaches_nothing():  # Run 30: before parry is his, the lesson waits for the gold (_tell_tick)
		_teach()
	if tell_mark != null:
		tell_mark.visible = false  # the shape first: the gold shows only in the window


func _tell_tick(_id: StringName, f: int) -> void:
	velocity.x = 0.0
	var gold_f: int = int(data.get("gold_from_f", 24))
	if tell_mark != null:
		tell_mark.visible = f >= gold_f
	if f == gold_f:
		if not _r45_teaches_nothing() and Kit.unlock(&"parry", global_position):  # Run 30 (GG decision 2): parry is earned on the first gold tell he sees (Run 45: with R45 REAL ATTACKS ON the Forest's Mawroot teaches attack + dodge, its tell is red: the Gold Bloom grants the parry)
			_teach()
		if lesson_hold_f > 0:  # the lesson: the gold held (the tell's clock stopped on its first gold tick)
			lesson_hold_f -= 1
			state_f = f - 1


func _on_interrupted(_id: StringName) -> void:
	if _roots != null and is_instance_valid(_roots) and _roots.age < _roots.warn_f:
		_roots.queue_free()  # a stump staggered in its tell never raises the row
	_roots = null


func _on_attack_start(_id: StringName) -> void:
	if _id == &"roots":
		roots += 1
		R45mFx.play(get_tree(), StringName(String(data.get("smoke_fx", "dirt_smoke"))), global_position + Vector2(float(facing) * 40.0, 2.0), facing)  # the slam: brown dirt smoke and clods (the Snow's stump: a snow puff)
		return
	bites += 1
	if r45_on:
		R45mFx.play(get_tree(), StringName(String(data.get("smoke_fx", "dirt_smoke"))), global_position + Vector2(float(facing) * 52.0, 2.0), facing)
	R29Fx.spawn(get_tree(), &"r29f_maw_bite", global_position + Vector2(float(facing) * 20.0, -14.0), facing)  # Run 29 F: melee/claw-swipe, crimson
	if tell_mark != null:
		tell_mark.visible = true


func _attack_tick(_id: StringName, _f: int) -> void:
	velocity.x = 0.0


func _modify_damage(info: HitInfo) -> int:
	if state == &"stagger" and _parried_open:
		return roundi(float(info.damage) * float(data.get("parried_dmg_mult", 3.0)))
	return info.damage


func _on_parried() -> void:
	parry_taught = true
	_unteach()
	_parried_open = true
	stagger(int(data.get("parry_stagger_f", 100)))


func _end_stagger() -> void:
	_parried_open = false
	super._end_stagger()


## True in the window a parry catches: the throat glints gold.
func gold_now() -> bool:
	return state == &"tell" and state_f >= int(data.get("gold_from_f", 24))


func _animate() -> void:
	if r45_on:  # Run 45 M: the redone clips are picked from the attack data (tell / strike / recover), not the shipped drawing indexes
		super._animate()
		return
	match state:
		&"recover":
			_show(&"stuck" if state_f < STUCK_F else &"reroot")
		&"stagger":
			_show(&"tell" if _parried_open else &"hurt")  # parried: the maw knocked open (the opened drawings, no gold)
		_:
			super._animate()


func _frame_index() -> int:
	match clip:
		&"tell":
			if state == &"tell":
				var tell_f: int = maxi(int(atk.get("tell_f", 36)), min_tell())
				return mini(5, (state_f * 6) / tell_f)
			return 2 + (state_f / SWAY_F) % 2  # the parried maw: the open drawings 2-3 (never the gold 4-5)
		&"attack":
			return mini(4, (state_f * 5) / maxi(int(atk.get("active_f", 10)), 1))
		&"stuck":
			return (state_f / SWAY_F) % 2
		&"reroot":
			return mini(3, ((state_f - STUCK_F) * 4) / maxi(int(atk.get("recover_f", 74)) - STUCK_F, 1))
	return super._frame_index()


## The rim takes the tell's colour only in the gold window (the shape first: rearing, it keeps its own dim rim).
func tell_kind_now() -> StringName:
	if state == &"tell" and not gold_now():
		return &""
	return super.tell_kind_now()



func _teach() -> void:
	if parry_taught or not bool(data.get("teach_parry", true)) or hero == null:
		return
	if _tells > TEACH_TELLS:
		parry_taught = true
		_unteach()
		return
	if _keys == null:
		_keys_layer = CanvasLayer.new()
		_keys_layer.name = "ParryLesson"
		_keys_layer.layer = 50
		add_child(_keys_layer)
		_keys = OpeningKeyPrompt.new()
		_keys.name = "KeyPrompt"
		_keys.avoid = hero
		_keys_layer.add_child(_keys)
	# Run 34 U (R34 SHORT HINTS ON): the cap stands on the floor beside the Mawroot, on the side he is on (OFF: over his head)
	_keys.plant_at = Vector2(global_position.x + signf(hero.global_position.x - global_position.x) * HintTable.plant_px(), global_position.y)
	_keys.show_lesson("parry")


## Run 45 M (GG 22 Nov: "you shouldn't start the forest with a parry"): with F2 R45 REAL ATTACKS ON and data r45m.no_parry_teach this Mawroot grants and teaches no parry (the Gold Bloom does).
func _r45_teaches_nothing() -> bool:
	return r45_on and bool((data.get("r45m", {}) as Dictionary).get("no_parry_teach", false))


func _unteach() -> void:
	if is_instance_valid(_keys_layer):
		_keys_layer.queue_free()
	_keys_layer = null
	_keys = null


func _exit_tree() -> void:
	_unteach()


## The lesson cap is up (tests).
func teaching() -> bool:
	return is_instance_valid(_keys) and _keys.visible
