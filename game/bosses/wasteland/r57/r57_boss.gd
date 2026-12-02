class_name R57Boss
extends Actor
## Run 57 lane W: THE IRON PROCESSION (working name), the Wasteland's new boss behind BOSSES > R57 WASTELAND BOSS (`R57Scope`). The contract is
## docs/goal57/BOSS_DESIGN.md (the hook contract: section 8; numbers: data/bosses/r57_boss.json). A walking siege engine: four legs, a turret, a mortar pod,
## a ram plate. It walks (no physics body: it is not a solid, its body never hurts by touch), takes every blow on its bar (parts too: turret and pod have
## their own health and break), changes phase on its HP lines, kneels at 1 HP for the kill / spare choice (BossChoice) and dies through BossDeath.
## Per-entity hit-stop (Actor): while hitstop_f > 0 its whole tick, its brain included, is frozen.
## The body is drawn by ONE art node (section 8.4): D's R57RigPlayer when its script exists, else W's grey R57Standin. Danger marks are this script's fx layer.

signal fight_started()
signal move_started(id: StringName)
signal phase_changed(phase: int)
signal part_broken(id: StringName)
signal fight_ended(result: StringName)

const DATA_PATH: String = "res://data/bosses/r57_boss.json"
const RIG_SCRIPT: String = "res://game/bosses/wasteland/r57/art/r57_rig_player.gd"
const TERMINAL: Array[StringName] = [&"kill", &"spare", &"done"]
const RED_DIM: Color = WarnedShot.RED_LO
const RED_MID: Color = WarnedShot.RED_MID
const RED_HOT: Color = WarnedShot.RED_HOT  ## crimson-magenta, the shared danger ramp: the brightest thing on screen
const GOLD_MID: Color = Color("ffc934")
const GOLD_HOT: Color = Color("fff08a")
const INK: Color = Color("12081a")

static var _data: Dictionary = {}
static var data_override: Dictionary = {}  ## tests

var arena: Node = null
var hero: Hero = null
var health: Health = Health.new()
var phase: int = 1
var move_id: StringName = &""
var started: bool = false
var result: StringName = &""
var floor_y: float = 296.0
var trench: Vector2 = Vector2(232.0, 1512.0)
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var art: Node2D = null
var fx: Node2D = Node2D.new()
var hull_box: Hurtbox = Hurtbox.new()
var turret_box: Hurtbox = Hurtbox.new()
var pod_box: Hurtbox = Hurtbox.new()
var parts: Dictionary = {}  ## &"turret" / &"pod" -> {"hp": int, "max": int, "broken": bool, "taken": int}
var hits_log: Array[Dictionary] = []  ## one row per hit ON THE HERO: {tick, move, mark, marked}
var move_log: Array[Dictionary] = []  ## {id, start, tell_f, phase}
var hits_taken: int = 0  ## blows the hero landed on it
var parries: int = 0
var pose_id: StringName = &"stand"
var pose_t: int = 0
var gap_f: int = 60
var move_t: int = 0
var hold_f: int = 0
var kneel_f: int = 0
var since_hero_hit: int = 999  ## F12: ticks since it last hurt him
var _marks: Array[Dictionary] = []  ## this tick's drawn warnings and live dangers (danger_marks())
var _marked: Array[Hurtbox] = []
var _death: BossDeath = null
var _kill_freeze: int = 0
var _kill_over: bool = false
var _last_move: StringName = &""
var hull_body: CollisionShape2D = null
var roof_f: int = 0  ## ticks he has stood on its roof (it bucks him off: no perch on the beast)
var only_moves: Array[StringName] = []  ## probes and tests: the brain picks only these (empty = all)
var _repeat: int = 0
# R63H begin
## Run 63 H (B3, docs/goal63/MOMENTS_procession.md s. 3 + 3v2; BOSSES > R63 WAR + HALL BOSS): P1's three armour plates (only a PERFECT parry breaks
## one; a plain blow chips x0.35 down to the next plate's line), a gold beat every second P1 move, the turret's lead shot at a camper, two big rings.
signal plate_broken(n: int)
static var _r63_data: Dictionary = {}
var r63_plates: int = 0  ## plates broken (0..3)
var _r63_since_gold: int = 0  ## P1 moves since the last gold one (the bolt or the ram)
var _r63_far_f: int = 0  ## consecutive ticks he has stood beyond far_px of the hull
var _r63_away_f: int = 0  ## +1 a tick beyond away_px, -3 inside (a camper who comes and goes still fills it)
var _r63_lead_shot: Projectile = null
# R63H end
# R64H begin
## Run 64 H, P5 (GG 2 Dec 07:56 "all the bosses need contact damage like a terraria boss"; 09:0x "a constant active hitbox"; BOSSES > R64 CONTACT through
## R64Contact.on()): the BODY hurts on touch in EVERY live state (idle, walk, every tell / strike / recovery, plates breaking, the kneel, the shed, the
## plea) through lane B's shared rule (1 + a push + 60 ticks of grace to everything). The body = the hull (solid: its box grown 3 px so pressing on it
## counts) + the legs as DRAWN (R64HBody: the far-leg sprite's opaque columns; the belly between the legs is not body). It runs from _physics_process
## every frame, hit-stop or not. Not body: dormant (the entrance), kill (the death playing), spare, done (the wreck that stays).
var r64_contact: R64Contact = R64Contact.new(&"iron_procession")
var r64_touch_f: int = -1  ## Engine physics frame of the last touch that cost HP (the stage labels that hurt "contact")
var _r64_touching: bool = false
# R64H end


static func data() -> Dictionary:
	if not data_override.is_empty():
		return data_override
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		_data = v as Dictionary if v is Dictionary else {}
	# R63H begin
	if R63Scope.boss_wh() and _data.has("r63"):
		if _r63_data.is_empty():
			_r63_data = R63BossData.merged(_data, _data["r63"] as Dictionary)
		return _r63_data  # Run 63 H (B3): the row's numbers ("r63": faster P2 / P3, the lead shot, the big rings, the plates) over Run 62's
	# R63H end
	return _data


static func move_data(id: StringName) -> Dictionary:
	return (data().get("moves", {}) as Dictionary).get(String(id), {}) as Dictionary


static func reset_for_test() -> void:
	_data = {}
	# R63H begin
	_r63_data = {}
	# R63H end
	data_override = {}


# ------------------------------------------------------------------ setup
func _ready() -> void:
	add_to_group(&"bosses")
	add_to_group(&"r57_boss")
	collision_layer = 0  # on (L_ENEMY) while the fight is live: the hull is solid to him (he never stands inside its drawn pixels); its own mask is empty
	collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new()
	cs.name = "HullBody"
	var sh: RectangleShape2D = RectangleShape2D.new()
	sh.size = Vector2(148.0, 50.0)
	cs.shape = sh
	cs.position = Vector2(0.0, -93.0)
	add_child(cs)
	hull_body = cs
	set_state(&"dormant")
	rng.seed = int(data().get("seed", 57))
	health.name = "Health"
	health.max_hp = int(data().get("max_hp", 260))
	# R64H begin
	if R64Contact.on():
		health.max_hp = maxi(1, roundi(float(health.max_hp) * r64_hp_mult()))  # the body's cost paid by the bar (the brief: HP comes down to keep the band)
	# R64H end
	health.floor_hp = int(data().get("plea_hp", 1))
	add_child(health)
	health.hp = health.max_hp
	_reset_parts()
	_build_art()
	fx.name = "Fx"
	fx.top_level = true
	fx.z_as_relative = false
	fx.z_index = 6
	fx.draw.connect(_draw_fx)
	add_child(fx)
	for pair: Array in [[hull_box, "HullBox", _on_hit_hull], [turret_box, "TurretBox", _on_hit_turret], [pod_box, "PodBox", _on_hit_pod]]:
		var hb: Hurtbox = pair[0] as Hurtbox
		hb.name = String(pair[1])
		hb.team = &"enemy"
		hb.actor = self
		hb.on_hit = pair[2] as Callable
		hb.enabled = false
		add_child(hb)
	_place_boxes()
	Events.hero_hurt.connect(_on_hero_hurt)
	Events.parried.connect(_on_parried_evt)


func _build_art() -> void:
	var scr: GDScript = null
	if ResourceLoader.exists(RIG_SCRIPT):
		scr = load(RIG_SCRIPT) as GDScript
	if scr != null:
		art = scr.new() as Node2D
	if art == null:
		art = R57Standin.new()
	art.name = "Art"
	add_child(art)


func _reset_parts() -> void:
	parts.clear()
	for k: String in (data().get("parts", {}) as Dictionary).keys():
		var hp: int = int(((data()["parts"] as Dictionary)[k] as Dictionary).get("hp", 36))
		parts[StringName(k)] = {"hp": hp, "max": hp, "broken": false, "taken": 0}


func setup(a: Node, h: Hero) -> void:
	arena = a
	hero = h
	if a != null:
		var fy: Variant = a.get(&"floor_y")
		if fy != null:
			floor_y = float(fy)
		var tr: Variant = a.get(&"trench")
		if tr is Vector2:
			trench = tr as Vector2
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
	for hb: Hurtbox in [hull_box, turret_box, pod_box]:
		hb.enabled = true
	_place_boxes()
	art.call(&"set_glow", &"eye", &"amber")
	# R63H begin
	if R63Scope.boss_wh():
		R63Tips.request(&"procession_parry")  # K's tip line at the fight's start: PARRY BREAKS ITS ARMOUR (B3: only P1's plates, only by a perfect parry)
	# R63H end
	fight_started.emit()


## The arena's re-entry after the fight (the road out): it stands (or lies) as the fight left it.
func set_done(res: StringName) -> void:
	result = res
	started = true
	set_state(&"done")
	for hb: Hurtbox in [hull_box, turret_box, pod_box]:
		hb.enabled = false
	_pose(&"wreck" if res == &"killed" else &"plea")
	if res == &"killed":
		pose_t = 999  # a re-entry shows the collapse's last drawing (the burnt wreck that stays)
	art.call(&"set_dim", 0.5 if res == &"killed" else 0.4)
	art.call(&"set_glow", &"eye", &"off" if res == &"killed" else &"amber")


# ------------------------------------------------------------------ the hook contract's readers (section 8)
func drawn_pose() -> StringName:
	if art != null and art.has_method(&"drawn_pose"):
		return StringName(str(art.call(&"drawn_pose")))
	return pose_id


func danger_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _marks:
		out.append(m.duplicate())
	_see_shots()
	var now: int = Engine.get_physics_frames()
	for id: Variant in _shot_seen.keys():
		var e: Dictionary = _shot_seen[id] as Dictionary
		if now - int(e["f"]) <= 2:
			out.append((e["mark"] as Dictionary).duplicate())
	return out


## Every shot of this boss as a mark at its exact position (`_pos` for a pooled Projectile), refreshed each time it is seen alive; a shot stays listed one
## physics frame past its last sight, so the tick it hits him (and despawns) still shows it (claim c: the lead's 01:44 finding on the bolt).
var _shot_seen: Dictionary = {}


func _see_shots() -> void:
	var now: int = Engine.get_physics_frames()
	for s: Node2D in _live_shots():
		var v: Vector2 = s.get(&"vel") as Vector2 if s.get(&"vel") is Vector2 else Vector2.ZERO
		if v.length() < 0.5 and s.has_meta(&"r57_vel"):
			v = s.get_meta(&"r57_vel") as Vector2  # its launch velocity (a pooled shot read between its moves)
		var at: Vector2 = s.get(&"_pos") as Vector2 if s.get(&"_pos") is Vector2 else s.global_position
		var warn: bool = (s.has_method(&"is_warning") and bool(s.call(&"is_warning"))) or int(s.get(&"damage")) <= 0  # a harmless shell (the mortar's) is a drawn cue, never a live danger
		var gold: bool = s.get(&"kind") == &"gold"
		var shp: StringName = StringName(str(s.get_meta(&"r57_shape", &"shot")))
		# the mark covers the shot's path from its last tick to five ahead (the hero's hurt is read after the shot has despawned and his knockback has carried him
		# on along its path: the lead's 02:35 finding, three bolt hits whose 12 px hurt rect had left the shot's own box)
		var path: Rect2 = Rect2(at - v, Vector2.ZERO).expand(at + v * 5.0).grow(10.0)  # ahead 5 ticks: the hurt is read after his knockback carried him on along the shot's path
		_shot_seen[s.get_instance_id()] = {"f": now, "mark": {"rect": path, "kind": &"gold" if gold else &"red", "stage": &"warn" if warn else &"live", "shape": shp}}
	for id: Variant in _shot_seen.keys():
		if now - int((_shot_seen[id] as Dictionary)["f"]) > 2:
			_shot_seen.erase(id)


func part_hp(id: StringName) -> int:
	return int((parts.get(id, {}) as Dictionary).get("hp", 0))


func broken_parts() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in parts.keys():
		if bool((parts[k] as Dictionary).get("broken", false)):
			out.append(k as StringName)
	if phase >= 3:
		out.append(&"armour")
	return out


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


func is_over() -> bool:
	return state in TERMINAL


# ------------------------------------------------------------------ the tick (Actor: skipped whole while hit-stopped)
## The first move's first tick cost a 112-188 ms frame in the walk although every step of this script ran under 8 ms: a first DRAW (a glow material, a
## polygon variant) compiling on the GPU. The first four ticks draw every glow state and one tiny polygon and rect under the floor line, then put them back.
var _warm_t: int = 0


func _warm_draws() -> void:
	if _warm_t >= 4:  # four ticks (red, gold, amber, off + the eye restored); a fifth turned the eye OFF for good when the fight had begun on tick 1 (D's retry film 05:15)
		return
	_warm_t += 1
	# R58B begin: item 1e: the glows no longer cycle red / gold / amber on screen for the first ticks of every fight and retry (every glow is a region
	# of a sheet the rig player already drew once at its _ready: nothing new to compile); only the eye is set, on the first tick, as the fight stands
	if _warm_t == 1:
		art.call(&"set_glow", &"eye", &"amber" if started else &"off")
	if true:
		return
	# R58B end
	var kinds: Array[StringName] = [&"red", &"gold", &"amber", &"off"]
	var k: StringName = kinds[mini(_warm_t - 1, 3)]
	for id: StringName in [&"plate", &"barrel", &"vents", &"eye"]:
		if not (k == &"gold" and id in [&"vents", &"eye"]) and not (k == &"amber" and id in [&"plate", &"barrel"]):
			art.call(&"set_glow", id, k)
	if _warm_t == 4:
		art.call(&"set_glow", &"eye", &"amber" if started else &"off")


func _tick() -> void:
	_find_hero()
	_warm_draws()
	# R63H begin
	if started and phase == 1 and state not in [&"dormant", &"kill", &"spare", &"done"]:
		_r63_p1_f += 1  # P1's clock: the armour's chip multiplier ramps with it (a player who never parries still gets through)
	# R63H end
	state_f += 1
	since_hero_hit += 1
	_marks.clear()
	belly_f = belly_f + 1 if (started and hero_under_belly()) else 0
	perch_f = perch_f + 1 if (started and hero_on_plank()) else 0
	match state:
		&"dormant":
			_pose(&"stand")
		&"idle":
			_tick_idle()
		&"move":
			move_t += 1
			if int(mv.get("tail", -1)) >= 0:
				# the tail (the lead's 03:45 finding: 3 hits labelled "idle", 1 with no live mark: a hurt read one or two ticks after a move's last live tick):
				# the move keeps its id and redraws its last live marks for TAIL_F ticks, then ends
				mv["tail"] = int(mv["tail"]) + 1
				for m: Dictionary in _last_live:
					_marks.append(m.duplicate())
				if int(mv["tail"]) >= TAIL_F:
					_end_move()
			else:
				var us1: int = Time.get_ticks_usec()
				var over: bool = _tick_move(move_t)
				_perf_note("tick_move %s t%d" % [String(move_id), move_t], us1)
				_remember_live()
				if over and state == &"move":
					mv["tail"] = 0
					var any_live: bool = false
					for m0: Dictionary in _marks:
						any_live = any_live or m0["stage"] == &"live"
					if not any_live:
						for m: Dictionary in _last_live:
							_marks.append(m.duplicate())  # the over tick redraws them too: the tail covers it and the next TAIL_F ticks
		&"kneel":
			_tick_kneel()
		&"shed":
			_tick_shed()
		&"plea":
			_tick_plea()
		&"kill":
			_tick_kill()
		&"spare":
			_tick_spare()
		&"done":
			pass
	_place_boxes()
	_keep_hero_out()
	_see_shots()
	var us2: int = Time.get_ticks_usec()
	art.call(&"set_pose", pose_id, pose_t)
	_perf_note("art set_pose %s" % String(pose_id), us2)
	art.call(&"set_facing", facing)
	pose_t += 1
	fx.queue_redraw()


func _pose(p: StringName) -> void:
	if p != pose_id:
		pose_id = p
		pose_t = 0


# R64H begin
## The row's HP: lane B's block (data/bosses/r64_contact.json "iron_procession" hp_mult) x this boss's own "r64_hp_mult" (H's reading knob).
static func r64_hp_mult() -> float:
	return float(R64Contact.cfg(&"iron_procession").get("hp_mult", 1.0)) * float(data().get("r64_hp_mult", 1.0))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	r64_contact_tick()  # every frame, hit-stop or not (Actor skips _tick while hit-stopped: the body must not)


## Is the body live this frame (every state of the fight but the entrance, the death, the spare and the wreck).
func r64_body_live() -> bool:
	return started and state not in [&"dormant", &"kill", &"spare", &"done"]


## The body this frame (world rects): the hull's solid box grown 3 px (he can press on it, never enter it) + the drawn legs.
func r64_body_parts() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not r64_body_live():
		return out
	out.append(hull_rect_world().grow(3.0))
	var back: Node = art.get_node_or_null("Back") if art != null else null
	if back != null:
		var clip: Rect2 = lrect(-110.0, -66.0, 220.0, 66.0)  # under the hull to the floor (the far-leg sprite holds every leg)
		out.append_array(R64HBody.parts(back, clip))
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


## Walk to its range band (120-220 px from him), facing him; a move starts when the gap has run out.
func _tick_idle() -> void:
	_face_hero()
	var spd: float = _walk_speed()
	var moved: bool = false
	if hero != null:
		var rg: Array = data().get("range_px", [120, 220]) as Array
		var dx: float = hero.global_position.x - global_position.x
		var dist: float = absf(dx)
		var want: float = 0.0
		if dist > float(rg[1]):
			want = signf(dx) * minf(spd, dist - float(rg[1]))
		elif dist < float(rg[0]):
			want = -signf(dx) * minf(spd * 0.75, float(rg[0]) - dist)
		if absf(want) > 0.01:
			var nx: float = _clamp_x(global_position.x + want)
			var body: Rect2 = hero_body()
			var next_hull: Rect2 = hull_rect_world()
			next_hull.position.x += nx - global_position.x
			if not next_hull.intersects(body):
				moved = absf(nx - global_position.x) > 0.01
				global_position.x = nx
	_pose(&"walk" if moved else &"stand")
	gap_f -= 1
	if _repos != &"":
		_tick_reposition()
		return
	# R63H begin
	if R63Scope.boss_wh():
		_r63_far_tick()
		if gap_f <= 0 and since_hero_hit >= 45 and _live_shots().is_empty() and _r63_lead_due():
			_begin_move(&"lead_shot")  # no camping: the turret leads a hero who keeps beyond its reach (it skips the 500 px gate below)
			return
	# R63H end
	if gap_f <= 0 and since_hero_hit >= 45 and _live_shots().is_empty() and dist_to_hero() <= 500.0:
		var id: StringName = _pick_move()
		if id != &"":
			_begin_move(id)


var _repos: StringName = &""
var _repos_f: int = 0


## The ram's back-off, in the idle (no mark, no move yet): <= back_px at back_speed, <= back_max_f ticks; then the ram if he is >= want_px in front, else another move.
func _tick_reposition() -> void:
	var d: Dictionary = move_data(&"ram")
	_repos_f += 1
	if _ram_can():
		var id: StringName = _repos
		_repos = &""
		_begin_move(id)
		return
	var nx: float = trench_x(global_position.x - float(facing) * float(d.get("back_speed", 2.2)), 110.0)
	if _repos_f > int(d.get("back_max_f", 60)) or absf(nx - global_position.x) < 0.01:
		_repos = &""
		var old: Array[StringName] = only_moves.duplicate()
		_last_move = &"ram"
		_repeat = 1
		var id2: StringName = _pick_move()
		only_moves = old
		if id2 != &"" and id2 not in [&"ram", &"charge_stomp"]:
			_begin_move(id2)
		else:
			gap_f = 20
		return
	global_position.x = nx
	_pose(&"walk")
	pose_t = -_repos_f * 2


func _walk_speed() -> float:
	var ws: Array = data().get("walk_px_tick", [1.2, 1.6, 3.0]) as Array
	return minf(7.5, float(ws[clampi(phase - 1, 0, ws.size() - 1)]))


func _clamp_x(x: float) -> float:
	return clampf(x, trench.x + 96.0, trench.y - 96.0)


# ------------------------------------------------------------------ moves (section 4; the brain picks, each move is tick-counted)
## The moves this phase can use now (its phase list, its owner part standing).
func available_moves() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: String in (data().get("moves", {}) as Dictionary).keys():
		var d: Dictionary = move_data(StringName(k))
		var in_phase: bool = false
		for ph: Variant in (d.get("phases", []) as Array):
			in_phase = in_phase or int(ph) == phase  # JSON numbers are floats
		if not in_phase:
			continue
		var own: StringName = StringName(String(d.get("owner", "hull")))
		if parts.has(own) and bool((parts[own] as Dictionary).get("broken", false)):
			continue
		if not has_method(StringName("_mv_" + k)):
			continue  # a move whose code is not built yet
		if not only_moves.is_empty() and not only_moves.has(StringName(k)):
			continue
		# R63H begin
		if k == "lead_shot":
			continue  # never drawn by weight: only the camper rule in _tick_idle starts it
		# R63H end
		out.append(StringName(k))
	return out


## The move choice (BOSS_DESIGN section 10): R49Utility, the ported utility scorer (boscocp/game-ai-kit, Apache-2.0, already in the repo), over this phase's moves:
## its moveset floor check refuses a move whose tell is under 30; two vetoes per move ("fresh": never twice in a row in P1, never a third time: F7; "can": the move's
## own precondition: the ram's range, the sweep's dip, the bolt's range); the weights carry the brain's inputs (belly ticks, perch / roof ticks); a seeded weighted draw.
func _pick_move() -> StringName:
	var ids: Array[StringName] = available_moves()
	if ids.is_empty():
		return &""
	var table: Dictionary = {}
	for id: StringName in ids:
		table[String(id)] = {"tell": [int(move_data(id).get("tell_f", 30))]}
	var refused: Array[StringName] = R49Utility.refused_moves(table, {"tell_first": 30, "tell_learned": 30})
	var perch_n: int = int(move_data(&"belly_drop").get("perch_f", 120))
	var actions: Array[R49Utility.Action] = []
	var percepts: Array[Dictionary] = []
	var names: Array[StringName] = []
	for id: StringName in ids:
		if refused.has(id):
			continue
		var a: R49Utility.Action = R49Utility.Action.new()
		a.name = String(id)
		var w: float = float(move_data(id).get("weight", 1))
		if id == &"belly_drop":
			w = w * 6.0 if belly_f >= perch_n else (w if hero_under_belly() else w * 0.25)
		if (perch_f >= perch_n * 2 or roof_f > 0) and id in [&"sweep", &"mortar", &"vent_burst", &"vent_fan", &"bolt"]:
			w *= 3.0  # no perch it cannot reach: the moves that reach the planks come
		a.weight = w
		a.considerations.append(R49Utility.step("fresh"))
		a.considerations.append(R49Utility.step("can"))
		var can: float = 1.0
		if (id == &"ram" or id == &"charge_stomp") and not (_ram_can() or _ram_can_back()):
			can = 0.0
		if id == &"sweep" and hero_under_belly():
			can = 0.0  # it cannot dip there: the belly is the near answer
		# R58B begin: the back sweep only while he stands in its lane under the belly (never at empty floor)
		if id == &"leg_sweep" and String(move_data(id).get("dir", "")) == "under" and not _r58b_in_sweep_lane():
			can = 0.0
		# R58B end
		if id == &"bolt" and dist_to_hero() < float(move_data(&"bolt").get("min_range_px", 120)) and absf(trench_x(global_position.x - float(facing) * 200.0, 110.0) - global_position.x) < 100.0:
			can = 0.0  # too close and no room to hop back
		var fresh: float = 0.0 if (id == _last_move and (phase == 1 or _repeat >= 1)) else 1.0
		actions.append(a)
		percepts.append({"fresh": fresh, "can": can})
		names.append(id)
	if actions.is_empty():
		return &""
	# R63H begin
	if R63Scope.boss_wh() and phase == 1 and _r63_since_gold >= int(data().get("r63_gold_every", 1)):
		var order: Array[StringName] = [&"bolt", &"ram"]
		if dist_to_hero() < float(move_data(&"bolt").get("min_range_px", 120)):
			order = [&"ram", &"bolt"]
		for g: StringName in order:  # every second P1 move is a gold one: the plates break only by parrying (the bolt far, the ram through its back-hop near)
			var gk: int = names.find(g)
			if gk >= 0 and float(percepts[gk]["can"]) > 0.0:
				return g
	# R63H end
	for force: StringName in [&"ram", &"bolt"]:
		var after: int = 3 if force == &"ram" else 4
		var k: int = names.find(force)
		if k >= 0 and phase <= 2 and int(_phase_uses.get(force, 0)) == 0 and _phase_moves >= after and float(percepts[k]["can"]) > 0.0:
			return force  # a gold beat in every phase he plays (GG: "more parriable at times")
	var ch: R49Utility.Choice = R49Utility.choose(actions, percepts)
	var i: int = R49Utility.pick_weighted(ch, rng)
	return names[i] if i >= 0 else &""


const TAIL_F: int = 2
var _last_live: Array[Dictionary] = []  ## the live marks of the last tick that had any (the tail redraws them)


func _remember_live() -> void:
	var live: Array[Dictionary] = []
	for m: Dictionary in _marks:
		if m["stage"] == &"live":
			live.append(m)
	if not live.is_empty():
		_last_live = live


var _phase_moves: int = 0
var _phase_uses: Dictionary = {}


func _begin_move(id: StringName) -> void:
	_last_live = []
	_phase_moves += 1
	_phase_uses[id] = int(_phase_uses.get(id, 0)) + 1
	set_state(&"move")
	move_id = id
	move_t = 0
	mv = {}
	_parried_now = false
	_marked.clear()
	_repeat = _repeat + 1 if id == _last_move else 0
	_last_move = id
	# R63H begin
	_r63_since_gold = 0 if id in [&"bolt", &"ram", &"charge_stomp"] else _r63_since_gold + 1
	if id == &"lead_shot":
		_r63_far_f = 0
		_r63_away_f = 0
	# R63H end
	var d: Dictionary = move_data(id)
	move_log.append({"id": id, "start": tick, "tell_f": int(d.get("tell_f", 30)), "phase": phase})
	var us0: int = Time.get_ticks_usec()
	move_started.emit(id)
	Events.boss_move_started.emit(self, id)
	_perf_note("move_started " + String(id), us0)


func _end_move() -> void:
	var rec: int = int(move_data(move_id).get("recover_f", 30))
	set_state(&"idle")
	move_id = &""
	var gs: Array = data().get("gap_f", [64, 52, 44]) as Array
	gap_f = int(gs[clampi(phase - 1, 0, gs.size() - 1)]) + rec
	mv = {}
	for k: StringName in [&"plate", &"vents", &"barrel"]:
		art.call(&"set_glow", k, &"off")
	art.call(&"set_blade", false)
	art.call(&"tilt_pod", 0)
	if _shed_pending:
		_begin_shed()


## One tick of the running move: true when it is over (recovery included).
func _tick_move(t: int) -> bool:
	var fn: StringName = StringName("_mv_" + String(move_id))
	if has_method(fn):
		return bool(call(fn, t))
	return true


## A live hurt rect: it is drawn as a mark this tick (claim c) and hurts him through the shared rule.
func _hurt(rect: Rect2, shape: StringName, gold: bool = false, dmg: int = 1, body: bool = false) -> bool:
	_marks.append({"rect": rect, "kind": &"gold" if gold else &"red", "stage": &"live", "shape": shape, "body": body})  # body: the drawn striking part IS the danger (no fx box over it)
	if hero == null:
		return false
	var kx: Vector2 = Vector2(160.0 if hero.global_position.x >= rect.get_center().x else -160.0, -120.0)
	_hurting = shape
	var landed: bool = ForestHazards.hit_hero(get_tree(), rect, self, dmg, rect.get_center(), kx, _marked, gold, null)
	_hurting = &""  # a melee gold blow passes no shot: its parry comes back through Events.parried
	if landed and not _parried_now:
		since_hero_hit = 0
		_log_hit(shape)
	return landed


## One row per hit on the hero: `marked` = a LIVE drawn mark of this tick (rect grown 2 px, or its polygon) covers his hurt rect (the stage computes the same: a cross-check).
func _log_hit(shape: StringName) -> void:
	if not hits_log.is_empty() and int(hits_log.back()["tick"]) == tick:
		return
	hits_log.append({"tick": tick, "move": move_id, "mark": shape, "marked": _marked_now()})


func _marked_now() -> bool:
	if hero == null:
		return false
	var hr: Rect2 = Rect2()
	var found: bool = false
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and hb.actor == hero:
			hr = hb.global_rect()
			found = true
			break
	if not found:
		hr = Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))
	var hp: PackedVector2Array = PackedVector2Array([hr.position, Vector2(hr.end.x, hr.position.y), hr.end, Vector2(hr.position.x, hr.end.y)])
	for m: Dictionary in danger_marks():
		if m["stage"] != &"live":
			continue
		if m.has("poly"):
			if not Geometry2D.intersect_polygons(m["poly"] as PackedVector2Array, hp).is_empty():
				return true
		elif (m["rect"] as Rect2).grow(2.0).intersects(hr):
			return true
	return false


## A hit on him this boss did not deal through _hurt (its shells hit in WarnedShot's own tick): logged here, marked from what is drawn.
func _on_hero_hurt(_p: Vector2, _d: int) -> void:
	if started and state not in [&"dormant", &"kill", &"spare", &"done"]:
		since_hero_hit = 0
		# R64H begin
		if _r64_touching:
			if hits_log.is_empty() or int(hits_log.back()["tick"]) != tick:
				hits_log.append({"tick": tick, "move": &"contact", "mark": &"contact", "marked": true})  # the drawn body IS the mark (its crimson rim)
			return
		# R64H end
		_log_hit(_hurting if _hurting != &"" else &"shot")


## The hero's parry of a gold blow of this boss (the ram's end) arrives here (melee gold passes no shot to ForestHazards.hit_hero).
func _on_parried_evt(_victim: Node, hit: HitInfo, _perfect: bool) -> void:
	# R63H begin
	if R63Scope.boss_wh() and phase == 1 and _perfect and hit != null and (hit.attacker == self or (_bolt != null and hit.projectile == _bolt)):
		_r63_break_plate()  # only a PERFECT parry breaks a plate (the critic's P3: a late one blocks; spamming F never pays)
	# R63H end
	if hit != null and _bolt != null and hit.projectile == _bolt:
		parries += 1
		_bolt_home()
		return
	if hit != null and hit.attacker == self:
		_parried_now = true
		parries += 1


func _warn(rect: Rect2, shape: StringName, gold: bool = false) -> void:
	_marks.append({"rect": rect, "kind": &"gold" if gold else &"red", "stage": &"warn", "shape": shape})


var _parried_now: bool = false
var _hurting: StringName = &""  ## the shape of the live rect being tested right now (a hurt that lands inside it is logged with it)


## The hero's parry of a gold blow (the ram's plate) lands here (ForestHazards.hit_hero passes this boss as the "shot").
func on_parried(_by: Node) -> void:
	if not _parried_now:
		_parried_now = true
		parries += 1


# ------------------------------------------------------------------ geometry helpers (local px facing right -> world)
var mv: Dictionary = {}  ## the running move's own numbers (fixed at its lock ticks)
var shots: Array[Node2D] = []  ## this boss's live shots (WarnedShot / Projectile): no tell starts while one lives
var belly_f: int = 0  ## ticks he has stood under the belly (the brain's perch input)
var perch_f: int = 0  ## ticks he has stood on a tower plank


func wx(lx: float) -> float:
	return global_position.x + lx * float(facing)


func lrect(x0: float, y0: float, w: float, h: float) -> Rect2:
	var a: float = wx(x0)
	var b: float = wx(x0 + w)
	return Rect2(Vector2(minf(a, b), global_position.y + y0), Vector2(absf(b - a), h))


func trench_x(x: float, pad: float = 96.0) -> float:
	return clampf(x, trench.x + pad, trench.y - pad)


## The walk line under x: a pile's top where a pile stands, a wreck's top where a broken part lies (the moonshot), the floor elsewhere (the shells and the
## rings land on it: no perch it cannot reach).
func surface_y(x: float) -> float:
	var y: float = floor_y
	if arena != null and arena.get(&"piles") is Array:
		for p: Variant in (arena.get(&"piles") as Array):
			var pile: EyePile = p as EyePile
			if pile != null and x >= pile.x0 and x <= pile.x1:
				y = minf(y, pile.top_y())
	if arena != null and arena.get(&"wrecks") is Array:
		for w: Variant in (arena.get(&"wrecks") as Array):
			var body: StaticBody2D = (w as Dictionary).get("body") as StaticBody2D
			if body != null and is_instance_valid(body) and body.get_child_count() > 0:
				var cs: CollisionShape2D = body.get_child(0) as CollisionShape2D
				var half: Vector2 = (cs.shape as RectangleShape2D).size * 0.5
				if absf(x - cs.global_position.x) <= half.x:
					y = minf(y, cs.global_position.y - half.y)
	return y


func hero_x() -> float:
	return hero.global_position.x if hero != null else global_position.x + 160.0 * float(facing)


func hero_torso() -> Vector2:
	return hero.global_position + Vector2(0.0, -24.0) if hero != null else Vector2(hero_x(), floor_y - 24.0)


func dist_to_hero() -> float:
	return absf(hero_x() - global_position.x)


## His solid body (hero.tscn's 12 x 46 shape): what the hull keeps out and what the overlap rule reads.
func hero_body() -> Rect2:
	return Rect2(hero.global_position + Vector2(-6.0, -46.0), Vector2(12.0, 46.0))


func hero_under_belly() -> bool:
	return hero != null and absf(hero.global_position.x - global_position.x) < 60.0 and hero.global_position.y > floor_y - 20.0


func hero_on_plank() -> bool:
	return hero != null and hero.is_on_floor() and hero.global_position.y < floor_y - 60.0


func _live_shots() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for s: Node2D in shots:
		if s == null or not is_instance_valid(s) or s.is_queued_for_deletion():
			continue
		if s is Projectile and (not (s as Projectile).active or (s as Projectile).team != &"enemy"):
			continue  # a pooled shot that has despawned (or was parried: it is his now)
		out.append(s)
	shots = out
	return out


func _sound(id: StringName) -> void:
	var sid: StringName = StringName(String(move_data(id).get("sound", "")))
	if sid != &"" and is_inside_tree():
		var us0: int = Time.get_ticks_usec()
		SoundCues.play_id(get_tree(), sid, -4.0)  # an event of data/sfx_map.json (its files, pitch and limits); the mute holds
		_perf_note("sound " + String(sid), us0)


## A step of this boss's tick that took over 8 ms is printed once with what it was (the arena's worst-frame hunt; the walk's stdout keeps it).
func _perf_note(what: String, us0: int) -> void:
	var ms: float = float(Time.get_ticks_usec() - us0) / 1000.0
	if ms > 8.0:
		print("R57 SLOW %.1f ms %s (tick %d, move %s)" % [ms, what, tick, String(move_id)])


## The art's clock for a pose whose wind-up is stretched over a tell: `wind` art ticks spread over `tell` move ticks (each drawing <= 12 ticks), then real ticks.
func _stretch(t: int, tell: int, wind: int) -> int:
	if t < tell:
		return t * wind / maxi(1, tell)
	return wind + (t - tell)


func _ground_wave(x0: float, dir: float, t: int, speed: float, reach: float, h: float, shape: StringName) -> bool:
	## A low shock wave from x0 running `dir` (+1 / -1): its front at x0 + dir * speed * t; it dies at a pile (and drops the pile one state) or at its reach.
	var run: float = minf(speed * float(t), reach)
	var fx: float = x0 + dir * run
	for p: EyePile in _piles():
		if (dir > 0.0 and x0 < p.x0 and fx >= p.x0) or (dir < 0.0 and x0 > p.x1 and fx <= p.x1):
			if not mv.has("pile_hit_%s_%d" % [p.pile_id, int(dir)]):
				mv["pile_hit_%s_%d" % [p.pile_id, int(dir)]] = true
				p.set_state(p.state + 1)
			return false
	if run >= reach:
		return false
	var back: float = minf(16.0, run)  # the wave's body trails at most 16 px behind its front and never back inside the feet span it starts from
	if back < 1.0:
		return true
	var r: Rect2 = Rect2(Vector2(fx if dir < 0.0 else fx - back, floor_y - h), Vector2(back, h))
	_hurt(r, shape)
	return true


func _piles() -> Array[EyePile]:
	var out: Array[EyePile] = []
	if arena != null and arena.get(&"piles") is Array:
		for p: Variant in (arena.get(&"piles") as Array):
			if p is EyePile:
				out.append(p as EyePile)
	return out


# ------------------------------------------------------------------ STOMP (hull; every phase): the near front foot rises, slams, two waves run out
func _mv_stomp(t: int) -> bool:
	return _stomp_tick(t, int(move_data(&"stomp").get("tell_f", 46)))


func _stomp_tick(t: int, tell: int) -> bool:
	var d: Dictionary = move_data(&"stomp")
	if t == 1:
		_sound(&"stomp")
	if t == int(d.get("lock_f", 8)) or not mv.has("foot"):
		mv["foot"] = wx(37.0)
		mv["feet"] = [minf(wx(-54.0), wx(37.0)) - 15.0, maxf(wx(-54.0), wx(37.0)) + 15.0]
	_pose(&"stomp")
	pose_t = _stretch(t, tell, 24)
	var foot: float = float(mv["foot"])
	var feet: Array = mv["feet"] as Array
	var reach: float = float(d.get("wave_px", 160))
	var h: float = float(d.get("wave_h", 14))
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_warn(Rect2(foot - 15.0, floor_y - 9.0, 30.0, 9.0), &"foot")
			_warn(Rect2(float(feet[0]) - reach, floor_y - 2.0, reach, 2.0), &"foot")
			_warn(Rect2(float(feet[1]), floor_y - 2.0, reach, 2.0), &"foot")
		return false
	var k: int = t - tell
	if k == 0:
		Events.camera_shake.emit(2, 6)
	if k < 4:
		_hurt(Rect2(foot - 15.0, floor_y - 12.0, 30.0, 12.0), &"foot", false, 1, true)
	var sp: float = float(d.get("wave_speed", 4.0))
	var a: bool = _ground_wave(float(feet[0]), -1.0, k, sp, reach, h, &"foot")
	var b: bool = _ground_wave(float(feet[1]), 1.0, k, sp, reach, h, &"foot")
	return not a and not b and k >= 4


# ------------------------------------------------------------------ BELLY DROP (hull; every phase): the squat; the hull slams onto whoever is under it; 40 ticks stuck low
func _mv_belly_drop(t: int) -> bool:
	var d: Dictionary = move_data(&"belly_drop")
	var tell: int = int(d.get("tell_f", 46))
	var act: int = int(d.get("active_f", 8))
	var rec: int = int(d.get("recover_f", 40))
	if t == 1:
		_sound(&"belly_drop")
		art.call(&"set_glow", &"vents", &"red")
	var rise_at: int = tell + act + rec - 20
	if t >= rise_at:
		_pose(&"squat_rise")
		pose_t = t - rise_at
	elif t < 4:
		_pose(&"brace")  # the first 4 ticks braced, so the squat's 4 sink drawings fit the rest of the tell at <= 12 ticks each (52 - 4 = 48)
	else:
		_pose(&"squat")
		pose_t = _stretch(t - 4, tell - 4, 20)  # D's squat: sink 4 x 5 (20) over the tell, the slam on the tell, then its hold loop
	var lr: Array = d.get("low_rect", [-74, -54, 148, 50]) as Array
	var foot: Rect2 = lrect(float(lr[0]), -68.0, float(lr[2]), 68.0)
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_warn(foot, &"belly")
		return false
	var k: int = t - tell
	if k == 0:
		Events.camera_shake.emit(3, 8)
		belly_f = 0
	if k < act:
		_hurt(lrect(float(lr[0]), float(lr[1]), float(lr[2]), float(lr[3]) + 4.0), &"belly", false, 1, true)
	if hero != null and absf(hero.global_position.x - global_position.x) < 84.0 and hero.global_position.y > floor_y - 60.0:
		# the low hull shoves a hero still under it (his i-frames took the blow) out past its nearer edge at once: he never stands inside its pixels
		var side: float = signf(hero.global_position.x - global_position.x)
		if side == 0.0:
			side = -float(facing)
		hero.global_position.x = trench_x(global_position.x + side * 86.0, 12.0)
	if k == act:
		art.call(&"set_glow", &"vents", &"off")
	return k >= act + rec


# ------------------------------------------------------------------ MORTAR (pod; P1, P2): three rings fixed at tick 8; three shells land on 46, 52, 58
func _mv_mortar(t: int) -> bool:
	var d: Dictionary = move_data(&"mortar")
	var lands: Array = d.get("lands_f", [46, 52, 58]) as Array
	var gap: float = float(d.get("ring_gap_px", 72))
	var half: float = float(d.get("ring_w", 32)) * 0.5
	if t == 1:
		_sound(&"mortar")
		art.call(&"tilt_pod", 3)
	_pose(&"brace")
	if t == int(d.get("lock_f", 8)):
		var hx: float = hero_x()
		var xs: Array[float] = []
		for o: float in [0.0, -gap, gap]:
			xs.append(clampf(hx + o, trench.x + half + 4.0, trench.y - half - 4.0))
		mv["rings"] = xs
	if not mv.has("rings"):
		return false
	var rings: Array = mv["rings"] as Array
	for i: int in rings.size():
		var x: float = float(rings[i])
		var land: int = int(lands[i])
		var sy: float = surface_y(x)
		if t < land:
			_warn(Rect2(x - half, sy - 6.0, half * 2.0, 6.0), &"rings")
		var flight: int = 24
		var warn: int = 14
		if t == land - flight - warn:
			var from: Vector2 = global_position + (art.call(&"muzzle", &"pod") as Vector2)
			var g: float = 0.35
			var tt: float = float(flight)
			var vx: float = (x - from.x) / tt
			var vy: float = ((sy - from.y) - g * tt * (tt + 1.0) * 0.5) / tt
			var s: WarnedShot = WarnedShot.spawn(get_parent(), from, Vector2(vx, vy), g, warn, 0, self, sy, Rect2(trench.x, -400.0, trench.y - trench.x, floor_y + 400.0))  # damage 0: only the ring's landing hurts (a gap stays a lane while a shell crosses it)
			s.set_meta(&"r57_shape", &"shell")
			shots.append(s)
		if t >= land and t < land + 3:
			_hurt(Rect2(x - half, sy - 20.0, half * 2.0, 20.0), &"rings")
	if t >= int(lands[lands.size() - 1]) + 3:
		art.call(&"tilt_pod", 0)
		return true
	return false


# ------------------------------------------------------------------ RAM (hull; P1, P2; P3 inside charge_stomp): back off, the blade drops, the stripe, the charge; the gold end
## The ram makes its own distance (a back-hop of up to hop_max_px inside the move): it can go when the distance it can reach gives >= 60 px of red before
## its gold (blade front 105 + his 24 + 60 + some gold: >= 200 px), whatever he does (under the belly included).
func _ram_can() -> bool:
	if hero == null:
		return false
	var d: Dictionary = move_data(&"ram")
	var dx: float = (hero_x() - global_position.x) * float(facing)
	if dx < -20.0:
		return false  # he is behind it (the idle turns it first)
	var behind: float = trench_x(global_position.x - float(facing) * float(d.get("hop_max_px", 260)), 110.0)
	var reach: float = absf(hero_x() - behind)
	return minf(reach, maxf(dx, 0.0) + float(d.get("hop_max_px", 260))) >= float(d.get("min_run_px", 200))


## Room to back off to want_px within back_px (the idle walks back first: _tick_idle's reposition).
func _ram_can_back() -> bool:
	return false  # retired 01:10: the back-off is inside the ram now (the hop)


func _ram_can_back_old() -> bool:
	if hero == null:
		return false
	var d: Dictionary = move_data(&"ram")
	var dx: float = (hero_x() - global_position.x) * float(facing)
	if dx < float(d.get("front_min_px", 130)):
		return false
	var behind: float = trench_x(global_position.x - float(facing) * float(d.get("back_px", 130)), 110.0)
	return absf(hero_x() - behind) >= float(d.get("want_px", 250))


## The ram's ticks; returns 1 when it has stopped (the gold end and the stop's 6 ticks done), 0 while it runs.
func _ram_tick(t: int) -> int:
	var d: Dictionary = move_data(&"ram")
	if t == 1:
		_sound(&"ram")
		mv["lock"] = -1
		mv["back"] = 0.0
	var lock: int = int(mv.get("lock", -1))
	if lock < 0:
		# the back-hop (the lead, 01:07: the ram must happen whatever he does): it makes its own distance as part of the tell, harmless, <= 6 px/tick,
		# the blade red and a mark under it from tick 8 (`backing`), then the lock
		var hop: float = float(d.get("hop_speed", 6.0))
		var nx: float = trench_x(global_position.x - float(facing) * hop, 110.0)
		var backed: float = float(mv.get("back", 0.0))
		if dist_to_hero() < float(d.get("want_px", 250)) and backed < float(d.get("hop_max_px", 260)) and absf(nx - global_position.x) > 0.01 and t <= int(d.get("hop_max_f", 60)):
			mv["back"] = backed + absf(nx - global_position.x)
			global_position.x = nx
			_pose(&"hop")  # D's back-hop (one bounding hop per 72 px, the blade raised)
			pose_t = -int(float(mv["back"]))
			if t >= int(d.get("mark_from", 8)):
				art.call(&"set_glow", &"plate", &"red")
				_warn(lrect(74.0, -14.0, 23.0, 14.0), &"backing")
			return 0
		mv["lock"] = t
		mv["from"] = global_position.x
		lock = t
		var blade_front: float = 105.0
		var line: float = hero_x() + 24.0 * float(facing)
		var pocket: float = float(d.get("seal_pocket_px", 72))
		line = clampf(line, trench.x + pocket, trench.y - pocket)
		var stop_c: float = clampf(line - blade_front * float(facing), trench.x + 110.0, trench.y - 110.0)
		mv["stop"] = stop_c
		mv["line"] = stop_c + blade_front * float(facing)
		art.call(&"set_blade", true)
		art.call(&"set_glow", &"plate", &"red")
	var k: int = t - lock
	var tell: int = int(d.get("tell_f", 40))
	var stop_c2: float = float(mv["stop"])
	var line2: float = float(mv["line"])
	var blade: Rect2 = lrect(82.0, -110.0, 23.0, 106.0)
	var front: float = wx(105.0)
	if k < tell:
		_pose(&"brace")
		if k >= int(d.get("mark_from", 8)):
			_warn(Rect2(Vector2(minf(front, line2), floor_y - 4.0), Vector2(absf(line2 - front), 4.0)), &"stripe")
			_warn(Rect2(line2 - 1.0, floor_y - 60.0, 3.0, 60.0), &"stripe")
		return 0
	# the charge
	var spd: float = minf(7.5, float(d.get("speed_px_tick", 7.5)))
	var left: float = absf(stop_c2 - global_position.x)
	if _parried_now and not mv.has("stopped"):
		mv["stopped"] = t - int(d.get("gold_after_f", 6))  # a parry on the gold end stops it where it is (the kneel follows)
		art.call(&"set_glow", &"plate", &"off")
		art.call(&"set_blade", false)
		return 1
	if left > 0.01 and not mv.has("stopped"):
		global_position.x = move_toward(global_position.x, stop_c2, spd)
		left = absf(stop_c2 - global_position.x)
		for p: EyePile in _piles():
			var pr: Rect2 = Rect2(p.x0, floor_y - 66.0, p.x1 - p.x0, 66.0)
			if pr.intersects(lrect(82.0, -110.0, 23.0, 106.0)) and not mv.has("flat_" + p.pile_id):
				mv["flat_" + p.pile_id] = true
				p.set_state(p.state + 1)
		_pose(&"ram")
		pose_t = int(float(k - tell) * spd)
		var gold: bool = left <= spd * float(d.get("gold_last_f", 14))  # gold for the last 14 ticks before the stop on EVERY ram (the lead 01:44: a short run kept it red where he stood); the hop sizes the run so the red comes first
		art.call(&"set_glow", &"plate", &"gold" if gold else &"red")
		_warn(Rect2(Vector2(minf(wx(105.0), line2), floor_y - 4.0), Vector2(absf(line2 - wx(105.0)), 4.0)), &"stripe")
		_hurt(lrect(82.0, -110.0, 23.0, 106.0), &"plate", gold, 1, true)
		if left <= 0.01:
			mv["stopped"] = t
			Events.camera_shake.emit(2, 6)
		return 0
	if not mv.has("stopped"):
		mv["stopped"] = t
	var s: int = t - int(mv["stopped"])
	if s < int(d.get("gold_after_f", 6)):
		_pose(&"ram_skid")
		art.call(&"set_glow", &"plate", &"gold")
		_hurt(blade, &"plate", true, 1, true)
		return 0
	art.call(&"set_glow", &"plate", &"off")
	art.call(&"set_blade", false)
	return 1


func _mv_ram(t: int) -> bool:
	if not mv.has("ram_done"):
		if _ram_tick(t) == 0:
			return false
		mv["ram_done"] = t
		if _parried_now:
			_parried_now = false
			_begin_kneel(int(move_data(&"ram").get("kneel_f", 90)))
			return false
	if state == &"kneel":
		return false
	_pose(&"ram_recover")  # D's one-off: the blade rises (4 x 4 ticks)
	return t - int(mv["ram_done"]) >= 16


# ------------------------------------------------------------------ CHARGE + STOMP (P3): the ram, then (unless he parried its gold end) a stomp at the stop
func _mv_charge_stomp(t: int) -> bool:
	if not mv.has("ram_done"):
		if _ram_tick(t) == 0:
			return false
		mv["ram_done"] = t
		mv.erase("foot")
		if _parried_now:
			_parried_now = false
			_begin_kneel(int(move_data(&"ram").get("kneel_f", 90)))
			return false
		Events.boss_move_started.emit(self, &"stomp")
	var k: int = t - int(mv["ram_done"])
	return _stomp_tick(k, int(move_data(&"charge_stomp").get("stomp_tell_f", 46)))


# ------------------------------------------------------------------ SWEEP (turret; P1): the cone follows him to the lock (24), the line holds, the beam fires on 58 and rises 50 deg
func _muzzle_w() -> Vector2:
	return global_position + (art.call(&"muzzle", &"turret") as Vector2)


## A world angle from the turret toward `p`, kept inside its limits (25 deg down, 80 up, the forward half only).
func _aim_at(p: Vector2) -> float:
	var piv: Vector2 = global_position + Vector2(44.0 * float(facing), -128.0)
	var v: Vector2 = p - piv
	var fwd: float = v.x * float(facing)
	var a: float = atan2(v.y, maxf(1.0, fwd))  # 0 = forward, + = down (y down)
	a = clampf(a, -deg_to_rad(80.0), deg_to_rad(float(move_data(&"sweep").get("dip_deg", 25))))
	return a if facing > 0 else PI - a


## The beam from the muzzle along `ang` to the first solid (a pile, the floor, a seal) or 600 px; a quad with a half-width that grows with distance.
func _beam_poly(ang: float, half0: float, slope: float) -> PackedVector2Array:
	var a0: Vector2 = _muzzle_w()
	var dir: Vector2 = Vector2.from_angle(ang)
	var b: Vector2 = a0 + dir * 600.0
	b = _ray_solid(a0, b)
	var n: Vector2 = Vector2(-dir.y, dir.x)
	var len: float = a0.distance_to(b)
	var h1: float = half0 + len * slope
	return PackedVector2Array([a0 + n * half0, b + n * h1, b - n * h1, a0 - n * half0])


func _ray_solid(a: Vector2, b: Vector2) -> Vector2:
	var best: Vector2 = b
	var bd: float = a.distance_squared_to(b)
	var rects: Array[Rect2] = [Rect2(trench.x - 400.0, floor_y, trench.y - trench.x + 800.0, 200.0)]
	for p: EyePile in _piles():
		var top: float = p.top_y()
		if top < floor_y - 1.0:
			rects.append(Rect2(p.x0, top, p.x1 - p.x0, floor_y - top))
	for r: Rect2 in rects:
		var pts: PackedVector2Array = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for i: int in 4:
			var h: Variant = Geometry2D.segment_intersects_segment(a, b, pts[i], pts[(i + 1) % 4])
			if h != null and a.distance_squared_to(h as Vector2) < bd:
				bd = a.distance_squared_to(h as Vector2)
				best = h as Vector2
	return best


func _poly_mark(poly: PackedVector2Array, shape: StringName, live: bool, gold: bool = false) -> Dictionary:
	var r: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		r = r.expand(p)
	var m: Dictionary = {"rect": r, "kind": &"gold" if gold else &"red", "stage": &"live" if live else &"warn", "shape": shape, "poly": poly}
	_marks.append(m)
	return m


## A live polygon hurts him where it overlaps his hurtbox (the hit's rect is that overlap's box: never bigger than the drawn beam).
func _hurt_poly(poly: PackedVector2Array, shape: StringName) -> bool:
	_poly_mark(poly, shape, true)
	if hero == null:
		return false
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb == null or hb.team != &"hero" or not hb.enabled:
			continue
		var hr: Rect2 = hb.global_rect()
		var hp: PackedVector2Array = PackedVector2Array([hr.position, Vector2(hr.end.x, hr.position.y), hr.end, Vector2(hr.position.x, hr.end.y)])
		var inter: Array[PackedVector2Array] = Geometry2D.intersect_polygons(poly, hp)
		if inter.is_empty():
			continue
		var box: Rect2 = Rect2(inter[0][0], Vector2.ZERO)
		for q: Vector2 in inter[0]:
			box = box.expand(q)
		var kx: Vector2 = Vector2(140.0 * float(facing), -100.0)
		_hurting = shape
		var landed: bool = ForestHazards.hit_hero(get_tree(), box.grow(1.0), self, 1, _muzzle_w(), kx, _marked)
		_hurting = &""
		if landed:
			since_hero_hit = 0
			_log_hit(shape)
		return landed
	return false


func _mv_sweep(t: int) -> bool:
	var d: Dictionary = move_data(&"sweep")
	var tell: int = int(d.get("tell_f", 58))
	var lock: int = int(d.get("lock_f", 24))
	var act: int = int(d.get("active_f", 48))
	if t == 1:
		_sound(&"sweep")
		art.call(&"set_glow", &"barrel", &"red")
	_pose(&"aim")
	if t <= lock or not mv.has("ang"):
		mv["ang"] = _aim_at(hero_torso())
	var ang: float = float(mv["ang"])
	if t >= tell:
		var rise: float = deg_to_rad(float(d.get("arc_deg", 50))) * float(t - tell) / float(maxi(1, act))
		ang = ang - rise if facing > 0 else ang + rise
	art.call(&"aim_turret", ang)
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			if t <= lock:
				_poly_mark(_beam_poly(ang, 2.0, 0.10), &"cone", false)  # the cone: it follows him until the lock
			else:
				_poly_mark(_beam_poly(ang, 2.0, 0.012), &"cone", false)  # the frozen line, 34 ticks before the beam
		return false
	if t < tell + act:
		_hurt_poly(_beam_poly(ang, 3.0, 0.02), &"cone")
		return false
	art.call(&"set_glow", &"barrel", &"off")
	art.call(&"aim_turret", 0.0 if facing > 0 else PI)
	return true


# ------------------------------------------------------------------ VENT BURST (hull; P2, P3): a steam column above the roof + two 45 deg jets
func _mv_vent_burst(t: int) -> bool:
	var d: Dictionary = move_data(&"vent_burst")
	var tell: int = int(d.get("tell_f", 46))
	var act: int = int(d.get("active_f", 30))
	if t == 1:
		_sound(&"vent_burst")
		art.call(&"set_glow", &"vents", &"red")
	_pose(&"brace")
	var col: Array = d.get("column", [-30, -280, 44, 162]) as Array
	var column: Rect2 = lrect(float(col[0]), float(col[1]), float(col[2]), float(col[3]))
	var jp: float = float(d.get("jet_px", 120))
	var jets: Array[PackedVector2Array] = []
	for side: float in [-1.0, 1.0]:
		var o: Vector2 = global_position + Vector2((-8.0 + side * 22.0) * float(facing), -122.0)
		var dirv: Vector2 = Vector2(side * float(facing), -1.0).normalized()
		var n: Vector2 = Vector2(-dirv.y, dirv.x) * 7.0
		jets.append(PackedVector2Array([o + n, o + dirv * jp + n * 1.6, o + dirv * jp - n * 1.6, o - n]))
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_warn(column, &"column")
			for j: PackedVector2Array in jets:
				_poly_mark(j, &"column", false)
		return false
	var k: int = t - tell
	if k < act:
		_hurt(column, &"column")
		for j2: PackedVector2Array in jets:
			_hurt_poly(j2, &"column")
		return false
	art.call(&"set_glow", &"vents", &"off")
	return true


# ------------------------------------------------------------------ LEAP SLAM (P3): the coil (36, every time), the mark follows him to 24, the arc (<= 7.5 px/tick across), the landing, two waves
func _mv_leap_slam(t: int) -> bool:
	var d: Dictionary = move_data(&"leap_slam")
	var tell: int = int(d.get("tell_f", 36))
	var lock: int = int(d.get("lock_f", 24))
	var air: int = int(d.get("air_f", 48))
	var mw: float = float(d.get("mark_w", 120))
	if t == 1:
		_sound(&"leap_slam")
		mv["from"] = global_position.x
	if t <= lock or not mv.has("to"):
		var maxd: float = float(d.get("max_dx_tick", 7.5)) * float(air)
		var to: float = clampf(hero_x(), float(mv["from"]) - maxd, float(mv["from"]) + maxd)
		# the end pockets (the lead's 04:50 reading: the leap 10 of 13 deaths; the seed-19 trace: 9 of 12 leaps from the x clamp at an end, a hero under the belly in
		# the 188 px between a seal and its nearest pile, the landing + one wave covering every floor step): near its end clamp the leap lands AWAY from the seal,
		# at least pocket_away_px toward the middle, so the pocket is the safe side
		var fx: float = float(mv["from"])
		var pk: float = float(d.get("pocket_px", 60))
		var away: float = float(d.get("pocket_away_px", 150))
		# R58B begin: the pocket rule holds with the wreck row OFF too (balance head 2, the lead's 10:53 reading of head 1: the leap 6 of 14 deaths, lands 16/43;
		# the seed-19 trace proofs/r58/b/bal/trace_leap19.txt: 5 of its 6 leap hits came from an END CLAMP (x 328 / 1416) onto a hero under its belly: with
		# vent_burst and charge_stomp gone, P3's plain ram ends at the walls and the leap follows from there). Was: `if R57Scope.moonshot():`
		if true:
		# R58B end
			if fx <= trench.x + 96.0 + pk:
				to = maxf(to, fx + away)
			elif fx >= trench.y - 96.0 - pk:
				to = minf(to, fx - away)
		mv["to"] = trench_x(to, 96.0)
	var to2: float = float(mv["to"])
	var mark: Rect2 = Rect2(to2 - mw * 0.5, floor_y - 6.0, mw, 6.0)
	var wr: float = float(d.get("wave_px", 80))
	if t < tell:
		_pose(&"coil")
		if t >= int(d.get("mark_from", 8)):
			_warn(mark, &"landing")
			if t > lock:
				_warn(Rect2(to2 - mw * 0.5 - wr, floor_y - 2.0, wr, 2.0), &"landing_wave")  # the landing's two waves, drawn once the mark is fixed (the lead 01:07: the leap landed 64 %)
				_warn(Rect2(to2 + mw * 0.5, floor_y - 2.0, wr, 2.0), &"landing_wave")
		return false
	var k: int = t - tell
	if k < air:
		_pose(&"air")
		var f: float = float(k + 1) / float(air)
		global_position.x = lerpf(float(mv["from"]), to2, f)
		global_position.y = floor_y - float(d.get("peak_px", 110)) * 4.0 * f * (1.0 - f)
		facing = 1 if to2 >= float(mv["from"]) else -1
		_warn(mark, &"landing")
		_warn(Rect2(to2 - mw * 0.5 - wr, floor_y - 2.0, wr, 2.0), &"landing_wave")
		_warn(Rect2(to2 + mw * 0.5, floor_y - 2.0, wr, 2.0), &"landing_wave")
		return false
	global_position = Vector2(to2, floor_y)
	var j: int = k - air
	if j == 0:
		Events.camera_shake.emit(3, 8)
	_pose(&"stomp")
	pose_t = 24 + j
	if j < 4:
		_hurt(Rect2(to2 - mw * 0.5, floor_y - 68.0, mw, 68.0), &"landing", false, 1, true)
	var sp: float = float(d.get("wave_speed", 4.0))
	var reach: float = float(d.get("wave_px", 80))
	var h: float = float(d.get("wave_h", 14))
	var a: bool = _ground_wave(to2 - mw * 0.5, -1.0, j, sp, reach, h, &"landing")
	var b: bool = _ground_wave(to2 + mw * 0.5, 1.0, j, sp, reach, h, &"landing")
	# R63H begin
	var ring2: bool = false
	if R63Scope.boss_wh():  # B3: the SECOND ring (wave_px 160 = 2x Run 62's reach, both drawn 20 px tall), ring2_f ticks after the first: jump each
		var j2: int = j - int(d.get("ring2_f", 34))
		ring2 = true
		if j2 >= 0:
			var n0: int = _marks.size()
			var c: bool = _ground_wave(to2 - mw * 0.5, -1.0, j2, sp, reach, h, &"landing")
			var e: bool = _ground_wave(to2 + mw * 0.5, 1.0, j2, sp, reach, h, &"landing")
			for mi: int in range(n0, _marks.size()):
				_marks[mi]["ring"] = 2  # its drawing is ring 2's (A's darker band and crest)
			ring2 = c or e
	return j >= int(d.get("recover_f", 40)) and not a and not b and not ring2
	# R63H end


# R63H begin
# ------------------------------------------------------------------ Run 63 H, B3 (behind BOSSES > R63 WAR + HALL BOSS)
const R63_CREST: String = "res://art/bosses/r63/shock_crest_%d.png"  ## lane A's drawing (6 frames, 28 x 28, facing right, bottom row = the floor)
const R63_MARKS: String = "res://game/bosses/wasteland/r57/r57_art_marks.gd"  ## lane D's drawn live marks (Run 62, r62next_d), by path
const R63_CREST2: String = "res://art/bosses/r63/shock_crest2_%d.png"  ## ring 2's crest (A)
const R63_BAND: String = "res://art/bosses/r63/shock_band_%d.png"  ## ring 1's body (A: 16 x 28, tileable, floor = the bottom row)
const R63_BAND2: String = "res://art/bosses/r63/shock_band2_%d.png"
static var _r63_art: Dictionary = {}  ## key -> Array[Texture2D] (frames that loaded)


## The frames `fmt` % 0..n-1 that exist and load (a frame not imported yet is skipped), cached by `key`; retried while none loaded.
static func _r63_frames(key: String, fmt: String, n: int) -> Array[Texture2D]:
	var have: Array[Texture2D] = []
	if _r63_art.has(key):
		have.assign(_r63_art[key] as Array)
		if not have.is_empty():
			return have
	for i: int in n:
		if ResourceLoader.exists(fmt % i):
			var tx: Texture2D = load(fmt % i) as Texture2D
			if tx != null:
				have.append(tx)
	_r63_art[key] = have
	return have
const R63_STREAK: String = "res://art/bosses/r63/ram_streak_%s%d.png"  ## lane A's charge streaks (4 frames, 32 x 48, facing right; "gold_" the parry end)
static var _r63_crest: Array[Texture2D] = []
static var _r63_streak: Dictionary = {}  ## "" / "gold_" -> Array[Texture2D]


## The ram's live blade (`r`): A's streaks tiled down its height at its centre, facing the charge, 4 frames ~5 ticks each; the hit test stays the rect.
func _r63_draw_streak(r: Rect2, gold: bool) -> void:
	var k: String = "gold_" if gold else ""
	if not _r63_streak.has(k):
		var arr: Array[Texture2D] = []
		for i: int in 4:
			if ResourceLoader.exists(R63_STREAK % [k, i]):
				var tx: Texture2D = load(R63_STREAK % [k, i]) as Texture2D
				if tx != null:
					arr.append(tx)  # a frame not imported yet loads null: never drawn
		_r63_streak[k] = arr
	var frames: Array = _r63_streak[k] as Array
	if frames.is_empty():
		return
	var tex: Texture2D = frames[(tick / 5) % frames.size()] as Texture2D
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	var cx: float = roundf(r.get_center().x)
	var y: float = roundf(r.end.y - h)
	while y > r.position.y - h * 0.5:
		var x0: float = cx - w * 0.5 if facing > 0 else cx + w * 0.5
		fx.draw_texture_rect(tex, Rect2(x0, y, w if facing > 0 else -w, h), false)
		y -= h


## One ring's live front `rr` (its 16 px body trailing the front): A's crest drawn over it at the front when the frames exist, else hand pixels: the
## dithered body, a rising crimson-magenta top line to the front, an ink lip curling over it.
func _r63_draw_crest(rr: Rect2, edge: Color, ring: int = 1) -> void:
	var to: float = float(mv.get("to", global_position.x))
	var right: bool = rr.get_center().x >= to  # the front runs away from the landing
	var front: float = rr.end.x if right else rr.position.x
	var crests: Array[Texture2D] = _r63_frames("crest2" if ring == 2 else "crest", (R63_CREST2 if ring == 2 else R63_CREST), 6)
	if crests.is_empty():
		crests = _r63_frames("crest", R63_CREST, 6)
	var band: Array[Texture2D] = _r63_frames("band2" if ring == 2 else "band", (R63_BAND2 if ring == 2 else R63_BAND), 3)
	if not band.is_empty():  # the ring's BODY (A): a churned-earth wake tiled from the landing's edge out to the crest's back, never a box
		var bt: Texture2D = band[(tick / 6) % band.size()]
		var bw: float = float(bt.get_width())
		var bh: float = float(bt.get_height())
		var edge_x: float = to + (60.0 if right else -60.0)
		var back: float = front - (28.0 if right else -28.0)
		var x: float = edge_x
		while (right and x < back) or (not right and x > back):
			var w: float = minf(bw, absf(back - x))
			if right:
				fx.draw_texture_rect_region(bt, Rect2(x, floor_y - bh, w, bh), Rect2(0.0, 0.0, w, bh))
				x += bw
			else:
				fx.draw_texture_rect_region(bt, Rect2(x - w, floor_y - bh, w, bh), Rect2(bw - w, 0.0, w, bh))  # the left wake reads the tile from its right end (the heap is symmetric)
				x -= bw
	if not crests.is_empty():
		var tex: Texture2D = crests[(tick / 7) % crests.size()]
		var w: float = float(tex.get_width())
		var hh: float = float(tex.get_height())
		var x0: float = front - w if right else front + w
		fx.draw_texture_rect(tex, Rect2(x0, floor_y - hh, w if right else -w, hh), false)
		return
	_dither(rr, edge)
	var n: int = int(rr.size.x)
	for i: int in n:  # the top line rises toward the front
		var x: float = (rr.position.x + float(i)) if right else (rr.end.x - 1.0 - float(i))
		var top: float = floor_y - roundf(rr.size.y * float(i + 1) / float(maxi(1, n)))
		fx.draw_rect(Rect2(x, top, 1.0, 1.0), RED_HOT)
		fx.draw_rect(Rect2(x, top - 1.0, 1.0, 1.0), INK)
	var lip: float = front + (1.0 if right else -2.0)
	fx.draw_rect(Rect2(lip, floor_y - rr.size.y - 1.0, 1.0, rr.size.y * 0.5), INK)  # the lip over the front



## The plate lines (data "r63_plate_lines", default 86.7 / 73.3 / 60 %): the bar's floor while plate n+1 still stands.
func _r63_line_hp(i: int) -> int:
	var lines: Array = data().get("r63_plate_lines", [0.867, 0.733, 0.6]) as Array
	return ceili(float(health.max_hp) * float(lines[clampi(i, 0, lines.size() - 1)]))


## A P1 blow's share of the bar: x r63_p1_chip (0.35), at least 1, never past the standing plate's line. What it cannot take off the bar
## CRACKS the standing plate (the lead's overrule: a player who never parries is never locked): once r63_crack_x of a plate's span (0.5) has
## piled up there, the plate falls by attrition (no kneel, no reward beyond the line): a non-parrier's P1 costs 1.5x the chip, a parrier's far less.
var _r63_crack: int = 0
var _r63_p1_f: int = 0  ## ticks of P1 fought (the chip ramp's clock)


## The lead (05:19, the walk stuck at 87 %: a clamp is a lock for anyone who never perfect-parries): NO clamp. A P1 blow chips at a multiplier
## that starts at r63_p1_chip (0.35) and rises to 1.0 over r63_ramp_s (30 s) of P1; a plate line the chip passes cracks that plate (no kneel,
## no reward). A PERFECT parry still breaks the next plate at once (a third of P1, ~19 s of full blows). A non-parrier's P1 ~60 s at ~6 dps.
func _r63_p1_chip(dmg: int) -> int:
	var lo: float = float(data().get("r63_p1_chip", 0.35))
	var m: float = minf(1.0, lo + (1.0 - lo) * float(_r63_p1_f) / (60.0 * maxf(1.0, float(data().get("r63_ramp_s", 30.0)))))
	var chip: int = maxi(1, roundi(float(dmg) * m))
	while r63_plates < 3 and health.hp - chip <= _r63_line_hp(r63_plates):
		r63_plates += 1  # the chip passed this plate's line: it cracks
		plate_broken.emit(r63_plates)
	return chip


## A perfect parry in P1 breaks the next plate: the bar drops to its line (a third of P1), the plate flies (art flash + a shake), then the old kneel.
func _r63_break_plate() -> void:
	if r63_plates >= 3:
		return
	var line: int = _r63_line_hp(r63_plates)
	r63_plates += 1
	_r63_crack = 0
	if health.hp > line:
		health.take(health.hp - line)
	art.call(&"hit_flash", &"hull")
	add_hitstop(int(data().get("break_flash_f", 6)))
	Events.camera_shake.emit(3, 8)
	if is_inside_tree():
		SoundCues.play_id(get_tree(), StringName(String(data().get("break_sound", "enemy_ox_slam"))), -2.0)
	plate_broken.emit(r63_plates)
	_check_lines()


## The camper's clocks (each idle tick): beyond far_px in a row, and a leaky count beyond away_px.
func _r63_far_tick() -> void:
	var d: Dictionary = move_data(&"lead_shot")
	var dist: float = dist_to_hero()
	_r63_far_f = _r63_far_f + 1 if dist > float(d.get("far_px", 360)) else 0
	_r63_away_f = maxi(0, _r63_away_f + (1 if dist >= float(d.get("away_px", 300)) else -3))


func _r63_lead_due() -> bool:
	var d: Dictionary = move_data(&"lead_shot")
	if d.is_empty() or phase > 2 or hero == null:
		return false
	if parts.has(&"turret") and bool((parts[&"turret"] as Dictionary).get("broken", false)):
		return false
	return _r63_far_f >= int(d.get("far_f", 90)) or _r63_away_f >= int(d.get("away_f", 180))


## THE LEAD SHOT (turret; P1, P2 while it stands): the aim pose, a CRIMSON glint at the muzzle from tick 8 (never gold), the aim locked on tick 24 at where
## he is going (his position + his speed x the flight, <= lead_max_px ahead, inside the trench) with a crimson floor bracket there from the lock, fired on
## tick 46 at 6 px/tick; it flies the whole trench (it skips the 500 px gate). The read: "it fires where I am going": stop, turn, or hop.
func _mv_lead_shot(t: int) -> bool:
	var d: Dictionary = move_data(&"lead_shot")
	var tell: int = int(d.get("tell_f", 46))
	var lock: int = int(d.get("lock_f", 24))
	var sp: float = float(d.get("speed_px_tick", 6.0))
	if t == 1:
		_sound(&"lead_shot")
		art.call(&"set_glow", &"barrel", &"red")
	_pose(&"aim")
	if t <= lock or not mv.has("to"):
		_face_hero()
		var hx: float = hero_x()
		var flight: float = absf(hx - global_position.x) / maxf(1.0, sp) + float(tell - mini(t, tell))
		var lead: float = clampf(hero.velocity.x / 60.0 * flight, -float(d.get("lead_max_px", 240)), float(d.get("lead_max_px", 240)))
		mv["to"] = clampf(hx + lead, trench.x + 16.0, trench.y - 16.0)
	var to: float = float(mv["to"])
	var target: Vector2 = Vector2(to, floor_y - 22.0)
	var ang: float = _aim_at(target)
	art.call(&"aim_turret", ang)
	var mz: Vector2 = _muzzle_w()
	var bracket: Rect2 = Rect2(to - 12.0, floor_y - 4.0, 24.0, 4.0)
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_marks.append({"rect": Rect2(mz - Vector2(4.0, 4.0), Vector2(9.0, 9.0)), "kind": &"red", "stage": &"warn", "shape": &"glint"})
		if t >= lock:
			_warn(bracket, &"lead_mark")
		return false
	if t == tell:
		var dir: Vector2 = (target - mz).normalized() if target.distance_to(mz) > 1.0 else Vector2(float(facing), 0.0)
		_r63_lead_shot = Projectile.spawn(get_tree(), &"red", mz, dir * sp, int(d.get("damage", 1)), self)
		_r63_lead_shot.life_f = int(float(d.get("max_px", 1400)) / sp) + 4
		shots.append(_r63_lead_shot)  # counted in _live_shots: no new tell while it flies (the critic's lesser item)
		art.call(&"set_glow", &"barrel", &"off")
	if _r63_lead_shot != null and is_instance_valid(_r63_lead_shot) and _r63_lead_shot.active:
		_warn(bracket, &"lead_mark")
		if not Rect2(trench.x, -60.0, trench.y - trench.x, floor_y + 60.0).has_point(_r63_lead_shot.global_position):
			if _r63_lead_shot.has_method(&"despawn"):
				_r63_lead_shot.call(&"despawn")
			else:
				_r63_lead_shot.queue_free()
		return t >= tell + int(d.get("max_f", 260))
	_r63_lead_shot = null
	return t >= tell + 1
# R63H end


# ------------------------------------------------------------------ BOLT (turret; P1, P2 while the turret stands): the aimed GOLD shot; a parry sends it home
var _bolt: Projectile = null
var _bolt_from: Vector2 = Vector2.ZERO


func _mv_bolt(t0: int) -> bool:
	var d: Dictionary = move_data(&"bolt")
	var tell: int = int(d.get("tell_f", 40))
	var lock: int = int(d.get("lock_f", 24))
	var gold_from: int = int(d.get("gold_from", 22))
	if t0 == 1:
		_sound(&"bolt")
		art.call(&"set_glow", &"barrel", &"red")
	# its own distance first (the lead 01:32: the bolt had 0 uses: a person stands under the belly): a back-hop at 6 px/tick, harmless, the muzzle's RED glint
	# from tick 8 (tell `bolt_backing`: walk, glint, red), until he is >= want_px away or 40 ticks; then the aim, the gold, the shot (the bolt's own clock `t`)
	if not mv.has("ready"):
		var nx: float = trench_x(global_position.x - float(facing) * float(d.get("hop_speed", 6.0)), 110.0)
		if dist_to_hero() < float(d.get("want_px", 200)) and t0 <= int(d.get("hop_max_f", 40)) and absf(nx - global_position.x) > 0.01:
			global_position.x = nx
			_pose(&"hop")
			pose_t = -t0 * 6
			if t0 >= int(d.get("mark_from", 8)):
				var mz0: Vector2 = _muzzle_w()
				_marks.append({"rect": Rect2(mz0 - Vector2(4.0, 4.0), Vector2(9.0, 9.0)), "kind": &"red", "stage": &"warn", "shape": &"glint"})
			return false
		mv["ready"] = t0 - 1
	var t: int = t0 - int(mv["ready"])
	if int(mv["ready"]) > 0 and t < int(d.get("mark_from", 8)):
		t = int(d.get("mark_from", 8))  # after a hop the glint is already up: the aim's clock starts at its mark tick (no gap in the tell)
		mv["ready"] = t0 - t
	_pose(&"aim")
	if t <= lock or not mv.has("ang"):
		mv["ang"] = _aim_at(hero_torso())
	var ang: float = float(mv["ang"])
	art.call(&"aim_turret", ang)
	var mz: Vector2 = _muzzle_w()
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			var gold: bool = t >= gold_from
			if gold:
				art.call(&"set_glow", &"barrel", &"gold")
			_marks.append({"rect": Rect2(mz - Vector2(4.0, 4.0), Vector2(9.0, 9.0)), "kind": &"gold" if gold else &"red", "stage": &"warn", "shape": &"glint"})
		return false
	if t == tell:
		var dir: Vector2 = Vector2.from_angle(ang)
		_bolt = Projectile.spawn(get_tree(), &"gold", mz, dir * float(d.get("speed_px_tick", 4.4)), int(d.get("damage", 1)), self)  # px per frame
		_bolt_from = mz
		_bolt.set_meta(&"r57_vel", dir * float(d.get("speed_px_tick", 4.4)))
		shots.append(_bolt)
		art.call(&"set_glow", &"barrel", &"off")
	if _bolt != null and is_instance_valid(_bolt) and _bolt.get(&"active") != false:
		if _bolt.global_position.distance_to(_bolt_from) > float(d.get("max_px", 420)) or not Rect2(trench.x, -60.0, trench.y - trench.x, floor_y + 60.0).has_point(_bolt.global_position):
			_kill_bolt()
		return false
	_bolt = null
	return t >= tell + 1


func _kill_bolt() -> void:
	if _bolt != null and is_instance_valid(_bolt):
		if _bolt.has_method(&"despawn"):
			_bolt.call(&"despawn")
		else:
			_bolt.queue_free()
	_bolt = null


## The bolt parried: it goes home into the turret (8 to the turret and the bar), the beast kneels 60 ticks (x2).
func _bolt_home() -> void:
	_kill_bolt()
	var d: Dictionary = move_data(&"bolt")
	var dmg: int = int(d.get("parry_damage", 8))
	# R63H begin
	if R63Scope.boss_wh() and phase == 1:
		dmg = mini(dmg, int(data().get("r63_p1_turret_floor", 1)))  # P1 with the row: the plate is the bolt's prize (its line set the bar), the turret keeps standing
	else:
		health.take(dmg)
	# R63H end
	if parts.has(&"turret") and not bool((parts[&"turret"] as Dictionary)["broken"]):
		var pd: Dictionary = parts[&"turret"] as Dictionary
		pd["hp"] = maxi(0, int(pd["hp"]) - dmg)
		pd["taken"] = int(pd["taken"]) + dmg
		art.call(&"hit_flash", &"turret")
		if int(pd["hp"]) <= 0:
			_break_part(&"turret")
	_check_lines()
	if state != &"plea" and state not in TERMINAL:
		_begin_kneel(int(d.get("kneel_f", 60)))


# ------------------------------------------------------------------ LEG SWEEP (hull; P2): the front foot kicks a low shock wave forward (the mark's own drawing)
func _mv_leg_sweep(t: int) -> bool:
	var d: Dictionary = move_data(&"leg_sweep")
	var tell: int = int(d.get("tell_f", 42))
	if t == 1:
		_sound(&"leg_sweep")
	# R58B begin: the kick is rebuilt to sweep UNDER the belly (data "dir": "under"; BOSS_DESIGN 13's plan: the belly's second answer)
	if String(d.get("dir", "")) == "under":
		return _r58b_under_sweep(t, d, tell)
	# R58B end
	if t == int(d.get("lock_f", 8)) or not mv.has("x0"):
		mv["x0"] = wx(37.0 + 15.0)
	_pose(&"stomp")
	pose_t = _stretch(t, tell, 24)
	var x0: float = float(mv["x0"])
	var reach: float = float(d.get("wave_px", 120))
	var h: float = float(d.get("wave_h", 20))
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_warn(Rect2(Vector2(minf(x0, x0 + float(facing) * reach), floor_y - 3.0), Vector2(reach, 3.0)), &"kick")
		return false
	var k: int = t - tell
	if k == 0:
		Events.camera_shake.emit(1, 4)
	var going: bool = _ground_wave(x0, float(facing), k, float(d.get("wave_speed", 7.5)), reach, h, &"kick")
	return not going and k >= 2


# R58B begin: THE UNDER SWEEP (Run 58 lane B, item 1a). Forward, the kick ran where nobody stands in P2 (0 of 60 against the person bot). Now its OWN
# drawing (rig pose `sweep`): the near REAR foot cocks back and up over the tell, then scrapes FORWARD; a low wave runs from the rear foot along the floor
# under the belly and out past the front feet (wave_px, 4 px/tick: he sees it come). The lane ahead of the wave is marked from tick 8 until the wave has
# passed (shape `sweep`, the tell `low_kick`). The answer is a jump as it comes, or a walk out of the lane (the belly_drop's answer is a walk-out only).
# The brain starts it only while he stands in that lane (_r58b_in_sweep_lane), so it never fires at empty floor.
const R58B_SWEEP_WIND: int = 36  ## the rig's wind-up drawings (4 x 9 ticks), stretched over the tell
const R58B_SWEEP_REAR_X: float = -54.0  ## the near rear foot (local, facing right)


func _r58b_sweep_lane() -> Rect2:
	var reach: float = float(move_data(&"leg_sweep").get("wave_px", 150))
	var x0: float = wx(R58B_SWEEP_REAR_X)
	var x1: float = x0 + float(facing) * reach
	return Rect2(Vector2(minf(x0, x1), floor_y - 3.0), Vector2(reach, 3.0))


func _r58b_in_sweep_lane() -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	var lane: Rect2 = _r58b_sweep_lane()
	var body: Rect2 = hero_body()
	return body.end.x > lane.position.x and body.position.x < lane.end.x and body.end.y > floor_y - 40.0


func _r58b_under_sweep(t: int, d: Dictionary, tell: int) -> bool:
	if t == int(d.get("lock_f", 8)) or not mv.has("x0"):
		mv["x0"] = wx(R58B_SWEEP_REAR_X)
		mv["dir"] = float(facing)
	_pose(&"sweep")
	pose_t = _stretch(t, tell, R58B_SWEEP_WIND)
	var x0: float = float(mv["x0"])
	var dir: float = float(mv["dir"])
	var reach: float = float(d.get("wave_px", 150))
	var h: float = float(d.get("wave_h", 14))
	var sp: float = float(d.get("wave_speed", 4.0))
	if t < tell:
		if t >= int(d.get("mark_from", 8)):
			_warn(Rect2(Vector2(minf(x0, x0 + dir * reach), floor_y - 3.0), Vector2(reach, 3.0)), &"sweep")
		return false
	var k: int = t - tell
	if k == 0:
		Events.camera_shake.emit(1, 4)
	var run: float = minf(sp * float(k), reach)
	if run < reach - 1.0:  # the lane still ahead of the wave stays marked until the wave has run it
		var fx0: float = x0 + dir * run
		_warn(Rect2(Vector2(minf(fx0, x0 + dir * reach), floor_y - 3.0), Vector2(reach - run, 3.0)), &"sweep")
	var going: bool = _ground_wave(x0, dir, k, sp, reach, h, &"sweep")
	return not going and k >= 2
# R58B end


# ------------------------------------------------------------------ VENT FAN (P3): five harmless shells arc onto five spots fixed at tick 20; each spot's landing hurts
func _mv_vent_fan(t: int) -> bool:
	var d: Dictionary = move_data(&"vent_fan")
	var lands: Array = d.get("lands_f", [58, 63, 68, 73, 78]) as Array
	var half: float = float(d.get("mark_w", 28)) * 0.5
	if t == 1:
		_sound(&"vent_fan")
		art.call(&"set_glow", &"vents", &"red")
	_pose(&"brace")
	if t <= int(d.get("lock_f", 20)) or not mv.has("spots"):
		var hx: float = hero_x()
		var hy: float = hero.global_position.y if hero != null and hero.is_on_floor() else floor_y
		var xs: Array = []
		for o: Variant in (d.get("spots_dx", [0, -76, 76, -152, 152]) as Array):
			var x: float = clampf(hx + float(o), trench.x + half + 4.0, trench.y - half - 4.0)
			var y: float = hy if float(o) == 0.0 else surface_y(x)
			xs.append(Vector2(x, y))
		mv["spots"] = xs
	var spots: Array = mv["spots"] as Array
	var last: int = 0
	for i: int in spots.size():
		var sp: Vector2 = spots[i] as Vector2
		var land: int = int(lands[mini(i, lands.size() - 1)])
		last = maxi(last, land)
		if t >= int(d.get("mark_from", 8)) and t < land:
			_warn(Rect2(sp.x - half, sp.y - 6.0, half * 2.0, 6.0), &"fan_spot")
		var flight: int = 24
		var warn: int = 14
		if t == land - flight - warn and t >= int(d.get("lock_f", 20)):
			var from: Vector2 = global_position + (art.call(&"muzzle", &"vents") as Vector2)
			var g: float = 0.35
			var tt: float = float(flight)
			var s: WarnedShot = WarnedShot.spawn(get_parent(), from, Vector2((sp.x - from.x) / tt, ((sp.y - from.y) - g * tt * (tt + 1.0) * 0.5) / tt), g, warn, 0, self, sp.y, Rect2(trench.x, -400.0, trench.y - trench.x, floor_y + 400.0))
			s.set_meta(&"r57_shape", &"fan_shell")
			shots.append(s)
		if t >= land and t < land + 3:
			_hurt(Rect2(sp.x - half, sp.y - 20.0, half * 2.0, 20.0), &"fan_spot")
	if t >= last + 3:
		art.call(&"set_glow", &"vents", &"off")
		return true
	return false


# ------------------------------------------------------------------ hits on it (GG: every blow lowers the bar)
func _hit_ok() -> bool:
	return started and state not in [&"dormant", &"kill", &"spare", &"done"]


func _on_hit_hull(info: HitInfo) -> bool:
	return _take_blow(info, &"hull")


func _on_hit_turret(info: HitInfo) -> bool:
	return _take_blow(info, &"turret")


func _on_hit_pod(info: HitInfo) -> bool:
	return _take_blow(info, &"pod")


func _take_blow(info: HitInfo, part: StringName) -> bool:
	if not _hit_ok():
		return false
	if state == &"plea":
		_begin_kill()
		return true
	var mult: int = int(data().get("kneel_mult", 2)) if state == &"kneel" else 1
	var dmg: int = maxi(1, info.damage) * mult
	# R63H begin
	var r63_p1: bool = R63Scope.boss_wh() and phase == 1
	var bar_dmg: int = _r63_p1_chip(dmg) if r63_p1 else dmg  # P1 with the row: a blow chips x0.35, never past the next plate's line
	var dealt: int = health.take(bar_dmg) if bar_dmg > 0 else 0
	hits_taken += 1
	if parts.has(part):
		_last_part_hit = part
	if parts.has(part) and not bool((parts[part] as Dictionary).get("broken", false)):
		var pd: Dictionary = parts[part] as Dictionary
		var keep: int = 1 if (r63_p1 and part == &"turret") else 0  # the critic's P4: the turret stands through P1 (its bolt is a gold beat)
		pd["hp"] = maxi(keep, int(pd["hp"]) - dmg)
		pd["taken"] = int(pd["taken"]) + dmg
		if int(pd["hp"]) <= 0:
			_break_part(part)
	# R63H end
	var us0: int = Time.get_ticks_usec()
	# R58B begin: a hull blow flashes only round its contact (item 1c: the whole-body white read as a cut-out); the turret and the pod flash whole
	if not parts.has(part) and art.has_method(&"hit_flash_at"):
		art.call(&"hit_flash_at", &"hull", info.contact if info.contact != Vector2.ZERO else hull_box.global_rect().get_center())
	else:
		art.call(&"hit_flash", part if parts.has(part) else &"hull")
	# R58B end
	if HitFeedback.on():
		HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"no_number": true})
	else:
		add_hitstop(maxi(2, info.hitstop_f))
	_perf_note("a blow's feedback (%s)" % String(part), us0)
	_check_lines()
	return true


func feedback_weight() -> StringName:
	return &"boss"


func feedback_flash(_tail: int, _gold: bool) -> void:
	pass  # the part's own flash is art.hit_flash (called in _take_blow): one part flashes, not the whole machine


func feedback_jitter_target() -> Node2D:
	return art


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_worm"


func _break_part(id: StringName) -> void:
	if not parts.has(id) or bool((parts[id] as Dictionary).get("broken", false)):
		return
	(parts[id] as Dictionary)["broken"] = true
	(parts[id] as Dictionary)["hp"] = 0
	if id == &"turret":
		turret_box.enabled = false
	elif id == &"pod":
		pod_box.enabled = false
	art.call(&"break_part", id)
	if state == &"move" and StringName(String(move_data(move_id).get("owner", ""))) == id:
		for sh: Node2D in _live_shots():
			sh.queue_free()
		_end_move()  # the part's move ends on the break tick (F4): its live rects and shots go
	add_hitstop(int(data().get("break_flash_f", 6)))
	Events.camera_shake.emit(2, 8)
	if is_inside_tree():
		SoundCues.play_id(get_tree(), StringName(String(data().get("break_sound", "enemy_ox_slam"))), -2.0)  # the part-break's sound (ANSWERS 6: a part-break flash AND sound; an existing event, the mute holds)
	part_broken.emit(id)


## The HP lines (section 3) on the PHASE LAYER (R57Phase, ported from godot-statecharts: guarded transitions in a region beside the move layer): P2 at 60 % (the
## part he hit LAST breaks if none has), P3 at 25 % (the shed; it waits for a running move), the plea at 1 HP. Checked on every blow (a line a blow crosses is
## taken on that blow) and every tick; a big blow takes them in order, so every phase is announced.
var phase_layer: R57Phase = null


func _build_phase_layer() -> void:
	var lines: Array = data().get("phase_lines", [0.6, 0.25]) as Array
	phase_layer = R57Phase.new(&"p1")
	phase_layer.add(&"p1", &"p2", func() -> bool: return hp_ratio() <= float(lines[0]))
	phase_layer.add(&"p2", &"p3", func() -> bool: return hp_ratio() <= float(lines[1]))
	phase_layer.add(&"p3", &"plea", func() -> bool: return health.hp <= int(data().get("plea_hp", 1)))
	phase_layer.entered = _on_phase_entered


func _check_lines() -> void:
	if phase_layer == null:
		_build_phase_layer()
	for i: int in 4:
		if not phase_layer.step():
			break


func _on_phase_entered(to: StringName, _from: StringName) -> void:
	match to:
		&"p2":
			phase = 2
			_phase_moves = 0
			_phase_uses.clear()
			if broken_parts().is_empty():
				_break_part(_last_part_hit if _last_part_hit != &"" else &"turret")
			phase_changed.emit(2)
			Events.boss_phase.emit(self, 2)
		&"p3":
			phase = 3
			_phase_moves = 0
			_phase_uses.clear()
			phase_changed.emit(3)
			Events.boss_phase.emit(self, 3)
			if state != &"move":
				_begin_shed()
			else:
				_shed_pending = true
		&"plea":
			if state != &"plea":
				_begin_plea()


var _shed_pending: bool = false
var _last_part_hit: StringName = &""


func _begin_shed() -> void:
	_shed_pending = false
	set_state(&"shed")
	_pose(&"shed")
	for k: Variant in parts.keys():
		(parts[k] as Dictionary)["broken"] = true
	art.call(&"break_part", &"armour")
	part_broken.emit(&"armour")
	Events.camera_shake.emit(3, 10)
	if is_inside_tree():
		SoundCues.play_id(get_tree(), StringName(String(data().get("break_sound", "enemy_ox_slam"))), 0.0)


func _tick_shed() -> void:
	_pose(&"shed")
	if state_f >= int(data().get("shed_f", 60)):
		set_state(&"idle")
		gap_f = 30


func _begin_kneel(f: int) -> void:
	move_id = &""
	mv = {}
	for k: StringName in [&"plate", &"barrel"]:
		art.call(&"set_glow", k, &"off")
	art.call(&"set_blade", false)
	set_state(&"kneel")
	kneel_f = f
	_pose(&"kneel")
	art.call(&"set_glow", &"vents", &"amber")
	Events.boss_punish.emit(self, true)


func _tick_kneel() -> void:
	_pose(&"kneel" if kneel_f > 20 else &"kneel_rise")
	kneel_f -= 1
	if kneel_f <= 0:
		Events.boss_punish.emit(self, false)
		art.call(&"set_glow", &"vents", &"off")
		set_state(&"idle")
		var gs: Array = data().get("gap_f", [64, 52, 44]) as Array
		gap_f = int(gs[clampi(phase - 1, 0, gs.size() - 1)])
		if _shed_pending:
			_begin_shed()


# ------------------------------------------------------------------ the end: the plea (kill or spare), the death
func plea_pos() -> Vector2:
	return global_position + Vector2(0.0, -40.0)


func _begin_plea() -> void:
	_clear_hazards()
	# R61B begin
	if R61Scope.no_choice():
		move_id = &""
		_begin_kill()  # Run 61 B (N22, SNOW BOSS > R61 NO CHOICE): no plea at all (no plea state, no plea pose): its own death
		return
	# R61B end
	set_state(&"plea")
	hold_f = 0
	move_id = &""
	_pose(&"plea")  # D's plea (01:42): the nose to the floor, the hull tipped about the rear hips (the punish kneel stays `kneel`)
	art.call(&"set_dim", 0.3)


func _tick_plea() -> void:
	_pose(&"plea")
	hold_f = BossChoice.spare_tick(hero, plea_pos(), hold_f, data())
	if BossChoice.spared(hold_f, data()):
		_begin_spare()


func _begin_kill() -> void:
	set_state(&"kill")
	# R63H begin
	R63BKillBeat.play(self, &"machine")  # lane B's B6 kill beat (hit-stop, the smash zoom, ichor rain, then G's card); null with the row OFF
	# R63H end
	art.call(&"set_glow", &"eye", &"off")  # the dead machine's cab slit and lamp go dark on the killing blow
	for hb: Hurtbox in [hull_box, turret_box, pod_box]:
		hb.enabled = false
	if BossDeath.on():
		_death = BossDeath.begin(self, &"r57_boss", hero)
		_death.control_returned.connect(_death_over)
		_kill_freeze = int(_death.cfg.get("freeze_f", 14))
		return
	Events.camera_shake.emit(4, 12)


func clear_hazards_for_death() -> void:
	_clear_hazards()


func _clear_hazards() -> void:
	_marks.clear()


func _exit_tree() -> void:
	if _death != null:
		_death.release()
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)
	if Events.parried.is_connected(_on_parried_evt):
		Events.parried.disconnect(_on_parried_evt)


func _death_over() -> void:
	if _kill_over:
		return
	_kill_over = true
	result = &"killed"
	fight_ended.emit(&"killed")


func _tick_kill() -> void:
	if _death == null:
		_pose(&"wreck")  # the collapse plays from its first drawing
		art.call(&"set_dim", 0.5)
		if state_f >= int(data().get("kill_f", 100)):
			set_state(&"done")
			result = &"killed"
			fight_ended.emit(&"killed")
		return
	if _kill_freeze > 0:
		_kill_freeze -= 1
		return
	_death.tick()
	var pz: int = _death.pose_index()
	_pose(&"plea" if pz <= 1 else &"wreck")  # D's wreck collapses from the plea (its clock from 0: _pose resets it)
	art.call(&"set_dim", 0.0 if pz == 0 else (0.3 if pz == 1 else 0.5))  # never a black silhouette: the burnt wreck keeps its drawing (the lead 02:41)
	if _death.gone:
		# a machine leaves a WRECK, not Ichor smoke: BossDeath's freeze, flash, shake, Ichor burst and the hero's lock stay; its dither is not applied: the burnt
		# wreck (D's last `wreck` drawing) stays where it fell until he leaves (a re-entry shows it again: set_done)
		set_state(&"done")
		result = &"killed"
		pose_t = 999
		_death_over()


func _begin_spare() -> void:
	set_state(&"spare")
	for hb: Hurtbox in [hull_box, turret_box, pod_box]:
		hb.enabled = false


func _tick_spare() -> void:
	_pose(&"plea")
	art.call(&"set_dim", 0.4)
	if state_f >= int(data().get("spare_f", 120)):
		set_state(&"done")
		result = &"spared"
		fight_ended.emit(&"spared")


# ------------------------------------------------------------------ the solid hull (BOSS_DESIGN section 1: he never stands inside its drawn pixels; no perch on its roof)
func hull_rect_world() -> Rect2:
	return lrect(-74.0, -118.0 + _hull_dy(), 148.0, 50.0)


## Each tick: the hull's body follows its pose; a hero it moved into is put out past its nearer edge (no damage); a hero on its roof is bucked off after 20 ticks.
func _keep_hero_out() -> void:
	var live: bool = started and state not in [&"dormant", &"kill", &"spare", &"done"]
	collision_layer = Actor.L_ENEMY if live else 0
	hull_body.position = Vector2(0.0, -93.0 + _hull_dy())
	if hero == null or not live:
		roof_f = 0
		return
	shove_hero_out()
	var hr: Rect2 = hull_rect_world()
	var feet: float = hero.global_position.y
	var on_roof: bool = feet >= hr.position.y - 8.0 and feet <= hr.position.y + 4.0 and absf(hero.global_position.x - hr.get_center().x) <= hr.size.x * 0.5 + 6.0 and hero.velocity.y >= -1.0
	roof_f = roof_f + 1 if on_roof else 0
	if roof_f >= 1:
		# nobody rides the machine (no perch it cannot reach): it bucks him off its nearer side at once: he slides 20 px a tick (no damage) and is thrown down; a
		# hero dropped on the roof is on the floor inside 30 ticks in every pose (tests/r57_w_arena_test)
		if roof_f == 1:
			_roof_to = _roof_landing(hr)
		var side: float = signf(_roof_to - hero.global_position.x)
		if absf(_roof_to - hero.global_position.x) > 0.5:
			hero.global_position.x = move_toward(hero.global_position.x, _roof_to, 20.0)
		hero.velocity = Vector2(0.0, maxf(hero.velocity.y, 240.0))  # thrown down off the edge, not floating off it
		if roof_f == 1:
			Events.camera_shake.emit(1, 4)


var _roof_to: float = 0.0


## Where the roof's throw puts him: just past the nearer edge of the hull whose landing is clear of every pile (the lead's 03:45 note: the throw landed him on pile C,
## where the sweep could reach him); both sides on a pile: past that pile's far end.
func _roof_landing(hr: Rect2) -> float:
	var near: float = -1.0 if hero.global_position.x < hr.get_center().x else 1.0
	for side: float in [near, -near]:
		var x: float = (hr.position.x - 14.0) if side < 0.0 else (hr.end.x + 14.0)
		if not _on_pile(x):
			return clampf(x, trench.x + 12.0, trench.y - 12.0)
	var x2: float = (hr.position.x - 14.0) if near < 0.0 else (hr.end.x + 14.0)
	for p: EyePile in _piles():
		if x2 >= p.x0 - 8.0 and x2 <= p.x1 + 8.0:
			x2 = (p.x0 - 12.0) if near < 0.0 else (p.x1 + 12.0)
	return clampf(x2, trench.x + 12.0, trench.y - 12.0)


func _on_pile(x: float) -> bool:
	for p: EyePile in _piles():
		if x >= p.x0 - 8.0 and x <= p.x1 + 8.0 and p.top_y() < floor_y - 1.0:
			return true
	return false


## A hero whose body is inside the drawn hull is put out past its nearest edge (no damage). The boss calls it each tick; the arena too (the arena is never
## hit-stopped, so a hero who walks into a frozen boss is out by the next frame).
func shove_hero_out() -> void:
	if hero == null or not started or state in [&"dormant", &"kill", &"spare", &"done"]:
		return
	var hr: Rect2 = hull_rect_world()
	var body: Rect2 = hero_body()
	var over: Rect2 = hr.intersection(body)
	if over.get_area() > 4.0:
		var to_left: float = body.end.x - hr.position.x
		var to_right: float = hr.end.x - body.position.x
		var to_up: float = body.end.y - hr.position.y
		var to_down: float = hr.end.y - body.position.y
		var m: float = minf(minf(to_left, to_right), minf(to_up, to_down))
		if m == to_up:
			hero.global_position.y -= to_up
		elif m == to_down and hero.global_position.y + to_down <= floor_y:
			hero.global_position.y += to_down
		elif m == to_left:
			hero.global_position.x -= to_left
		else:
			hero.global_position.x += to_right


# ------------------------------------------------------------------ hurtboxes (the size block's drawn boxes, mirrored by facing)
## How far the hull sits below its `stand` height now (the same numbers the stand-in draws; D's "pose_offsets" replace them when present).
func _hull_dy() -> float:
	match pose_id:
		&"brace":
			return 6.0
		&"coil":
			return 12.0
		&"kneel", &"plea":
			return 7.0
		&"squat":
			return 64.0 if (state == &"move" and move_id == &"belly_drop" and move_t >= int(move_data(&"belly_drop").get("tell_f", 46))) else minf(16.0, float(move_t) * 16.0 / 46.0)
	return 0.0


func _box(a: Array, dy: float) -> Rect2:
	var r: Rect2 = Rect2(float(a[0]), float(a[1]) + dy, float(a[2]), float(a[3]))
	if facing < 0:
		r.position.x = -r.position.x - r.size.x
	return r


func _place_boxes() -> void:
	var dy: float = _hull_dy()
	var hull: Array = data().get("hull_rect", [-80, -116, 160, 56]) as Array
	var legs: Array = data().get("legs_rect", [-60, -66, 120, 66]) as Array
	var hr: Rect2 = _box(hull, dy).merge(_box(legs, 0.0))
	hull_box.rect = hr
	var pd: Dictionary = data().get("parts", {}) as Dictionary
	turret_box.rect = _box((pd.get("turret", {}) as Dictionary).get("rect", [-22, -146, 36, 30]) as Array, dy)
	pod_box.rect = _box((pd.get("pod", {}) as Dictionary).get("rect", [-72, -132, 32, 28]) as Array, dy)
	var live: bool = started and state not in [&"dormant", &"kill", &"spare", &"done"]
	turret_box.enabled = live and not bool((parts.get(&"turret", {}) as Dictionary).get("broken", true))
	pod_box.enabled = live and not bool((parts.get(&"pod", {}) as Dictionary).get("broken", true))
	hull_box.enabled = live


# ------------------------------------------------------------------ the danger marks (the kept mark language: R42Enemies.draw_reach's solid ink-backed ground
# line with posts for every floor mark, an ordered-dither fill (whole pixels, alpha 0 / 255) for a live wave or column, outlines for the cone and the frozen
# line, solid crimson-magenta for the beam; gold only on a parry beat; never a box over a drawn body strike; never dotted)
const FLOOR_SHAPES: Array[StringName] = [&"stripe", &"rings", &"foot", &"belly", &"landing", &"landing_wave", &"fan_spot", &"kick", &"backing", &"sweep"]  # R58B: + sweep (the under sweep's lane)


func _dither(rr: Rect2, col: Color) -> void:
	fx.draw_rect(Rect2(rr.position - Vector2.ONE, rr.size + Vector2(2.0, 2.0)), INK, false, 1.0)
	var x0: int = int(rr.position.x)
	var y0: int = int(rr.position.y)
	for yy: int in int(rr.size.y):
		for xx: int in int(rr.size.x):
			if (x0 + xx + y0 + yy) % 2 == 0:
				fx.draw_rect(Rect2(float(x0 + xx), float(y0 + yy), 1.0, 1.0), col)


func _draw_fx() -> void:
	if _warm_t >= 1 and _warm_t <= 3:
		var y: float = floor_y + 40.0  # under the floor line, in the ground band: drawn once so the first real mark draws nothing new
		fx.draw_colored_polygon(PackedVector2Array([Vector2(global_position.x, y), Vector2(global_position.x + 1.0, y), Vector2(global_position.x, y + 1.0)]), INK)
		fx.draw_polyline(PackedVector2Array([Vector2(global_position.x, y), Vector2(global_position.x + 1.0, y)]), INK, 1.0)
		fx.draw_rect(Rect2(global_position.x, y, 1.0, 1.0), INK)
	for m: Dictionary in _marks:
		var r: Rect2 = m["rect"] as Rect2
		var gold: bool = m["kind"] == &"gold"
		var live: bool = m["stage"] == &"live"
		var shape: StringName = m["shape"] as StringName
		var edge: Color = (GOLD_HOT if live else GOLD_MID) if gold else (RED_HOT if live else RED_MID)
		if m.has("poly"):
			var pts: PackedVector2Array = PackedVector2Array()
			for q: Vector2 in (m["poly"] as PackedVector2Array):
				pts.append(q.round())
			if live:
				# R58B begin: the beam drawn with a ramp and edges, not one flat fill (the critic's 5th worst: "a flat pink bar"): a mid-red body, a hot core
				# along its axis (still the brightest thing), an ink outline
				if pts.size() == 4:
					fx.draw_colored_polygon(pts, RED_MID)
					var ca: Vector2 = (pts[0] + pts[3]) * 0.5
					var cb: Vector2 = (pts[1] + pts[2]) * 0.5
					var core: PackedVector2Array = PackedVector2Array([(ca + (pts[0] - ca) * 0.45).round(), (cb + (pts[1] - cb) * 0.45).round(), (cb + (pts[2] - cb) * 0.45).round(), (ca + (pts[3] - ca) * 0.45).round()])
					fx.draw_colored_polygon(core, RED_HOT)
					var ring: PackedVector2Array = pts.duplicate()
					ring.append(pts[0])
					fx.draw_polyline(ring, INK, 1.0)
					continue
				# R58B end
				fx.draw_colored_polygon(pts, RED_HOT)  # the beam / the jet: a solid crimson-magenta shape, the brightest thing
			else:
				pts.append(pts[0])
				fx.draw_polyline(pts, edge, 1.0)  # the cone / the frozen line: its outline
			continue
		# R63H begin
		if live and shape == &"plate" and R63Scope.boss_wh():
			_r63_draw_streak(r, gold)  # B3 (A's film: the ram read as "a pasted block"): the charge's drawn streaks over the blade, the gold end in gold
		# R63H end
		if live and bool(m.get("body", false)):
			continue  # the drawn blade, foot or hull IS the danger: no box over the drawing
		var rr: Rect2 = Rect2(r.position.round(), r.size.round())
		# R63H begin
		if live and shape == &"landing" and rr.size.x <= 17.0 and R63Scope.boss_wh():
			_r63_draw_crest(rr, edge, int(m.get("ring", 1)))  # B3: the big rings' bodies and crests (A's drawings by name when they exist, else hand pixels)
			continue
		if shape == &"lead_mark" and R63Scope.boss_wh():  # the lead shot's floor bracket (where he is going): an ink-edged crimson base and two uprights
			fx.draw_rect(Rect2(rr.position.x - 1.0, rr.position.y - 1.0, rr.size.x + 2.0, rr.size.y + 2.0), INK)
			fx.draw_rect(rr, edge)
			for ux: float in [rr.position.x, rr.end.x - 2.0]:
				fx.draw_rect(Rect2(ux - 1.0, rr.position.y - 11.0, 4.0, 11.0), INK)
				fx.draw_rect(Rect2(ux, rr.position.y - 10.0, 2.0, 10.0), edge)
			continue
		if live and not gold and R63Scope.boss_wh() and ResourceLoader.exists(R63_MARKS):
			var art_marks: GDScript = load(R63_MARKS) as GDScript  # B3 (A's film: "small checkered magenta boxes"): lane D's drawn live marks, by path
			if art_marks != null and bool(art_marks.call(&"draw_mark", fx, m, tick)):
				continue
		# R63H end
		if live and shape in [&"foot", &"kick", &"landing", &"landing_wave", &"rings", &"fan_spot", &"column", &"sweep"]:  # R58B: + sweep
			_dither(rr, edge)  # a live wave, landing or column: dithered crimson-magenta in an ink line
			continue
		if shape in FLOOR_SHAPES:
			if rr.size.x <= 4.0:
				fx.draw_rect(Rect2(rr.position.x - 1.0, rr.position.y - 1.0, rr.size.x + 2.0, rr.size.y + 2.0), INK)  # the stop line's upright bar
				fx.draw_rect(rr, edge)
				continue
			fx.draw_set_transform(Vector2(0.0, rr.end.y))
			R42Enemies.draw_reach(fx, rr.position.x, rr.end.x, live or gold, 7 if shape != &"belly" else 10, gold)
			fx.draw_set_transform(Vector2.ZERO)
			continue
		if shape == &"glint":
			fx.draw_rect(Rect2(rr.position - Vector2.ONE, rr.size + Vector2(2.0, 2.0)), INK)
			fx.draw_rect(rr, edge)
			fx.draw_rect(Rect2(rr.get_center() - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), GOLD_HOT if gold else RED_HOT)
			continue
		if shape == &"column":
			for x: float in [rr.position.x, rr.end.x - 2.0]:  # the column's two edges, solid, ink-backed (never a box)
				fx.draw_rect(Rect2(x - 1.0, rr.position.y, 4.0, rr.size.y), INK)
				fx.draw_rect(Rect2(x, rr.position.y, 2.0, rr.size.y), edge)
			continue
	if state == &"plea":
		BossChoice.prompts(fx, plea_pos() + Vector2(-40.0, -110.0), data())
