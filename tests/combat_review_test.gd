extends GdUnitTestSuite
## Day 01 wave-close review fixes (docs/night01/b3_combat.md, "Review fixes"), in the real combat lab with injected input:
## the air stall is a real slower fall on the first 2 air attacks of a jump (a drawn and released bow shot counts once), a held
## air slash freezes the hero only on hits 1-2, a pogo gives the stalls back, attacks never change the Classic run or the jump,
## the ground down-shot never moves the hero, mashed bolts keep the held cadence, the Umbra dash-through cuts close targets and
## never stops the hero, the Brooch shot reaches its shooter, an always_reflect shot comes back without the Brooch, the vial
## drinks on the press tick, the flurry's push stays inside its reach.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const AIR_Y: float = FLOOR_Y - 200.0
const N_FALL: int = 8  ## ticks of fall measured after each air move starts

var _lab: Node
var _hero: Hero


func before() -> void:  # suite-level: _bolt_starts calls after_test() between its two halves
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end


func after() -> void:
	# R63K begin: the pin above goes back to the shipped default (this suite does not clear the F2 values)
	F2Tunables.set_value(&"r63_combat", F2Tunables.R63_COMBAT_DEFAULT)
	F2Tunables.set_value(&"r63_three_weapons", F2Tunables.R63_THREE_WEAPONS_DEFAULT)
	# R63K end


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()


func _setup(type: StringName, hero_x: float, facing: int = 1, preset: String = "") -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	if preset != "":
		_hero.load_preset(preset)  # Day 02: the lab hero starts on Crisp; the Classic tests ask for Classic
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", type)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap(action: StringName, frames: int = 1) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


func _straw() -> StrawDummy:
	return _lab.get("straw_a") as StrawDummy


## Puts the hero in the air at rest at AIR_Y.
func _lift() -> void:
	_hero.position = Vector2(_hero.position.x, AIR_Y)
	_hero.velocity = Vector2.ZERO
	_hero.set_state(&"air")
	await _wait(2)  # is_on_floor() is stale until the body has moved once in the air
	_hero.position.y = AIR_Y
	_hero.velocity = Vector2.ZERO


## The plain fall: the hero at rest in the air, N_FALL ticks of gravity, no attack. Returns his vy.
func _free_fall_vy() -> float:
	await _lift()
	await _wait(N_FALL)
	return _hero.velocity.y


## Holds attack_a in the air. Each time a move whose id starts with `prefix` starts, the hero is put back at AIR_Y with vy 0
## (gravity stays on: nothing else is touched), and his vy N_FALL ticks later is that move's fall.
## Returns [{id, stall, vy}] for the first `count` such starts.
func _air_series(prefix: String, count: int) -> Array[Dictionary]:
	await _lift()
	_hero.combat.air_stalls_used = 0
	Input.action_press(&"attack_a")
	var out: Array[Dictionary] = []
	var last_id: String = ""
	var last_f: int = -1
	var since: int = -1
	for f: int in 240:
		await _wait(1)
		var id: String = _atk()
		var cf: int = _hero.combat.runner.frame if id != "" else -1
		if id != "" and id.begins_with(prefix) and (id != last_id or cf < last_f):
			_hero.position.y = AIR_Y
			_hero.velocity.y = 0.0
			out.append({"id": id, "stall": _hero.combat.stalling, "vy": -1.0, "used": _hero.combat.air_stalls_used})
			since = 0
		elif since >= 0:
			since += 1
			if since == N_FALL:
				out[out.size() - 1]["vy"] = _hero.velocity.y
				since = -1
				if out.size() >= count:
					break
		last_id = id
		last_f = cf
	Input.action_release(&"attack_a")
	return out


## Shots 1-2 stall (a measurably slower fall than the plain fall), shot 3 falls at normal gravity.
func _assert_two_stalls(series: Array[Dictionary], ref_vy: float, what: String) -> void:
	var msg: String = "%s: plain fall vy %.1f after %d ticks; moves %s" % [what, ref_vy, N_FALL, str(series)]
	assert_int(series.size()).override_failure_message(msg).is_greater_equal(3)
	if series.size() < 3:
		return
	for i: int in 2:
		assert_bool(bool(series[i]["stall"])).override_failure_message(msg).is_true()
		assert_float(float(series[i]["vy"])).override_failure_message(msg).is_less(ref_vy * 0.5)
		assert_float(float(series[i]["vy"])).override_failure_message(msg).is_greater_equal(0.0)
	assert_bool(bool(series[2]["stall"])).override_failure_message(msg).is_false()
	assert_float(float(series[2]["vy"])).override_failure_message(msg).is_between(ref_vy * 0.9, ref_vy * 1.1)


# ------------------------------------------------------------------ the air stall (review C1 items 3 and 4)
## C1 item 3: a held bow in the air (draw, then the release shot) spends ONE stall per shot: shots 1 and 2 hang, shot 3 falls.
func test_held_air_bow_stalls_shots_1_and_2_and_shot_3_falls() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	await _setup(&"sagitta", 900.0)
	var ref: float = await _free_fall_vy()
	var series: Array[Dictionary] = await _air_series("sagitta_draw", 3)
	_assert_two_stalls(series, ref, "air bow")


## C1 item 4a: held air bolts: bolts 1 and 2 fall slower than the plain fall inside their hang window, bolt 3 at normal gravity.
func test_held_air_bolts_fall_slower_only_on_the_first_two() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	await _setup(&"arcanum", 900.0)
	_hero.combat.set_option(&"infinite_mana", true)
	var ref: float = await _free_fall_vy()
	var series: Array[Dictionary] = await _air_series("arcanum_air", 3)
	_assert_two_stalls(series, ref, "air bolts")


## C1 item 4b: held Ferrum air slashes against a dummy in the air: the hero freezes on his own hits 1 and 2 (hero.hitstop_f > 0),
## not on hit 3. The dummy is kept 24 px in front of him; he is put back at AIR_Y as each slash starts.
func test_air_slashes_freeze_the_hero_on_hits_1_and_2_only() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	await _setup(&"ferrum", 900.0)
	var straw: StrawDummy = _straw()
	await _lift()
	_hero.combat.air_stalls_used = 0
	straw.global_position = _hero.global_position + Vector2(24.0, 0.0)
	Input.action_press(&"attack_a")
	var hit_freeze: Array[int] = []
	var hits0: int = straw.hit_count
	var last_id: String = ""
	var last_f: int = -1
	for f: int in 150:
		await _wait(1)
		var id: String = _atk()
		var cf: int = _hero.combat.runner.frame if id != "" else -1
		if id != "" and (id != last_id or cf < last_f):
			_hero.position.y = AIR_Y
			_hero.velocity.y = 0.0
		last_id = id
		last_f = cf
		straw.global_position = _hero.global_position + Vector2(24.0, 0.0)
		if straw.hit_count > hits0:
			hits0 = straw.hit_count
			hit_freeze.append(_hero.hitstop_f)
			if hit_freeze.size() >= 3:
				break
	Input.action_release(&"attack_a")
	var msg: String = "hero hit-stop on his air hits 1..3: %s" % str(hit_freeze)
	assert_int(hit_freeze.size()).override_failure_message(msg).is_greater_equal(3)
	if hit_freeze.size() >= 3:
		assert_int(hit_freeze[0]).override_failure_message(msg).is_greater(0)
		assert_int(hit_freeze[1]).override_failure_message(msg).is_greater(0)
		assert_int(hit_freeze[2]).override_failure_message(msg).is_equal(0)


## C1 item 4c: a pogo bounce gives the air stalls back (the hero is still in the air after it).
func test_a_pogo_bounce_gives_the_air_stalls_back() -> void:
	await _setup(&"ferrum", 260.0)
	_hero.position = Vector2(260.0, FLOOR_Y - 72.0)  # feet 24 px above straw A's head, already falling
	_hero.velocity = Vector2(0.0, 300.0)
	_hero.set_state(&"air")
	await _wait(1)
	_hero.combat.air_stalls_used = 2
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var bounced: bool = false
	var used_before: int = -1
	for f: int in 60:
		var before: int = _hero.combat.air_stalls_used
		await _wait(1)
		if _hero.velocity.y < -150.0:
			bounced = true
			used_before = before
			break
	Input.action_release(&"move_down")
	assert_bool(bounced).override_failure_message("no pogo bounce").is_true()
	assert_int(used_before).override_failure_message("the pogo slash did not count as an air attack").is_greater_equal(2)
	assert_bool(_hero.is_on_floor()).is_false()
	assert_int(_hero.combat.air_stalls_used).override_failure_message("the bounce must give the stalls back").is_equal(0)


# ------------------------------------------------------------------ free movement during attacks (review C1 item 5)
## C1 item 5a, Classic preset: right + attack held for 60 f travels the same x as a plain 60 f run (within 1 px).
func test_classic_run_with_attack_held_travels_like_a_plain_run() -> void:
	await _setup(&"ferrum", 60.0, 1, "classic")
	assert_str(_hero.preset_id).is_equal("classic")
	_straw().position.x = 1400.0  # out of the way: this is about travel, not hits
	Input.action_press(&"move_right")
	var x0: float = _hero.global_position.x
	await _wait(60)
	var plain: float = _hero.global_position.x - x0
	Input.action_release(&"move_right")
	after_test()
	await _setup(&"ferrum", 60.0, 1, "classic")
	_straw().position.x = 1400.0
	Input.action_press(&"move_right")
	Input.action_press(&"attack_a")
	var x1: float = _hero.global_position.x
	var attacked: int = 0
	for f: int in 60:
		await _wait(1)
		if _hero.state == &"attack":
			attacked += 1
	var with_attack: float = _hero.global_position.x - x1
	assert_int(attacked).override_failure_message("the hero never attacked").is_greater(40)
	assert_float(absf(with_attack - plain)).override_failure_message("plain run %.1f px, run + held attack %.1f px" % [plain, with_attack]).is_less_equal(1.0)


## C1 item 5b: jump pressed on slash 1 frame 5 leaves the floor within 1 tick; the slash keeps running and its facing stays locked
## (the stick is held the other way at the jump).
func test_a_jump_on_slash_1_frame_5_takes_off_and_the_slash_goes_on() -> void:
	await _setup(&"ferrum", 900.0, 1)
	await _tap(&"attack_a")
	for f: int in 10:
		if _atk() == "ferrum_slash_1" and _hero.combat.runner.frame >= 4:
			break
		await _wait(1)
	assert_int(_hero.combat.runner.frame).is_equal(4)
	Input.action_press(&"jump")
	Input.action_press(&"move_left")
	await _wait(1)  # the tick that shows slash 1 frame 5 samples the jump
	var f5: int = _hero.combat.runner.frame
	var vy5: float = _hero.velocity.y
	await _wait(1)
	var off: bool = not _hero.is_on_floor()
	var still: String = _atk()
	var face: int = _hero.facing
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	assert_int(f5).is_equal(5)
	assert_float(vy5).override_failure_message("no take-off on slash 1 frame 5 (vy %.1f)" % vy5).is_less(0.0)
	assert_bool(off).override_failure_message("still on the floor 1 tick after the jump").is_true()
	assert_str(still).is_equal("ferrum_slash_1")
	assert_int(face).override_failure_message("the facing turned during the slash").is_equal(1)


# ------------------------------------------------------------------ bow and bolt rules (review C1 items 6, 7)
## C1 item 6 (adapted): the ground down-shot now fires in place (main's GG 10:50 change removed the hop), so holding down + the
## bow repeats it like every other held attack, and the hero never moves: 0 px over 90 f.
func test_held_down_bow_on_the_ground_never_moves_the_hero() -> void:
	await _setup(&"ferrum", 900.0)
	_hero.combat.set_slot(&"a", &"sagitta")  # Night 02 A2: one weapon in hand; the bow is hidden from the menu, not removed
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	var starts: int = 0
	var last_id: String = ""
	var last_f: int = -1
	var max_dx: float = 0.0
	for f: int in 90:
		await _wait(1)
		var id: String = _atk()
		var cf: int = _hero.combat.runner.frame if id != "" else -1
		if id == "sagitta_draw" and (id != last_id or cf < last_f):  # Night 02 A4: down + attack is the aimed draw
			starts += 1
		last_id = id
		last_f = cf
		max_dx = maxf(max_dx, absf(_hero.global_position.x - x0))
	Input.action_release(&"attack_a")
	Input.action_release(&"move_down")
	assert_int(starts).override_failure_message("no ground down-shot").is_greater_equal(1)
	assert_float(max_dx).override_failure_message("the held down-shot moved the hero %.1f px (%d shots)" % [max_dx, starts]).is_equal(0.0)


## Bolt start ticks for 120 f of `mash` (press 2 f / release 2 f) or a held button, with a full pool.
func _bolt_starts(mash: bool) -> Array[int]:
	await _setup(&"arcanum", 600.0)
	_hero.combat.set_option(&"infinite_mana", true)
	var starts: Array[int] = []
	var last_id: String = ""
	var last_f: int = -1
	for f: int in 120:
		if not mash or f % 4 < 2:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		await _wait(1)
		var id: String = _atk()
		var cf: int = _hero.combat.runner.frame if id != "" else -1
		if id.begins_with("arcanum_bolt") and (id != last_id or cf < last_f):
			starts.append(f)
		last_id = id
		last_f = cf
	Input.action_release(&"attack_a")
	after_test()
	return starts


## C1 item 7: mashing the bolts is not faster than holding: the same 15 f between bolt starts.
func test_mashed_bolts_keep_the_held_cadence() -> void:
	var held: Array[int] = await _bolt_starts(false)
	var mashed: Array[int] = await _bolt_starts(true)
	var gaps_h: Array[int] = []
	var gaps_m: Array[int] = []
	for i: int in range(1, held.size()):
		gaps_h.append(held[i] - held[i - 1])
	for i: int in range(1, mashed.size()):
		gaps_m.append(mashed[i] - mashed[i - 1])
	var msg: String = "held gaps %s, mashed gaps %s" % [str(gaps_h), str(gaps_m)]
	assert_int(gaps_h.size()).override_failure_message(msg).is_greater_equal(5)
	assert_int(gaps_m.size()).override_failure_message(msg).is_greater_equal(5)
	for g: int in gaps_h:
		assert_int(g).override_failure_message(msg).is_equal(15)
	for g: int in gaps_m:
		assert_int(g).override_failure_message(msg).is_equal(15)


# ------------------------------------------------------------------ Umbra (review C2 items 9, 10, 15)
## Dashes right from x 100, presses attack 2 ticks into the dash with straw A `ahead` px in front of the hero at the press
## (and `air`: the whole thing at AIR_Y with the straw beside him). Returns {hits, xs (hero x per tick from the dash start to the
## move's end), saw}.
func _dash_through(ahead: float, air: bool = false) -> Dictionary:
	await _setup(&"umbra", 100.0)
	var straw: StrawDummy = _straw()
	straw.position.x = 1400.0
	if air:
		await _lift()
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	var xs: Array[float] = [_hero.global_position.x]
	await _wait(1)
	Input.action_release(&"dash")
	xs.append(_hero.global_position.x)
	await _wait(1)
	xs.append(_hero.global_position.x)
	straw.global_position = Vector2(_hero.global_position.x + ahead, _hero.global_position.y)
	var hits0: int = straw.hit_count
	Input.action_press(&"attack_a")
	var saw: bool = false
	for f: int in 40:
		await _wait(1)
		if f == 0:
			Input.action_release(&"attack_a")
		if _atk() == "umbra_dash":
			saw = true
			xs.append(_hero.global_position.x)
		elif saw:
			break
		if air:
			straw.global_position.y = _hero.global_position.y
	Input.action_release(&"move_right")
	await _wait(10)
	return {"hits": straw.hit_count - hits0, "xs": xs, "saw": saw}


## C2 item 9: the dash-through cuts a body 16 / 32 / 48 / 80 / 120 px ahead at the press, exactly once each time.
func test_the_dash_through_cuts_close_and_far_targets_once() -> void:
	var report: Array[String] = []
	for ahead: float in [16.0, 32.0, 48.0, 80.0, 120.0]:
		var r: Dictionary = await _dash_through(ahead)
		report.append("%d px: %d hits%s" % [int(ahead), int(r["hits"]), "" if bool(r["saw"]) else " (no strike)"])
		after_test()
	var msg: String = "dash-through: %s" % ", ".join(report)
	for line: String in report:
		assert_bool(line.contains(": 1 hits") and not line.contains("no strike")).override_failure_message(msg).is_true()


## C2 item 10: the dash-through never stops the hero, on the ground or in the air (the victim still freezes): his x goes up every
## tick from the dash start to the end of the strike.
func test_the_dash_through_never_stops_the_hero() -> void:
	for air: bool in [false, true]:
		var r: Dictionary = await _dash_through(48.0, air)
		var xs: Array = r["xs"]
		var stops: Array[String] = []
		for i: int in range(1, xs.size()):
			if float(xs[i]) <= float(xs[i - 1]):
				stops.append("t%d x %.0f" % [i, float(xs[i])])
		var where: String = "air" if air else "ground"
		assert_bool(bool(r["saw"])).override_failure_message("%s: no dash-through strike" % where).is_true()
		assert_int(int(r["hits"])).override_failure_message("%s: hits %d" % [where, int(r["hits"])]).is_equal(1)
		assert_array(stops).override_failure_message("%s: the hero stood still at %s (x per tick %s)" % [where, str(stops), str(xs)]).is_empty()
		after_test()


## C2 item 15: the flurry stabs push 15 px/s or less (a real push would carry the target out of the 27 px reach after 1-2 stabs);
## the up daggers and the dash-through keep theirs.
func test_the_flurry_push_stays_inside_its_reach() -> void:
	for id: String in ["umbra_flurry_l", "umbra_flurry_r", "umbra_air_l", "umbra_air_r"]:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_float(absf(d.knockback_px_s.x)).override_failure_message("%s push %.0f px/s" % [id, d.knockback_px_s.x]).is_less_equal(15.0)
	var up: AttackData = load("res://data/attacks/umbra_up.tres") as AttackData
	var dash: AttackData = load("res://data/attacks/umbra_dash.tres") as AttackData
	assert_float(up.knockback_px_s.length()).is_greater(100.0)
	assert_float(dash.knockback_px_s.length()).is_greater(100.0)


# ------------------------------------------------------------------ Brooch, parry-back shots, vial (review C2 items 12, 13, 14)
## Fires the turret's gold shot at the hero from `gap` px and presses parry about 4 ticks before it reaches his body.
## Returns the shot.
func _parry_turret_shot(brooch: bool, gap: float, always_reflect: bool = false) -> Projectile:
	await _setup(&"ferrum", 900.0)  # clear floor (the parry trials use 900 too: straw dummies stand nearer the start)
	_hero.combat.accessories.set_accessory(&"brooch", brooch)
	var turret: TurretDummy = _lab.get("turret") as TurretDummy
	turret.global_position = Vector2(_hero.global_position.x + gap, FLOOR_Y)
	turret.facing = -1
	await _wait(2)
	var p: Projectile = turret.fire_now(&"gold")
	p.always_reflect = always_reflect
	for f: int in 120:
		await _wait(1)
		if p.global_position.x - _hero.global_position.x <= 9.0 + 4.0 * absf(p.vel.x):  # about 4 ticks before it reaches the body
			break
	await _tap(&"parry")
	return p


## C2 item 12: with the Brooch the parried gold shot flies back and hits the turret that fired it.
func test_the_brooch_shot_reaches_and_hurts_its_shooter() -> void:
	var p: Projectile = await _parry_turret_shot(true, 80.0)
	var turret: TurretDummy = _lab.get("turret") as TurretDummy
	var hits0: int = turret.hits_taken
	var hit_f: int = -1
	for f: int in 150:
		await _wait(1)
		if turret.hits_taken > hits0:
			hit_f = f
			break
	assert_int(_hero.combat.reflects).override_failure_message("the parry did not send the shot back").is_equal(1)
	assert_str(String(p.team)).is_equal("hero")
	assert_int(hit_f).override_failure_message("the sent-back shot never hit the turret (shot at %s, active %s, parries %d, hp %d)" % [str(p.global_position), str(p.active), _hero.combat.parries, _hero.hp]).is_greater_equal(0)


## C2 item 13: a shot marked always_reflect (the Golem's gold chunks, a fight before the Brooch) comes straight back without the
## Brooch; Night 02 A3: a plain gold shot comes back on a perfect parry too.
func test_an_always_reflect_shot_comes_back_without_the_brooch() -> void:
	var p: Projectile = await _parry_turret_shot(false, 80.0, true)
	await _wait(10)  # the shot reaches the parry about 4 ticks after the press (the window is 8 f)
	assert_int(_hero.combat.parries).is_equal(1)
	# Run 11 lane A: the reflected shot flies straight back at 7 px/tick, so 10 ticks later it may already have hit the turret 80 px away:
	# count the reflect instead of asking whether the shot is still flying.
	assert_int(_hero.combat.reflects).override_failure_message("the always_reflect shot broke").is_greater_equal(1)
	assert_str(String(p.team)).is_equal("hero")
	after_test()
	var q: Projectile = await _parry_turret_shot(false, 80.0, false)
	await _wait(10)
	assert_int(_hero.combat.parries).is_equal(1)
	# Night 02 A3: a perfect parry reflects every gold shot (the Brooch only aims it at the shooter)
	assert_int(_hero.combat.reflects).override_failure_message("a perfect parry reflects a plain gold shot too").is_greater_equal(1)
	assert_str(String(q.team)).is_equal("hero")


## C2 item 14: without the Open Vial, a 30 f hold of the vial button while hurt drinks exactly once, on the press tick.
func test_a_held_vial_drinks_once_on_the_press_tick() -> void:
	await _setup(&"ferrum", 120.0)
	_hero.hp = _hero.max_hp - 3
	var charges: int = _hero.combat.vial_charges
	Input.action_press(&"vial")
	await _wait(1)
	var on_press: int = _hero.combat.drinks
	await _wait(29)
	var while_held: int = _hero.combat.drinks
	Input.action_release(&"vial")
	await _wait(3)
	assert_int(on_press).override_failure_message("no drink on the press tick").is_equal(1)
	assert_int(while_held).is_equal(1)
	assert_int(_hero.combat.drinks).override_failure_message("drank again on the release").is_equal(1)
	assert_int(_hero.combat.vial_charges).is_equal(charges - 1)
	assert_int(_hero.hp).is_equal(_hero.max_hp - 1)
