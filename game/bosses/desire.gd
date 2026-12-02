class_name Desire
extends Actor
## Desire, the villain (Night 02 B3, Run 03 B2: two phases, gold not purple). Calm, hovering, white hair, an incomplete gold halo; attacks
## and a signature, every one built from a pixelfx effect and a pose table (data/anim/boss_desire_*.json, tools/boss_art/desire_rig.mjs).
## RUN 03 (docs/design/BOSS_RULES.md): PHASE 1 on the ground behind a holy shield (favours PARRY): hits clink. Each perfect parry of a gold
## blow (the teleport strike, the feathers; a Brooch reflect fires the same Events.parried) or a reflected feather cracks it; 3 cracks break
## it and open a damage window (F2, 4 s), then it comes back. At the phase HP share she STOPS TIME, rises on small gold wings, her halo
## completes, and PHASE 2 in the air (favours double jump, grapple, glide): low columns and a sunburst sweep the floor, halo-shard anchors
## hang in the air (GrappleRing), ranged hits do 50 %, a close melee hit knocks her to the floor for a stagger. A BossDirector picks
## her attacks (weights in F2). The Night 02 fight is one F2 switch away (NEW FIGHT off).
##   Teleport strike  (gold now) she blinks out (arcane/blink-out), is gone, steps out of the air behind you (blink-in) and thrusts a palm of
##                    light (moves/holy-smite). Parry it (perfect: a crack) or dodge it.
##   Feather fan      (gold) five feathers fan out (holy/feather-burst). A perfect parry sends one straight back at her for a lot.
##   Halo pillars     (red) the halo flares, red rings close in on the floor where you stand, columns of light stand (holy/holy-pillar).
##   Columns, Sunburst (red, phase 2) low columns of light along the floor; a sweep of sunburst pulses (holy/sunburst) along the floor.
##   Time stop        (the signature, arcane/time-stop) the screen freezes: every actor but the hero is held in hit-stop, her feathers and
##                    pillars and the hero's own shots stand still (never Engine.time_scale), gold sigils appear on the floor. You get ONE
##                    free move: time runs again after your first attack or dash, or after 1.5 s, and then the sigils go off.
## States (Actor.state): intro, idle, attack, stop_in, stop_hold, stop_out, hurt, exposed (the window), transition, stagger, withdraw, done.
## No kill and no spare tonight: at 0 health she bows, spreads her arms and withdraws in a blink (Events.boss_defeated(self, &"defeated")).
## All frame data is data/bosses/desire.json through DesireMoves and the BossRunner (a MoveRunner); numbers are F2 rows (DESIRE tab).

signal fight_started()
signal fight_over(result: StringName)
signal time_stopped(active: bool)

const BODY_RECT: Rect2 = Rect2(-14, -80, 28, 76)

var hero: Hero = null
var health: Health = Health.new()
var hurtbox: Hurtbox = Hurtbox.new()
var hitbox: Hitbox = Hitbox.new()
var runner: BossRunner = BossRunner.new()
var visual: DesireVisual = DesireVisual.new()
var halo_light: BandedLight = null  ## her halo is a light: a banded gold pool that brightens when a blow is coming and when she holds time
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var bounds: Vector2 = Vector2(-100000.0, 100000.0)  ## the x range she may stand in (the arena sets it)
var intro_f: int = 90  ## frames before the fight starts
var gap_f: int = 60
var last_attack: StringName = &""
var attack_id: StringName = &""
var forced_next: StringName = &""  ## tests / the arena: the next attack to start
var forced_queue: Array[StringName] = []  ## tapes: attacks to start one after another (then she chooses by herself)
var attacks_started: Dictionary[StringName, int] = {}
var started: bool = false
var result: StringName = &""
var hits_taken: int = 0
var reflects_taken: int = 0
var stops_done: int = 0
var time_is_stopped: bool = false
var stop_f: int = 0  ## frames the current stop has lasted
var _hero_state_seen: StringName = &""  ## the hero's state last tick of a stop (entering a dash or an attack ends the stop)
var stop_gap_f: int = 0  ## frames since the last time stop ended (or the fight began)
var stop_thresholds_done: Array[float] = []
var sigils: Array[DesireHazards.Sigil] = []
var teleports: int = 0
var hurt_left: int = 0
var forced_stop: bool = false  ## tests: start a stop at the next idle
var fan_landed: bool = false  ## Night 02 B5: one feather of a fan has hurt the hero; the rest of that fan pass through him (a point-blank fan took all 5 hit points)

# Run 03 B2
var phase: int = 1
var shield_up: bool = false
var shield_cracks: int = 0
var shield_breaks: int = 0
var shield_blocks: int = 0  ## blows the shield stopped
var window_f: int = 0  ## frames of the damage window left (state exposed)
var staggers: int = 0
var transitions: int = 0
var director: BossDirector = BossDirector.new()
var shield: DesireShield = DesireShield.new()
var air: DesireAirVisual = DesireAirVisual.new()
var anchors: Array[DesireAnchor] = []
var ranged_hits: int = 0
var last_ranged_dealt: int = 0
var frame_n: int = 0
var floor_y: float = 0.0  ## the floor she started on (phase 2 floats above it)
var air_bounds: Vector2 = Vector2(-100000.0, 100000.0)  ## phase 2: the x range she keeps to (the anchors hang round it)
var stagger_cd: int = 0
var started_f: int = 0  ## frame_n when the fight began / when phase 2 began (the fight bot reports the seconds between)
var p2_f: int = -1
var start_in_phase2: bool = false  ## tapes and tests (the arena's tape key desire_phase2) and the F2 row START IN PHASE 2

var _fy: float = 0.0  ## the exact y
var _crack_cd: int = 0
var _clink_cd: int = 0
var _last_hero_hit_f: int = -100000
var _stagger_left: int = 0
var poise: Poise = null  ## Run 11 lane C: finishers and specials fill it while she is open; full = the punish window (F2 R11 BOSS POISE)
var poise_breaks: int = 0
var _fx: float = 0.0  ## the exact x (the node sits on its whole-pixel rounding)
var _end_f: int = 0
var _paused: Array[Node] = []


func _ready() -> void:
	DesireMoves.register_f2()
	BossRunner.register_f2()
	DesireVisual.load_assets()
	director.register_f2(DesireMoves.TAB, &"desire", DesireMoves.director_table())
	director.rng = rng
	add_to_group(&"bosses")
	add_to_group(&"desire")
	collision_layer = 0
	collision_mask = 0
	facing = -1
	rng.seed = 23
	_fx = position.x
	_fy = position.y
	floor_y = position.y
	health.name = "Health"
	health.max_hp = Chain.desire_hp(int(F2Tunables.get_f(&"desire_hp", float(DesireMoves.data().get("hp", 240)))))  # Run 24 B: x the chain's level multiplier
	add_child(health)
	poise = Poise.new().setup(&"desire", self)
	hurtbox.name = "Hurtbox"
	hurtbox.team = &"enemy"
	hurtbox.rect = BODY_RECT
	hurtbox.layer_bit = Actor.L_ENEMY_HURT
	hurtbox.actor = self
	hurtbox.on_hit = _on_hit
	add_child(hurtbox)
	hitbox.name = "Hitbox"
	hitbox.team = &"enemy"
	add_child(hitbox)
	add_child(visual)
	shield.name = "Shield"
	add_child(shield)
	air.visual = visual
	add_child(air)
	halo_light = BandedLight.make(60, 3, Color("fff0c8"), 0.45)
	halo_light.name = "HaloLight"
	halo_light.enabled = false  # Run 16 A: never lit (see _halo_tick)
	halo_light.energy = 0.0
	halo_light.base_energy = 0.0
	halo_light.position = Vector2(-1.0, -76.0)
	add_child(halo_light)
	runner.actor = self
	runner.hitbox = hitbox
	runner.team = &"enemy"
	runner.socket_cb = visual.socket
	runner.drawing_cb = visual.show_drawing
	runner.release_cb = visual.release
	runner.has_anim_cb = visual.has_anim
	runner.tickmap_cb = visual.tickmap
	runner.finished.connect(_on_attack_finished)
	runner.exited.connect(_on_attack_exited)
	visual.anim_finished.connect(_on_anim_finished)
	Events.parried.connect(_on_hero_parried)
	Events.hero_hurt.connect(_on_hero_hurt)
	set_state(&"intro")
	visual.play(&"appear" if intro_f > 0 else &"idle")
	HitFeedback.draw_under_hero.call_deferred(self)  # Run 11 lane C (critic b1): the hero is drawn above Desire
	if has_node(^"/root/Bridge"):
		get_node(^"/root/Bridge").call("watch", self)


func _exit_tree() -> void:
	if time_is_stopped:
		_set_world_frozen(false)
	if Events.parried.is_connected(_on_hero_parried):
		Events.parried.disconnect(_on_hero_parried)
	if Events.hero_hurt.is_connected(_on_hero_hurt):
		Events.hero_hurt.disconnect(_on_hero_hurt)
	for a: DesireAnchor in anchors:
		if is_instance_valid(a):
			a.queue_free()
	anchors.clear()


## What starts when the fight starts (Run 13 A: the finale uses Music.cue instead).
func _fight_music() -> void:
	GameState.music_cue.emit(&"desire_fight")


func _find_hero() -> void:
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group(&"hero") as Hero


func hp_ratio() -> float:
	return float(health.hp) / float(maxi(1, health.max_hp))


## Her body rect now, global (the parried feather checks this).
func body_rect() -> Rect2:
	return Rect2(global_position + BODY_RECT.position, BODY_RECT.size)


# ------------------------------------------------------------------ the tick
func _tick() -> void:
	_find_hero()
	_sync_f2()
	state_f += 1
	frame_n += 1
	_crack_cd = maxi(0, _crack_cd - 1)
	_clink_cd = maxi(0, _clink_cd - 1)
	stagger_cd = maxi(0, stagger_cd - 1)
	visual.tick()
	poise.tick()
	shield.tick()
	air.tick()
	_halo_tick()
	if hero != null and started and state != &"done":
		director.observe(hero.global_position.x)
	if hurt_left > 0 and state != &"hurt":
		hurt_left = 0
	match state:
		&"intro":
			if state_f >= intro_f:
				started = true
				started_f = frame_n
				fight_started.emit()
				_fight_music()
				if DesireMoves.new_fight():
					if start_in_phase2 or F2Tunables.get_b(&"desire_start_p2", false):
						enter_phase2_now()
					else:
						_raise_shield(false)
				_enter_idle(30)
			elif state_f == 12:
				visual.play(&"idle")
		&"idle":
			stop_gap_f += 1
			_tick_idle()
		&"attack":
			stop_gap_f += 1
			if runner.running:
				_face_commit()
				runner.tick()
				_attack_events()
		&"stop_in":
			if state_f >= int(DesireMoves.stop_json().get("in_f", 30)):
				_begin_stop_hold()
		&"stop_hold":
			_tick_stop_hold()
		&"stop_out":
			if state_f >= int(DesireMoves.stop_json().get("out_f", 20)):
				visual.play(&"idle")
				# Night 02 B5: the sigils go off 54 f after time runs again and the column holds 14 f: her next blow waits until they are
				# gone (the bot found a pillar fan landing on the same floor as the sigils, a blow nobody could read)
				_enter_idle(maxi(24, roundi(F2Tunables.get_f(&"desire_sigil_tell", float(DesireMoves.stop_json().get("sigil_tell_f", 54))) + F2Tunables.get_f(&"desire_stop_wait", 30.0))))
		&"hurt":
			hurt_left -= 1
			if hurt_left <= 0:
				visual.play(&"idle")
				_enter_idle(30)
		&"exposed":
			window_f -= 1
			if window_f <= 0:
				_shield_return()
		&"transition":
			_tick_transition()
		&"stagger":
			_tick_stagger()
		&"withdraw":
			_tick_withdraw()
		_:
			pass
	_snap()


## Three flat steps (never a smooth swell): resting, a blow is coming (the tell), time held.
func _halo_tick() -> void:
	# Run 16 A (the lead, the Build 2 and 3 critics: a round pool of light behind its halo, a hard fail twice; GG: no ball or bubble shape on
	# Desire, ever): the halo LIGHT is off for good. The arc drawn on its sheet and that arc's gold or crimson on the glow layer are the tell.
	halo_light.enabled = false
	halo_light.base_energy = 0.0
	halo_light.energy = 0.0


func _snap() -> void:
	global_position.x = roundf(_fx)
	global_position.y = roundf(_fy)


func _sync_f2() -> void:
	if state_f % 15 != 0:
		return
	var hp_f2: int = Chain.desire_hp(int(F2Tunables.get_f(&"desire_hp", float(DesireMoves.data().get("hp", 240)))))  # Run 24 B: the same multiplier as _ready
	if hp_f2 != health.max_hp and state != &"done":
		var k: float = float(hp_f2) / float(maxi(1, health.max_hp))
		health.max_hp = hp_f2
		health.hp = clampi(roundi(float(health.hp) * k), 1, hp_f2)


func _face_hero() -> void:
	if hero == null:
		return
	var dx: float = hero.global_position.x - global_position.x
	if absf(dx) > 2.0:
		facing = 1 if dx > 0.0 else -1
	visual.set_flipped(facing < 0)


func _face_commit() -> void:
	visual.set_flipped(facing < 0)


# ------------------------------------------------------------------ idle: drift, wait, choose
## Run 15 C (tiny edit in lane A's file; lane B, T4 "only her wings at t0-30"): the beats frame a boss on this point. Her Run 15 body is anchored at
## its lowest point and stands about 100 px tall, so framing her feet (the old 72 px body's fine choice) cut her body out of the 2x smash and left
## her rags. On the new body the camera frames her chest.
func beat_focus() -> Vector2:
	if visual != null and DesireVisual.is_r15():
		return visual.socket(&"chest")
	return global_position


func _enter_idle(gap: int) -> void:
	set_state(&"idle")
	gap_f = pace_gap(gap)
	hitbox.deactivate()
	hurtbox.enabled = true
	visual.set_tell(&"")


func _tick_idle() -> void:
	if hero == null:
		return
	_face_hero()
	if not F2Tunables.get_b(&"desire_ai", true) or hero.global_position.distance_to(global_position) > 1400.0:
		_play_loop(&"idle")
		return
	if _want_stop():
		begin_stop()
		return
	var dist: float = absf(hero.global_position.x - global_position.x)
	var step: float = float(DesireMoves.data().get("walk_px_f", 1.1))
	if phase == 2:
		_hover_follow()
	if dist > 230.0 and gap_f > 0:
		_move(float(facing) * step)
		_play_loop(&"drift")
	elif dist < 90.0 and gap_f > 0 and phase == 1:  # in the air she does not back away: a hero who got to her has earned the hit
		_move(-float(facing) * step * 0.9)
		_play_loop(&"drift")
	else:
		_play_loop(&"idle")
	if gap_f > 0:
		gap_f -= 1
		return
	choose_attack()


func _play_loop(a: StringName) -> void:
	if visual.anim != a or visual.driven:
		visual.play(a)


func _move(dx: float) -> void:
	if phase == 2:
		var nx: float = _fx + dx  # outside her air range she only ever drifts back in (no snap)
		if (nx < maxf(bounds.x, air_bounds.x) and dx < 0.0) or (nx > minf(bounds.y, air_bounds.y) and dx > 0.0):
			return
		_fx = nx
	else:
		_fx = clampf(_fx + dx, bounds.x, bounds.y)


## Phase 2: she holds her height (F2 HOVER HEIGHT) with a one-pixel breath.
func _hover_follow() -> void:
	var want: float = floor_y - F2Tunables.get_f(&"desire_hover_px", float(DesireMoves.phase2_json().get("hover_px", 124)))
	_fy = want + (1.0 if (frame_n / 30) % 2 == 0 else 0.0)


## True when it is time for the signature: the first one after `first_f`, then every `every_f`, and once at each health threshold.
func _want_stop() -> bool:
	if not F2Tunables.get_b(&"desire_stop_on", true):
		return false
	if phase == 2:
		return false  # the transition was her stop: phase 2 has its own floor attacks
	if forced_stop:
		return true
	var st: Dictionary = DesireMoves.stop_json()
	var every: int = roundi(F2Tunables.get_f(&"desire_stop_every_s", float(st.get("every_f", 1500)) / 60.0) * 60.0)
	if stops_done == 0 and stop_gap_f >= int(st.get("first_f", 420)):
		return true
	if stop_gap_f >= every:
		return true
	for th_var: Variant in (st.get("at", []) as Array) if not DesireMoves.new_fight() else []:  # the new fight has its phase change instead of health-share stops
		var th: float = float(th_var)
		if hp_ratio() <= th and not stop_thresholds_done.has(th):
			stop_thresholds_done.append(th)
			return true
	return false


## Pick and start the next attack: the forced one, else one her distance allows that is not the last.
func choose_attack() -> void:
	var d: float = absf(hero.global_position.x - global_position.x) if hero != null else 200.0
	var id: StringName = forced_next
	forced_next = &""
	if id == &"" and not forced_queue.is_empty():
		id = forced_queue.pop_front()
		director.record(id)
	elif id != &"":
		director.record(id)
	if id == &"" and DesireMoves.new_fight() and hero != null:
		var dy: float = hero.global_position.y - (global_position.y - 40.0)
		id = director.pick(phase, d, dy, frame_n - _last_hero_hit_f, hero.is_on_floor())
	if id == &"":
		var ok: Array[StringName] = []
		for c: StringName in [&"tele", &"fan", &"pillars"]:
			var rg: Array = DesireMoves.attack_json(c).get("range_px", [0, 9999])
			if d >= float(rg[0]) and d <= float(rg[1]) and c != last_attack:
				ok.append(c)
		if ok.is_empty():
			ok = [&"tele"]
		id = ok[rng.randi() % ok.size()]
	start_attack(id)


func start_attack(id: StringName) -> void:
	attack_id = id
	attacks_started[id] = int(attacks_started.get(id, 0)) + 1
	_face_hero()
	set_state(&"attack")
	visual.set_tell(&"")
	runner.start(DesireMoves.build(id), facing)


## Frame events of the running attack (what she DOES at a frame; when it happens is the data's).
func _attack_events() -> void:
	if not runner.running:
		return
	var f: int = runner.frame
	var d: AttackData = runner.data
	var j: Dictionary = DesireMoves.attack_json(attack_id)
	var kind: StringName = StringName(String(j.get("kind", "red")))
	# the tell: the halo pulses red-gold (dodge) or bright gold (parry) over the last 24 frames before the blow (F2 BOSS FEEL > TELL LENGTH);
	# the pillars: from the moment their rings close in (their own tell length)
	var tell_len: int = BossRunner.tell_frames()
	if attack_id == &"pillars" or attack_id == &"columns" or attack_id == &"sunburst":
		tell_len = maxi(tell_len, int(F2Tunables.get_f(&"desire_pillar_tell", 36.0)))
	if f == maxi(1, d.startup_f - tell_len) and kind != &"none":  # Run 13 A: the Gale has no blow, so no colour
		visual.set_tell(&"gold" if kind == &"gold" else &"red")
	if f == d.startup_f:
		visual.set_tell(&"")
	match attack_id:
		&"tele":
			_tele_events(f, j)
		&"fan":
			if f == d.startup_f:
				_throw_fan(j)
		&"pillars":
			_pillar_events(f, j)
		&"columns":
			_columns_events(f, j)
		&"sunburst":
			_sunburst_events(f, j)


func _tele_events(f: int, j: Dictionary) -> void:
	var b: Dictionary = j.get("blink", {})
	var out_f: int = int(b.get("out_f", 14))
	var gone_f: int = int(b.get("gone_f", 10))
	if f == 0:
		FxSpawner.spawn_in(get_tree(), &"world_desire_blink_out", visual.socket(&"chest"), facing, 0.0)
	if f == out_f - 4:
		hurtbox.enabled = false  # she is half gone: nothing can hit her until she is back
	if f == out_f:
		_teleport(float(b.get("behind_px", 58)))
	if f == out_f + gone_f:
		FxSpawner.spawn_in(get_tree(), &"world_desire_blink_in", visual.socket(&"chest"), facing, 0.0)
	if f == out_f + gone_f + int(b.get("in_f", 8)) - 2:
		hurtbox.enabled = true
	if f == runner.data.startup_f:
		Events.camera_shake.emit(2, 8)


## She is nowhere: put her behind the hero (the side he is not facing), inside the arena, and turn her to him.
func _teleport(behind_px: float) -> void:
	teleports += 1
	if hero == null:
		return
	var side: float = -float(hero.facing)
	var dest: float = clampf(hero.global_position.x + side * behind_px, bounds.x, bounds.y)
	if absf(dest - hero.global_position.x) < 28.0:  # a wall behind him: the other side
		dest = clampf(hero.global_position.x - side * behind_px, bounds.x, bounds.y)
	_fx = dest
	global_position.x = roundf(_fx)
	facing = 1 if hero.global_position.x >= global_position.x else -1
	runner.facing = facing
	visual.set_flipped(facing < 0)


func _throw_fan(j: Dictionary) -> void:
	var f: Dictionary = j.get("feathers", {})
	var count: int = int(F2Tunables.get_f(&"desire_feather_count", float(f.get("count", 5))))
	var speed: float = F2Tunables.get_f(&"desire_feather_speed", float(f.get("speed_px_f", 2.5)))
	var life: int = int(f.get("life_f", 170))
	var org: Array = f.get("origin", [26, -46])
	var origin: Vector2 = global_position + Vector2(float(facing) * float(org[0]), float(org[1]))
	var aim: float = 0.0
	if hero != null:
		var to: Vector2 = (hero.global_position + Vector2(0.0, -24.0)) - origin
		var lim: float = 45.0 if phase == 2 else 24.0  # from the air she fires down at him (the sheet has angles to 45)
		aim = clampf(rad_to_deg(atan2(to.y, maxf(absf(to.x), 1.0))), -lim, lim)
	fan_landed = false
	var dmg: int = DesireMoves.damage_of(&"fan")
	for i: int in count:
		var off: float = 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5) * 2.0 * 26.0
		DesireHazards.Feather.spawn(get_tree(), origin, facing, aim + off, speed, life, dmg, self)
	MoveRunner.play_sfx(get_tree(), &"sfx_swing_light_02")


func _pillar_events(f: int, j: Dictionary) -> void:
	var p: Dictionary = j.get("pillars", {})
	if f != int(p.get("first_f", 6)) or hero == null:
		return
	var tell: int = int(F2Tunables.get_f(&"desire_pillar_tell", float(p.get("tell_f", 36))))
	var dmg: int = DesireMoves.damage_of(&"pillars")
	var offs: Array = p.get("offsets_px", [0, -78, 78])
	for k: int in int(p.get("count", 3)):
		var x: float = clampf(hero.global_position.x + float(offs[k % offs.size()]), bounds.x - 60.0, bounds.y + 60.0)
		var stacked: bool = false  # Night 02 B5: against a wall two columns clamp to the same spot and would hit twice in one frame
		for q: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			var pq: DesireHazards.Pillar = q as DesireHazards.Pillar
			if pq != null and pq.owner_node == self and pq.age < 4 and absf(pq.global_position.x - x) < 24.0:
				stacked = true
		if stacked:
			continue
		DesireHazards.Pillar.spawn(get_tree(), Vector2(x, global_position.y), self, dmg, tell + k * 4, int(p.get("hold_f", 26)), float(p.get("half", 15)), float(p.get("height", 230)))
	GameState.music_cue.emit(&"desire_pillars")


## Phase 2: low columns of light along the floor round where the hero stands (red rings first), one after another.
func _columns_events(f: int, j: Dictionary) -> void:
	var c: Dictionary = j.get("columns", {})
	if f != int(c.get("first_f", 6)) or hero == null:
		return
	var tell: int = int(F2Tunables.get_f(&"desire_pillar_tell", float(c.get("tell_f", 36))))
	var dmg: int = DesireMoves.damage_of(&"columns")
	var spacing: float = float(c.get("spacing_px", 64))
	var order: Array[int] = [0, -1, 1, -2, 2, -3, 3]
	for k: int in mini(int(c.get("count", 5)), order.size()):
		var x: float = clampf(hero.global_position.x + float(order[k]) * spacing, bounds.x - 60.0, bounds.y + 60.0)
		var stacked: bool = false
		for q: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
			var pq: DesireHazards.Pillar = q as DesireHazards.Pillar
			if pq != null and pq.owner_node == self and pq.age < 4 and absf(pq.global_position.x - x) < 24.0:
				stacked = true
		if stacked:
			continue
		DesireHazards.Pillar.spawn(get_tree(), Vector2(x, floor_y), self, dmg, tell + k * int(c.get("stagger_f", 5)), int(c.get("hold_f", 22)), float(c.get("half", 15)), float(c.get("height", 88)), &"world_desire_column_low")
	GameState.music_cue.emit(&"desire_pillars")


## Phase 2: pulses of a sunburst run along the floor from her side towards the hero (jump them, or be in the air).
func _sunburst_events(f: int, j: Dictionary) -> void:
	var w: Dictionary = j.get("sweep", {})
	if f != int(w.get("first_f", 6)) or hero == null:
		return
	var dir: int = 1 if hero.global_position.x >= global_position.x else -1
	var tell: int = int(F2Tunables.get_f(&"desire_pillar_tell", float(w.get("tell_f", 34))))
	var dmg: int = DesireMoves.damage_of(&"sunburst")
	for k: int in int(w.get("count", 6)):
		var x: float = global_position.x + float(dir) * float(w.get("spacing_px", 52)) * float(k + 1)
		if x < bounds.x - 60.0 or x > bounds.y + 60.0:
			continue
		DesireHazards.SunPulse.spawn(get_tree(), Vector2(x, floor_y), self, dmg, tell + k * int(w.get("step_f", 8)), float(w.get("half", 26)), float(w.get("height", 46)))
	GameState.music_cue.emit(&"desire_pillars")


func _on_attack_finished(_a: AttackData) -> void:
	if state == &"attack":
		last_attack = attack_id
		var gap: Array = DesireMoves.data().get("gap_f", [44, 84])
		var lo: int = int(F2Tunables.get_f(&"desire_gap_min", float(gap[0])))
		var hi: int = maxi(lo, int(F2Tunables.get_f(&"desire_gap_max", float(gap[1]))))
		_enter_idle(lo + rng.randi() % maxi(1, hi - lo + 1))


func _on_attack_exited(_a: AttackData, _at: int) -> void:
	hitbox.deactivate()
	hurtbox.enabled = true
	visual.set_tell(&"")


# ------------------------------------------------------------------ the time stop
## The signature: raise the halo, open the arms, then hold the world still. Callable from tests.
func begin_stop() -> void:
	forced_stop = false
	runner.exit()
	hitbox.deactivate()
	set_state(&"stop_in")
	visual.set_tell(&"")
	visual.play(&"stop_in")
	_face_hero()
	GameState.music_cue.emit(&"desire_stop")


func _begin_stop_hold() -> void:
	_hero_state_seen = hero.state if hero != null else &""
	set_state(&"stop_hold")
	visual.play(&"stop_hold")
	time_is_stopped = true
	stop_f = 0
	stops_done += 1
	_set_world_frozen(true)
	_spawn_sigils()
	Events.time_stop.emit(true)
	time_stopped.emit(true)
	Events.camera_shake.emit(1, 6)


func _tick_stop_hold() -> void:
	stop_f += 1
	_freeze_actors()
	if hero == null:
		return
	var acted: bool = hero.input.enabled and (hero.input.pressed(&"attack_a") or hero.input.pressed(&"attack_b") or hero.input.pressed(&"dash"))
	# a tape or a buffered press can start the move without an edge this very tick: also count the hero ENTERING a dash or an attack
	var st: StringName = hero.state
	if st != _hero_state_seen and (st == &"dash" or st == &"attack"):
		acted = true
	_hero_state_seen = st
	var free: int = roundi(F2Tunables.get_f(&"desire_stop_free_s", float(DesireMoves.stop_json().get("free_max_f", 90)) / 60.0) * 60.0)
	if acted or stop_f >= free:
		end_stop()


## Time runs again: the held world is released, the sigils start their countdown, she snaps her palms shut.
func end_stop() -> void:
	if not time_is_stopped:
		return
	time_is_stopped = false
	_set_world_frozen(false)
	for s: DesireHazards.Sigil in sigils:
		if is_instance_valid(s):
			s.arm()
	sigils.clear()
	stop_gap_f = 0
	Events.time_stop.emit(false)
	time_stopped.emit(false)
	set_state(&"stop_out")
	visual.play(&"stop_out")


## Hold everything but the hero (and her): hazards and the hero's own shots stop ticking (freeze_all), actors go into hit-stop.
func _set_world_frozen(on: bool) -> void:
	if on:
		DesireHazards.freeze_all(get_tree(), true, _paused)
		_freeze_actors()
	else:
		DesireHazards.freeze_all(get_tree(), false, _paused)


## Every actor but the hero and her is held in hit-stop (refreshed each tick of the stop): the Golem, the dummies.
func _freeze_actors() -> void:
	for g: StringName in [&"bosses", &"lit_actor", &"time_stoppable"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if n == self or n is Hero:
				continue
			if n is Actor:
				(n as Actor).add_hitstop(3)


func _spawn_sigils() -> void:
	if hero == null:
		return
	var st: Dictionary = DesireMoves.stop_json()
	var count: int = int(st.get("sigils", 4))
	var spread: float = float(st.get("sigil_spread_px", 150))
	var tell: int = int(F2Tunables.get_f(&"desire_sigil_tell", float(st.get("sigil_tell_f", 54))))
	var dmg: int = DesireMoves.damage_of(&"sigil")
	var offs: Array[float] = [0.0, -spread * 0.5, spread * 0.5, spread, -spread]
	sigils.clear()
	for i: int in count:
		var x: float = clampf(hero.global_position.x + offs[i % offs.size()], bounds.x - 40.0, bounds.y + 40.0)
		var dup: bool = false  # Night 02 B5: against a wall two sigils clamp to one spot and would burst twice in the same frame
		for other: DesireHazards.Sigil in sigils:
			if is_instance_valid(other) and absf(other.global_position.x - x) < 24.0:
				dup = true
		if dup:
			continue
		sigils.append(DesireHazards.Sigil.spawn(get_tree(), Vector2(x, global_position.y), self, dmg, tell, float(st.get("sigil_half", 17))))


# ------------------------------------------------------------------ being hit
## Run 14 (GG, 11 Nov: "remove the bubble ... in all desire fights its not fun at all"): by default the shield does NOT stop damage. Sword, magic and bow
## always hurt her; parries are rewarded, not required (they still build to the break: her stagger and the punish window). F2 DESIRE > SHIELD BLOCKS HITS
## (default OFF, data: shield.blocks_damage) brings the old rule back.
## Run 14 (GG played it: "attacks are way too fast"): every gap between her attacks is scaled by F2 DESIRE > ATTACK PACE % (default 150: half as long again).
static func pace_gap(gap: int) -> int:
	return roundi(float(gap) * F2Tunables.get_f(&"desire_attack_pace", 150.0) / 100.0)


static func shield_stops_hits() -> bool:
	return F2Tunables.get_b(&"desire_shield_blocks", bool(DesireMoves.shield_json().get("blocks_damage", false)))


func _on_hit(info: HitInfo) -> bool:
	if state in [&"intro", &"withdraw", &"done", &"transition"]:
		return false
	if shield_up and shield_stops_hits():
		_clink(info)
		return true  # the OLD rule (F2 DESIRE > SHIELD BLOCKS HITS): the blow is spent on the shield, no damage
	var dmg: int = info.damage
	if state == &"hurt" or state == &"stagger" or state == &"open":  # Run 13 A: a clash opens her the same way
		dmg = ceili(float(dmg) * F2Tunables.get_f(&"finale_parry_punish_pct", 150.0) / 100.0)  # Run 15 A: the finale's F2 row (150 = the old rule)
	var ranged: bool = is_ranged(info)
	if phase == 2 and ranged:
		dmg = maxi(1, roundi(float(dmg) * F2Tunables.get_f(&"desire_ranged_pct", 50.0) / 100.0))
		ranged_hits += 1
	var dealt: int = health.take(dmg)
	if phase == 2 and ranged:
		last_ranged_dealt = dealt
	if dealt > 0:
		hits_taken += 1
		var col: Color = Color("fff08a") if state != &"hurt" else Color("ffc934")
		if HitFeedback.on():  # Run 11 lane C: flash keeping the outline, jitter, weight freeze, her hurt layer, the number off the hero
			HitFeedback.apply(get_tree(), self, info, {&"dealt": dealt, &"color": col, &"no_number": true})  # Run 17 A (lead: white digits sat on its body and read as debug): no damage numbers on Desire; its health bar shows the damage
		else:
			visual.flash(2)
	if _check_end():
		return dealt > 0
	if dealt > 0 and Poise.boss_on() and state in [&"idle", &"attack", &"exposed"] and poise.hit(info):
		_poise_break()
		_check_phase()  # the phase share wins over the stagger
		return true
	if dealt > 0:
		if phase == 2 and not ranged and _melee_stagger_ok(info):
			begin_stagger()
		else:
			_check_phase()
	return dealt > 0


## A hero blow from range (a bolt, an arrow, a beam): the weapon's school or a shot in flight.
func is_ranged(info: HitInfo) -> bool:
	if info.projectile != null:
		return true
	return info.data != null and (info.data.type == &"arcanum" or info.data.type == &"sagitta")


## Phase 2: a melee hit from up close knocks her down (F2 STAGGER, 0 = never), once per cooldown.
func _melee_stagger_ok(_info: HitInfo) -> bool:
	if hero == null or stagger_cd > 0 or state == &"stagger" or state == &"transition":
		return false
	if F2Tunables.get_f(&"desire_stagger_f", float(DesireMoves.phase2_json().get("stagger_f", 72))) <= 0.0:
		return false
	var reach: float = float(DesireMoves.phase2_json().get("stagger_reach_px", 96))
	return hero.global_position.distance_to(global_position + Vector2(0.0, -40.0)) <= reach + 40.0


## A parried feather came back: a lot of damage, she reels, the attack she was in is over.
func take_reflect(amount: int, at: Vector2, by: Node = null) -> void:
	if state in [&"intro", &"withdraw", &"done", &"transition"]:
		return
	if shield_up:
		# the reflected feather breaks on the bubble; if its parry did not already count, it counts now
		FxSpawner.spawn_in(get_tree(), &"world_desire_smite_hit", at, facing, 0.0)
		shield.clink(4)
		if by == null or by.get(&"credited") != true:
			crack_shield()
		if shield_stops_hits():
			return
	var dealt: int = health.take(amount)
	reflects_taken += 1
	_flash_big()
	Events.camera_shake.emit(3, 10)
	FxSpawner.spawn_in(get_tree(), &"world_desire_smite_hit", at, facing, 0.0)
	if dealt > 0:
		hits_taken += 1
	if _check_end():
		return
	if state == &"exposed" or state == &"stagger":
		_check_phase()  # already open: the reflect only hurts
		return
	if time_is_stopped:
		end_stop()
	runner.exit()
	hitbox.deactivate()
	hurtbox.enabled = true
	if _check_phase():
		return
	set_state(&"hurt")
	hurt_left = 54
	visual.play(&"hurt")


# ------------------------------------------------------------------ phase 1: the shield
func _raise_shield(pop: bool) -> void:
	shield_up = true
	shield_cracks = 0
	shield.set_up(true, pop)


## A hit on the bubble: a clink (sound, a small gold spark, the bubble flares). The beam hits every tick, so it clinks at most every 8 frames.
func _clink(info: HitInfo) -> void:
	shield_blocks += 1
	if _clink_cd > 0:
		return
	_clink_cd = 8
	shield.clink(4)
	var at: Vector2 = info.contact if info.contact != Vector2.ZERO else global_position + Vector2(float(-facing) * 20.0, -44.0)
	FxSpawner.spawn_in(get_tree(), &"hit_impact_steel", at, 1 if at.x >= global_position.x else -1, 0.0)  # Run 13 lane D (gold audit, critic b3): a plain blow on the bubble sparks steel; gold is the parry's
	MoveRunner.play_sfx(get_tree(), &"sfx_block_chip_01")


## Perfect parries of her gold blows crack the shield (a Brooch reflect fires the same Events.parried).
func _on_hero_parried(_victim: Node, hit: HitInfo, perfect: bool) -> void:
	if not perfect or hit == null or hit.attacker != self:
		return
	if not shield_up:
		return
	if hit.projectile != null:
		hit.projectile.set(&"credited", true)  # this feather's crack is counted now; arriving, it will not count again
	crack_shield()


func _on_hero_hurt(_pos: Vector2, _damage: int) -> void:
	_last_hero_hit_f = frame_n


func crack_shield() -> void:
	if not shield_up or _crack_cd > 0:
		return
	_crack_cd = int(DesireMoves.shield_json().get("crack_cooldown_f", 20))
	shield_cracks += 1
	shield.set_cracks(shield_cracks)
	shield.clink(6)
	FxSpawner.spawn_in(get_tree(), &"world_desire_smite_hit", visual.socket(&"chest"), facing, 0.0)
	MoveRunner.play_sfx(get_tree(), &"sfx_hit_medium_01")
	Events.camera_shake.emit(2, 8)
	if shield_cracks >= cracks_needed():
		break_shield()


func cracks_needed() -> int:
	return int(F2Tunables.get_f(&"desire_shield_cracks", float(DesireMoves.shield_json().get("cracks", 3))))


## Run 17 A (lead, hard fail: the sunburst drew a round dithered lavender ball over both fighters on a break; a round bubble on Desire is GG's hard
## no): a break throws a short burst of crimson and bone sparks off its chest instead (pixelfx hit_spark, data/fx_picks.json row r17a_break).
const BREAK_FX: StringName = &"hit_spark"


## The last crack: the bubble bursts (sparks at its chest), it is open for the damage window.
func break_shield() -> void:
	if not shield_up:
		return
	shield_up = false
	shield_breaks += 1
	shield.set_up(false)
	FxSpawner.spawn_in(get_tree(), BREAK_FX, visual.socket(&"chest"), facing, 0.0)
	MoveRunner.play_sfx(get_tree(), &"sfx_hit_medium_01")
	Events.camera_shake.emit(3, 10)
	runner.exit()
	hitbox.deactivate()
	hurtbox.enabled = true
	visual.set_tell(&"")
	window_f = roundi(F2Tunables.get_f(&"desire_window_s", float(DesireMoves.shield_json().get("window_s", 4.0))) * 60.0)
	set_state(&"exposed")
	visual.play(&"hurt")
	GameState.music_cue.emit(&"desire_window")


func _shield_return() -> void:
	_raise_shield(true)
	visual.play(&"idle")
	_enter_idle(36)


# ------------------------------------------------------------------ the transition: time stops, she rises
## True when her health is at the phase-2 share and she is still in phase 1 (then the transition begins).
func _check_phase() -> bool:
	if phase != 1 or not DesireMoves.new_fight() or state in [&"intro", &"transition", &"withdraw", &"done"]:
		return false
	if hp_ratio() * 100.0 > F2Tunables.get_f(&"desire_phase2_pct", float(DesireMoves.phase2_json().get("hp_pct", 50))):
		return false
	HitFeedback.phase_beat(self)  # Run 11 lane C: the blow that crossed the share lands hard, then time stops
	begin_transition()
	return true


## A shortcut for tapes, tests and F2: skip phase 1 and the transition (half health, in the air, wings, halo, anchors).
func enter_phase2_now() -> void:
	if phase == 2:
		return
	var p2: Dictionary = DesireMoves.phase2_json()
	shield_up = false
	shield.set_up(false)
	phase = 2
	health.hp = mini(health.hp, roundi(float(health.max_hp) * float(p2.get("hp_pct", 50)) / 100.0))
	_fy = floor_y - F2Tunables.get_f(&"desire_hover_px", float(p2.get("hover_px", 124)))
	var half: float = float(p2.get("air_half_px", 150))
	var mid: float = (bounds.x + bounds.y) * 0.5
	air_bounds = Vector2(mid - half, mid + half)
	_fx = clampf(_fx, air_bounds.x, air_bounds.y)
	air.open_wings()
	air.show_halo(90)
	while anchors.size() < _anchor_plan().size():
		_spawn_anchor(anchors.size())
	_snap()


func begin_transition() -> void:
	if phase == 2 or state == &"transition":
		return
	transitions += 1
	if time_is_stopped:
		end_stop()
	runner.exit()
	hitbox.deactivate()
	hurtbox.enabled = false
	DesireHazards.clear(get_tree())
	for sg: DesireHazards.Sigil in sigils:
		if is_instance_valid(sg):
			sg.despawn()
	sigils.clear()
	shield_up = false
	shield.set_up(false)
	window_f = 0
	set_state(&"transition")
	visual.set_tell(&"")
	visual.play(&"stop_in")
	_face_hero()
	GameState.music_cue.emit(&"desire_stop")


func _tick_transition() -> void:
	var t: Dictionary = DesireMoves.transition_json()
	var in_f: int = int(t.get("in_f", 30))
	var hold_f: int = int(t.get("hold_f", 96))
	var p2: Dictionary = DesireMoves.phase2_json()
	var hover: float = F2Tunables.get_f(&"desire_hover_px", float(p2.get("hover_px", 124)))
	if state_f == in_f:
		visual.play(&"stop_hold")
		time_is_stopped = true
		stop_f = 0
		_set_world_frozen(true)
		Events.time_stop.emit(true)
		time_stopped.emit(true)
		Events.camera_shake.emit(1, 6)
	if state_f < in_f:
		return
	var h: int = state_f - in_f
	_freeze_actors()
	stop_f = h
	# she rises (whole pixels, eased out), the wings unfold, the halo completes, the anchors appear one by one
	var rise_f: int = int(p2.get("rise_f", 44))
	var mid_x: float = (bounds.x + bounds.y) * 0.5
	var half_x: float = float(p2.get("air_half_px", 150))
	_fx = move_toward(_fx, clampf(_fx, mid_x - half_x, mid_x + half_x), 3.0)  # a slide into her air range, not a snap
	var k: float = clampf(float(h - 8) / float(maxi(1, rise_f)), 0.0, 1.0)
	_fy = lerpf(floor_y, floor_y - hover, 1.0 - (1.0 - k) * (1.0 - k))
	if h == 8:
		air.open_wings()
		FxSpawner.spawn_in(get_tree(), BREAK_FX, visual.socket(&"chest"), facing, 0.0)
	if h == int(t.get("wings_f", 40)):
		air.show_halo(int(hold_f - h) + 120)
		Events.camera_shake.emit(1, 8)
	var anchors_at: int = int(t.get("anchors_f", 70))
	if h >= anchors_at and anchors.size() < _anchor_plan().size() and (h - anchors_at) % 6 == 0:
		_spawn_anchor(anchors.size())
	if h >= hold_f:
		_end_transition()


func _end_transition() -> void:
	time_is_stopped = false
	_set_world_frozen(false)
	Events.time_stop.emit(false)
	time_stopped.emit(false)
	while anchors.size() < _anchor_plan().size():
		_spawn_anchor(anchors.size())
	phase = 2
	p2_f = frame_n
	hurtbox.enabled = true
	stop_gap_f = 0
	var half: float = float(DesireMoves.phase2_json().get("air_half_px", 150))
	var mid: float = (bounds.x + bounds.y) * 0.5
	air_bounds = Vector2(mid - half, mid + half)
	visual.play(&"idle")
	_enter_idle(48)
	GameState.music_cue.emit(&"desire_phase2")


func _anchor_plan() -> Array:
	return DesireMoves.phase2_json().get("anchors", [])


## Anchor `i` of the plan: [dx from the middle of the arena, dy from the floor].
func anchor_position(i: int) -> Vector2:
	var plan: Array = _anchor_plan()
	var a: Array = plan[i % plan.size()]
	return Vector2((bounds.x + bounds.y) * 0.5 + float(a[0]), floor_y + float(a[1]))


func _spawn_anchor(i: int) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	anchors.append(DesireAnchor.spawn(host, anchor_position(i)))


# ------------------------------------------------------------------ Run 11 lane C: impact hooks (HitFeedback) and the poise break
## A big blow of its own (a ram, a reflected shot): the outline-keeping flash with R11 HIT FEEDBACK on, else the old white one.
func _flash_big() -> void:
	if HitFeedback.on():
		HitFeedback.flash(self, 3, false)
		HitFeedback.jitter(self, 2)
	else:
		visual.flash(3)


func feedback_weight() -> StringName:
	return &"boss"


## Run 17 A (GG, after Run 16: the whole-body white flash): a 2-tick OUTLINE flash. The 1 px rim lights, the drawing stays readable; never a
## white fill (HitReaction.fill_f = 0 for it).
const FLASH_TICKS: int = 2


func feedback_flash(_tail: int, gold: bool) -> void:
	var hr: HitReaction = HitReaction.of(self)
	hr.fill_f = 0
	hr.flash(visual.body, FLASH_TICKS, gold)


func feedback_jitter_target() -> Node2D:
	return visual


func feedback_hurt_sound() -> StringName:
	return &"boss_hurt_desire"


## The poise broke (Poise already froze her, flashed her white-gold, shook the screen and played the sting). Phase 1 (she is open after
## the shield broke): her window stays open at least the punish window and she reels. Phase 2: she falls for the punish window.
func _poise_break() -> void:
	poise_breaks += 1
	if phase == 1:
		runner.exit()
		hitbox.deactivate()
		visual.set_tell(&"")
		if state == &"exposed":
			window_f = maxi(window_f, poise.stagger_frames)
		else:
			set_state(&"hurt")
			hurt_left = poise.stagger_frames
		visual.play(&"hurt")
		return
	begin_stagger(poise.stagger_frames)


# ------------------------------------------------------------------ phase 2: a melee hit up close knocks her down
func begin_stagger(frames: int = -1) -> void:
	staggers += 1
	var f: int = frames if frames > 0 else roundi(F2Tunables.get_f(&"desire_stagger_f", float(DesireMoves.phase2_json().get("stagger_f", 72))))
	_stagger_left = f
	stagger_cd = f + int(DesireMoves.phase2_json().get("stagger_cooldown_f", 150))
	runner.exit()
	hitbox.deactivate()
	hurtbox.enabled = true
	DesireHazards.clear(get_tree())
	visual.set_tell(&"")
	set_state(&"stagger")
	visual.play(&"hurt")
	Events.camera_shake.emit(2, 8)
	MoveRunner.play_sfx(get_tree(), &"sfx_hit_medium_01")


## She falls (10 frames), lies for the stagger, then floats back up (20 frames).
func _tick_stagger() -> void:
	var hover: float = F2Tunables.get_f(&"desire_hover_px", float(DesireMoves.phase2_json().get("hover_px", 124)))
	var up_y: float = floor_y - hover
	var fall_f: int = 10
	var rise_f: int = 20
	if state_f <= fall_f:
		_fy = lerpf(_fy, floor_y, float(state_f) / float(fall_f))
		return
	if state_f <= fall_f + _stagger_left:
		_fy = floor_y
		return
	var r: int = state_f - fall_f - _stagger_left
	_fy = lerpf(floor_y, up_y, clampf(float(r) / float(rise_f), 0.0, 1.0))
	if r >= rise_f:
		visual.play(&"idle")
		_enter_idle(36)


func _check_end() -> bool:
	if health.hp <= 0 and state not in [&"withdraw", &"done"]:
		begin_withdraw()
		return true
	return false


# ------------------------------------------------------------------ the end: she withdraws
func begin_withdraw() -> void:
	HitFeedback.phase_beat(self)  # Run 11 lane C: the last blow lands hard
	if time_is_stopped:
		end_stop()
	runner.exit()
	hitbox.deactivate()
	hurtbox.enabled = false
	DesireHazards.clear(get_tree())
	for s: DesireHazards.Sigil in sigils:
		if is_instance_valid(s):
			s.despawn()
	sigils.clear()
	shield_up = false
	shield.set_up(false)
	air.close_wings()
	for a: DesireAnchor in anchors:
		if is_instance_valid(a):
			a.queue_free()
	anchors.clear()
	set_state(&"withdraw")
	result = &"defeated"
	visual.set_tell(&"")
	visual.play(&"withdraw")
	FxSpawner.spawn_in(get_tree(), &"world_desire_blink_out", visual.socket(&"chest"), facing, 0.0)
	GameState.music_cue.emit(&"desire_withdraw")


func _tick_withdraw() -> void:
	if state_f == 20:
		FxSpawner.spawn_in(get_tree(), &"world_desire_blink_out", visual.socket(&"chest"), facing, 0.0)
	if state_f == 36:
		visual.visible = false
	if state_f >= 40:
		GameState.record_desire(&"defeated")
		fight_over.emit(&"defeated")
		Events.boss_defeated.emit(self, &"defeated")
		set_state(&"done")


func _on_anim_finished(_a: StringName) -> void:
	pass


func log_state() -> Dictionary:
	var d: Dictionary = super.log_state()
	d["hp"] = health.hp
	d["atk"] = String(attack_id)
	d["stop"] = time_is_stopped
	d["teles"] = teleports
	d["phase"] = phase
	d["shield"] = shield_cracks if shield_up else -1
	d["win"] = window_f
	return d
