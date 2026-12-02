extends GdUnitTestSuite
## Night 01 block D1: Sagitta (the bow) in the real combat lab, driven by injected input. Tap = quick shot, hold = full draw
## (18 f, the runner waits on the last draw frame, never restarts), air shot with a slight hang, down-air shot (45 deg, no recoil since Day 01),
## the low shot in place (was the backstep), the point-blank weakness, mirror, interrupts, the validator on every Sagitta move.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const SAGITTA: Array[String] = [
	"sagitta_draw", "sagitta_draw_air", "sagitta_quick", "sagitta_heavy", "sagitta_quick_air", "sagitta_heavy_air",
	"sagitta_down", "sagitta_backstep", "sagitta_parry",
]

var _lab: Node
var _hero: Hero


func before_test() -> void:
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	# Run 36 P0: this suite pins the Run 34 numbers = the OFF side of FAIR_ROW, HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)


func after_test() -> void:
	# R63K begin: the pin above goes back to the shipped default (this suite does not clear the F2 values)
	F2Tunables.set_value(&"r63_combat", F2Tunables.R63_COMBAT_DEFAULT)
	F2Tunables.set_value(&"r63_three_weapons", F2Tunables.R63_THREE_WEAPONS_DEFAULT)
	# R63K end
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()


func _setup(hero_x: float = 60.0, facing: int = 1) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", &"sagitta")
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _hero_shots() -> Array[Projectile]:
	return Projectile.active_of(&"hero")


func test_every_sagitta_move_passes_the_validator() -> void:
	for id: String in SAGITTA:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_object(d).is_not_null()
		assert_array(AttackValidator.validate(d)).override_failure_message("%s: %s" % [id, str(AttackValidator.validate(d))]).is_empty()


func test_a_tap_fires_the_quick_shot_from_the_string_socket() -> void:
	await _setup()
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	assert_str(_atk()).is_equal("sagitta_draw")
	var seen: Array[String] = []
	var released_at: int = -1
	for f: int in 24:
		await _wait(1)
		var id: String = _atk()
		if id != "" and (seen.is_empty() or seen.back() != id):
			seen.append(id)
		if released_at < 0 and _hero.combat.shots > 0:
			released_at = f + 2
	assert_array(seen).is_equal(["sagitta_draw", "sagitta_quick"])
	assert_int(_hero.combat.shots).is_equal(1)
	assert_int(released_at).override_failure_message("the arrow left %d frames after the press (a tap pays the 5 f draw + 1)" % released_at).is_between(5, 9)
	var shot: Dictionary = _hero.combat.shot_log[0]
	assert_str(String(shot["id"])).is_equal("sagitta_quick")
	var dx: float = float(shot["x"]) - _hero.global_position.x
	assert_float(dx).override_failure_message("the arrow left %.1f px in front of the hero" % dx).is_between(8.0, 30.0)
	assert_float(float(shot["y"]) - FLOOR_Y).is_between(-46.0, -14.0)


func test_a_flying_arrow_hits_the_dummy_for_the_quick_damage() -> void:
	await _setup(60.0)
	var straw: StrawDummy = _straw("StrawA")
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(60)
	assert_int(straw.hit_count).is_equal(1)
	assert_int(straw.total_damage_taken).override_failure_message("far quick shot should deal its full damage, dealt %d" % straw.total_damage_taken).is_equal((load("res://data/attacks/sagitta_quick.tres") as AttackData).damage)
	assert_int(Projectile.active_of(&"hero").size()).override_failure_message("a spent arrow must go back to the pool").is_equal(0)


## The "hold to charge" bow (playtest option bow_hold_to_charge, off by default since Day 01): the Night 01 draw.
func test_hold_waits_at_full_draw_never_restarts_and_the_heavy_arrow_leaves_on_release() -> void:
	await _setup(60.0)
	_hero.combat.set_option(&"bow_hold_to_charge", true)
	Input.action_press(&"attack_a")
	var frames_seen: Array[int] = []
	var draws: int = 0
	var last_id: String = ""
	for f: int in 44:
		await _wait(1)
		var id: String = _atk()
		if id == "sagitta_draw" and last_id != "sagitta_draw":
			draws += 1
		last_id = id
		frames_seen.append(_hero.combat.runner.frame)
		assert_int(_hero.combat.shots).override_failure_message("an arrow left while the button was still held (frame %d)" % f).is_equal(0)
	var d: AttackData = load("res://data/attacks/sagitta_draw.tres") as AttackData
	assert_int(draws).override_failure_message("holding restarted the draw %d times" % draws).is_equal(1)
	assert_int(_hero.combat.runner.frame).is_equal(d.hold_f)
	assert_int(_hero.combat.runner.held_f).is_greater(10)
	for i: int in range(1, frames_seen.size()):
		assert_int(frames_seen[i]).override_failure_message("the draw frame went backwards at tick %d" % i).is_greater_equal(frames_seen[i - 1])
	var tells: int = 0
	for e: Dictionary in _hero.combat.runner.fx_log:
		if e["id"] == &"sagitta_full_draw":
			tells += 1
			assert_int(int(e["frame"])).is_equal(d.hold_f)
	assert_int(tells).override_failure_message("the full-draw flash must show once, on the draw-complete frame").is_equal(1)
	Input.action_release(&"attack_a")
	await _wait(3)
	assert_str(_atk()).is_equal("sagitta_heavy")
	assert_int(_hero.combat.shots).is_equal(1)
	var shots: Array[Projectile] = _hero_shots()
	assert_int(shots.size()).is_equal(1)
	assert_float(absf(shots[0].vel.x)).is_equal(14.0)
	await _wait(60)
	assert_int(_straw("StrawA").total_damage_taken).override_failure_message("the full draw should deal 5, dealt %d" % _straw("StrawA").total_damage_taken).is_equal(5)


func test_a_press_during_another_move_starts_the_draw_when_it_ends() -> void:
	await _setup(60.0)
	_hero.combat.set_option(&"bow_hold_to_charge", true)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	for f: int in 20:  # wait for the quick shot to start, then press again two frames into it (before its chain window)
		await _wait(1)
		if _atk() == "sagitta_quick":
			break
	await _wait(2)
	assert_str(_atk()).is_equal("sagitta_quick")
	Input.action_press(&"attack_a")  # held from here on
	var started_draw: bool = false
	for f: int in 20:
		await _wait(1)
		if _atk() == "sagitta_draw":
			started_draw = true
			break
	assert_bool(started_draw).override_failure_message("the buffered press never started a draw").is_true()
	await _wait(30)
	assert_str(_atk()).is_equal("sagitta_draw")
	assert_int(_hero.combat.runner.frame).is_equal(17)
	Input.action_release(&"attack_a")
	await _wait(3)
	assert_str(_atk()).is_equal("sagitta_heavy")


## Day 01 default bow: holding fires a quick shot every 20 frames (draw 5 f + shot 15 f, 0-frame gap), never a heavy one.
func test_holding_the_bow_fires_quick_shots_every_20_frames() -> void:
	await _setup(60.0)
	Input.action_press(&"attack_a")
	var shot_frames: Array[int] = []
	var last: int = 0
	for f: int in 90:
		await _wait(1)
		if _hero.combat.shots != last:
			last = _hero.combat.shots
			shot_frames.append(f)
		assert_str(_atk()).override_failure_message("the default bow must not fire the heavy shot").is_not_equal("sagitta_heavy")
	Input.action_release(&"attack_a")
	assert_int(shot_frames.size()).override_failure_message("shots on frames %s" % str(shot_frames)).is_greater_equal(4)
	for i: int in range(1, shot_frames.size()):
		assert_int(shot_frames[i] - shot_frames[i - 1]).override_failure_message("shots on frames %s, want every 20" % str(shot_frames)).is_equal(20)
	for e: Dictionary in _hero.combat.shot_log:
		assert_str(String(e["id"])).is_equal("sagitta_quick")


func test_drawing_in_the_air_hangs_a_little() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	var free: float = await _air_drop(false)
	after_test()
	var drawn: float = await _air_drop(true)
	assert_float(drawn).override_failure_message("free fall %.1f px, with the bow drawn %.1f px" % [free, drawn]).is_less(free * 0.7)
	assert_float(drawn).is_greater(0.0)


## y travelled in 10 frames from just past the apex of a jump, with or without a drawn bow.
func _air_drop(draw: bool) -> float:
	await _setup(60.0)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	for f: int in 90:
		await _wait(1)
		if _hero.velocity.y > 20.0:
			break
	if draw:
		Input.action_press(&"attack_a")
		await _wait(1)
		assert_str(_atk()).is_equal("sagitta_draw_air")
	var y0: float = _hero.global_position.y
	await _wait(10)  # short: both runs stay in the air
	var y1: float = _hero.global_position.y
	Input.action_release(&"attack_a")
	return y1 - y0


## Day 01, GG 10:50: no attack stops the hero's momentum, so the down shot no longer kicks the archer up.
func test_the_down_air_shot_aims_down_and_never_kicks_the_archer_up() -> void:  # Night 02 A4: the bow shoots at the pointer, down + attack aims the arrow down
	await _setup(120.0)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(14)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	assert_str(_atk()).is_equal("sagitta_draw_air")
	var vy_before: float = _hero.velocity.y
	var arrow: Projectile = null
	var vy_after: float = vy_before
	for f: int in 12:
		await _wait(1)
		if arrow == null and not _hero_shots().is_empty():
			arrow = _hero_shots()[0]
			vy_after = _hero.velocity.y
	Input.action_release(&"move_down")
	assert_object(arrow).override_failure_message("no arrow left").is_not_null()
	assert_float(arrow.vel.y).override_failure_message("arrow vel %s does not fly down" % str(arrow.vel)).is_greater(5.0)
	assert_float(vy_after).override_failure_message("the shot kicked the archer up: vy %.0f before, %.0f after" % [vy_before, vy_after]).is_greater_equal(vy_before - 1.0)
	assert_bool(_hero.combat._recoil_used).is_false()


## Day 01, GG 10:50: no attack moves the hero backwards. Down + attack on the ground (the old backstep shot) fires forward in
## place: no hop, no slide back.
func test_the_low_shot_fires_forward_in_place() -> void:
	await _setup(200.0)
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	assert_str(_atk()).is_equal("sagitta_draw")  # Night 02 A4: no special low shot, the aimed draw
	var off_floor: bool = false
	var arrow: Projectile = null
	var max_dx: float = 0.0
	for f: int in 24:
		await _wait(1)
		if not _hero.is_on_floor():
			off_floor = true
		max_dx = maxf(max_dx, absf(_hero.global_position.x - x0))
		if arrow == null and not _hero_shots().is_empty():
			arrow = _hero_shots()[0]
	Input.action_release(&"move_down")
	assert_float(max_dx).override_failure_message("the low shot moved the hero %.1f px" % max_dx).is_less_equal(0.5)
	assert_bool(off_floor).override_failure_message("the low shot hopped").is_false()
	assert_object(arrow).is_not_null()
	assert_float(arrow.vel.x).is_greater(0.0)  # fired forward, the hero kept facing right


func test_point_blank_is_weak() -> void:
	await _setup(60.0)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(60)
	var far: int = _straw("StrawA").total_damage_taken
	after_test()
	await _setup(236.0)  # the string socket is about 12 px in front of him: the dummy body starts 3 px from there
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(40)
	var near: int = _straw("StrawA").total_damage_taken
	assert_int(far).is_equal((load("res://data/attacks/sagitta_quick.tres") as AttackData).damage)
	assert_int(near).override_failure_message("point blank dealt %d, far dealt %d" % [near, far]).is_between(1, far - 1)


func test_facing_left_mirrors_the_arrow_and_its_socket() -> void:
	await _setup(500.0, -1)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var arrow: Projectile = null
	for f: int in 16:
		await _wait(1)
		if arrow == null and not _hero_shots().is_empty():
			arrow = _hero_shots()[0]
	assert_object(arrow).is_not_null()
	assert_float(arrow.vel.x).is_less(-5.0)
	var shot: Dictionary = _hero.combat.shot_log[0]
	assert_float(float(shot["x"]) - _hero.global_position.x).is_between(-30.0, -8.0)


func test_interrupting_the_draw_leaves_nothing_behind() -> void:
	for cut: int in [2, 7, 12, 17, 22]:
		await _setup(60.0)
		_hero.combat.set_option(&"bow_hold_to_charge", true)  # a long held draw exists only in the hold-to-charge bow
		Input.action_press(&"attack_a")
		await _wait(cut)
		assert_str(_atk()).is_equal("sagitta_draw")
		_hero.take_hit(1, _hero.global_position + Vector2(20, 0), Vector2(100, -50))
		await _wait(2)
		Input.action_release(&"attack_a")
		assert_bool(_hero.combat.runner.running).is_false()
		assert_int(_hero.combat.shots).override_failure_message("an arrow left after the hurt at draw frame %d" % cut).is_equal(0)
		assert_bool(_hero.combat.hitbox.active).is_false()
		var charges: int = 0
		for n: Node in _lab.get_node("Effects").get_children():
			if String(n.name).begins_with("sagitta_charge") and not n.is_queued_for_deletion():
				charges += 1
		assert_int(charges).override_failure_message("the draw charge effect survived a hurt at draw frame %d" % cut).is_equal(0)
		after_test()


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
	F2Tunables.set_value(R35Combat.HIT_ROW, true)
