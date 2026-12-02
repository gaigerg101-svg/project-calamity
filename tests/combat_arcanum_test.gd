extends GdUnitTestSuite
## Night 01 block D1: Arcanum (bare-hand magic) in the real combat lab, driven by injected input. Tap = bolt with alternating hands,
## up + attack = the sigil burst that pushes close bodies away, an air cast with a brief hover, the down-air bolt (no recoil since Day 01),
## mana (Night 02 A2: a tapped cast is free, the pool rules are in tests/a2_mana_test.gd), mirror, interrupts.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const ARCANUM: Array[String] = [
	"arcanum_bolt_l", "arcanum_bolt_r", "arcanum_air_l", "arcanum_air_r", "arcanum_fizzle", "arcanum_burst", "arcanum_down", "arcanum_parry",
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
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)


func after_test() -> void:
	# R63K begin: the pin above goes back to the shipped default (this suite does not clear the F2 values)
	F2Tunables.set_value(&"r63_combat", F2Tunables.R63_COMBAT_DEFAULT)
	F2Tunables.set_value(&"r63_three_weapons", F2Tunables.R63_THREE_WEAPONS_DEFAULT)
	# R63K end
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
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
	_hero.combat.set_slot(&"a", &"arcanum")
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


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _hero_shots() -> Array[Projectile]:
	return Projectile.active_of(&"hero")


func test_every_arcanum_move_passes_the_validator() -> void:
	for id: String in ARCANUM:
		var d: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_object(d).is_not_null()
		assert_array(AttackValidator.validate(d)).override_failure_message("%s: %s" % [id, str(AttackValidator.validate(d))]).is_empty()


func test_the_hands_alternate_left_right_left_right() -> void:
	await _setup(60.0)
	for i: int in 4:
		await _tap(&"attack_a")
		await _wait(14)  # each cast takes 15 f; the next tap is inside the chain grace
	assert_int(_hero.combat.shots).is_equal(4)
	var hands: Array[String] = []
	for s: Dictionary in _hero.combat.shot_log:
		hands.append(String(s["id"]))
	assert_array(hands).is_equal(["arcanum_bolt_l", "arcanum_bolt_r", "arcanum_bolt_l", "arcanum_bolt_r"])
	assert_int(_hero.combat.casts).is_equal(4)


func test_the_hands_keep_alternating_at_the_sustainable_cadence_of_one_bolt_per_38_frames() -> void:
	await _setup(60.0)
	for i: int in 6:
		await _tap(&"attack_a")
		await _wait(37)  # 38 f from press to press: the cadence the mana pool can hold forever
	var hands: Array[String] = []
	for id: StringName in _hero.combat.cast_log:
		hands.append(String(id))
	assert_array(hands).override_failure_message("casts 38 f apart: %s" % str(hands)).is_equal(
		["arcanum_bolt_l", "arcanum_bolt_r", "arcanum_bolt_l", "arcanum_bolt_r", "arcanum_bolt_l", "arcanum_bolt_r"])
	assert_int(_hero.combat.fizzles).is_equal(0)


func test_a_bolt_hits_the_dummy_for_its_damage_and_a_tap_costs_no_mana() -> void:
	await _setup(60.0)
	await _tap(&"attack_a")
	await _wait(60)
	var straw: StrawDummy = _straw("StrawA")
	assert_int(straw.hit_count).is_equal(1)
	assert_int(straw.total_damage_taken).is_equal(3)  # Night 02 A4: 3 damage (was 5), the DPS retune
	assert_float(_hero.combat.mana_spent).override_failure_message("Night 02 A2: taps never cost mana").is_equal(0.0)
	assert_float(_hero.combat.mana).is_equal(_hero.combat.mana_max)


func test_the_bolt_leaves_the_casting_hand_socket_mirrored() -> void:
	await _setup(500.0, -1)
	await _tap(&"attack_a")
	var bolt: Projectile = null
	for f: int in 12:
		await _wait(1)
		if bolt == null and not _hero_shots().is_empty():
			bolt = _hero_shots()[0]
	assert_object(bolt).is_not_null()
	assert_float(bolt.vel.x).is_less(-4.0)
	var shot: Dictionary = _hero.combat.shot_log[0]
	assert_float(float(shot["x"]) - _hero.global_position.x).is_between(-30.0, -6.0)


func test_an_empty_pool_does_not_stop_a_tapped_cast() -> void:
	await _setup(60.0)
	_hero.combat.mana = 0.0
	await _tap(&"attack_a")
	await _wait(1)
	assert_str(_atk()).is_equal("arcanum_bolt_l")  # Night 02 A2: no fizzle any more, an empty pool only slows a HELD repeat
	await _wait(60)
	assert_int(_hero.combat.fizzles).is_equal(0)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_int(_straw("StrawA").total_damage_taken).is_equal(3)


func test_up_attack_is_a_sigil_burst_that_pushes_close_bodies_away() -> void:
	await _setup(285.0)  # StrawA is 25 px to his left, StrawB 115 px to his right
	var a: StrawDummy = _straw("StrawA")
	var b: StrawDummy = _straw("StrawB")
	var xa: float = a.position.x
	var xb: float = b.position.x
	Input.action_press(&"move_up")
	await _tap(&"attack_a")
	Input.action_release(&"move_up")
	await _wait(1)
	assert_str(_atk()).is_equal("arcanum_burst")
	var min_x: float = xa
	for f: int in 24:
		await _wait(1)
		min_x = minf(min_x, a.position.x)
	assert_int(a.hit_count).is_equal(1)
	assert_int(a.total_damage_taken).is_equal(4)
	assert_float(xa - min_x).override_failure_message("the burst pushed the dummy %.1f px (to the left, away from him)" % (xa - min_x)).is_greater_equal(12.0)
	assert_int(b.hit_count).override_failure_message("the burst reaches 54 px, the far dummy is 115 px away").is_equal(0)
	assert_float(b.position.x).is_equal(xb)
	assert_float(_hero.combat.mana_spent).override_failure_message("up + attack is a tap: free (the right-click special costs 25)").is_equal(0.0)
	var burst_fx: bool = false
	for e: Dictionary in _hero.combat.runner.fx_log:
		if e["id"] == &"arcanum_sigil_burst":
			burst_fx = true
	assert_bool(burst_fx).is_true()
	await _wait(90)
	assert_float(a.position.x).override_failure_message("the dummy walks back to where it stood").is_equal_approx(xa, 1.5)


## The sigil burst's damage rect follows its ring (review round 2): per active tick the rect half-width is the ring half-width of that
## tick's effect frame, measured here from the sheet's own alpha, plus at most 4 px and never less (a body is hit when the ring reaches it).
func test_the_burst_hit_box_grows_with_the_ring() -> void:
	var d: AttackData = load("res://data/attacks/arcanum_burst.tres") as AttackData
	var entry: Dictionary = FxSpawner.fx_entry(&"arcanum_sigil_burst")
	var size: Array = entry["size"] as Array
	var pivot_x: float = float((entry["pivot"] as Array)[0])
	var fw: int = int(size[0])
	var fh: int = int(size[1])
	var ticks_per_frame: int = roundi(60.0 / float(entry["fps"]))
	assert_int(d.fx_spawn_frame()).override_failure_message("the ring is spawned on the first active tick").is_equal(d.startup_f)
	assert_int(d.hit_rects.size()).override_failure_message("one rect per active tick").is_equal(d.active_f)
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(entry["sheet"])))
	assert_object(img).is_not_null()
	var prev: float = 0.0
	for i: int in d.active_f:
		var k: int = i / ticks_per_frame
		var used: Rect2i = img.get_region(Rect2i(k * fw, 0, fw, fh)).get_used_rect()
		var ring: float = maxf(pivot_x - float(used.position.x), float(used.end.x) - pivot_x)
		var r: Rect2 = d.hit_rects[i]
		var half: float = r.size.x * 0.5
		assert_float(r.position.x).override_failure_message("tick %d: the rect is centred on the caster" % i).is_equal(-half)
		assert_float(half).override_failure_message("tick %d (sheet frame %d): rect half-width %.0f, ring %.0f: the rect never lags the ring" % [i, k, half, ring]).is_greater_equal(ring)
		assert_float(half).override_failure_message("tick %d (sheet frame %d): rect half-width %.0f, ring %.0f: the rect leads the ring by more than 4 px" % [i, k, half, ring]).is_less_equal(ring + 4.0)
		assert_float(half).override_failure_message("tick %d: the rect only grows" % i).is_greater_equal(prev)
		prev = half


func test_a_body_50_px_away_is_hit_once_when_the_ring_reaches_it() -> void:
	await _setup(285.0)  # StrawA is 25 px to his left (hit on the first ring tick), the new dummy 50 px to his right
	var near: StrawDummy = _straw("StrawA")
	var mid: StrawDummy = StrawDummy.new()
	mid.name = "StrawMid"
	mid.position = Vector2(_hero.position.x + 50.0, FLOOR_Y)  # its hurtbox starts 41 px out: the ring has to be 38 px wide each side
	_lab.add_child(mid)
	await _wait(2)
	Input.action_press(&"move_up")
	await _tap(&"attack_a")
	Input.action_release(&"move_up")
	var near_f: int = -1
	var mid_f: int = -1
	for i: int in 40:
		await _wait(1)
		if near_f < 0 and near.hit_count > 0:
			near_f = _hero.combat.runner.frame
		if mid_f < 0 and mid.hit_count > 0:
			mid_f = _hero.combat.runner.frame
	assert_int(near_f).override_failure_message("the dummy 25 px away is hit as the ring is born (move frame %d)" % near_f).is_between(8, 11)
	assert_int(mid_f).override_failure_message("the dummy 50 px away is hit when the ring is 38+ px wide (expected move frame 18, got %d); the old 3-tick rect hit it on frame 8" % mid_f).is_between(17, 19)
	assert_int(mid.hit_count).override_failure_message("hit exactly once, the ring then passes through it").is_equal(1)
	assert_int(mid.total_damage_taken).is_equal(4)
	assert_int(near.hit_count).is_equal(1)
	assert_int(near.total_damage_taken).is_equal(4)


func test_the_air_cast_hovers_a_little() -> void:
	Hero.air_stall_on()
	F2Tunables.set_value(&"r9b_air_stall", true)  # Run 09 B: the air stall is the F2 AIR > AIR STALL ON rule now (default OFF, GG: clunky)
	var free: float = await _air_drop(false)
	after_test()
	var cast: float = await _air_drop(true)
	F2Tunables.set_value(&"r9b_air_stall", false)  # back to the shipped default for the next tests
	assert_float(cast).override_failure_message("free fall %.1f px, with an air cast %.1f px" % [free, cast]).is_less(free * 0.85)


func _air_drop(cast: bool) -> float:
	await _setup(60.0)
	await _tap(&"jump", 2)
	for f: int in 90:
		await _wait(1)
		if _hero.velocity.y > 20.0:
			break
	if cast:
		await _tap(&"attack_a")
		await _wait(1)
		assert_str(_atk()).is_equal("arcanum_air_l")
	var y0: float = _hero.global_position.y
	await _wait(10)
	return _hero.global_position.y - y0


## Day 01, GG 10:50: no attack stops the hero's momentum, so the down bolt no longer kicks the caster up.
func test_down_air_bolt_goes_straight_down_and_never_kicks_the_caster_up() -> void:
	await _setup(120.0)
	await _tap(&"jump", 2)
	await _wait(14)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"move_down")
	await _tap(&"attack_a")
	assert_str(_atk()).is_equal("arcanum_down")
	var vy_before: float = _hero.velocity.y
	var bolt: Projectile = null
	var vy_after: float = vy_before
	for f: int in 12:
		await _wait(1)
		if bolt == null and not _hero_shots().is_empty():
			bolt = _hero_shots()[0]
			vy_after = _hero.velocity.y
	Input.action_release(&"move_down")
	assert_object(bolt).is_not_null()
	assert_float(bolt.vel.y).is_greater(5.0)
	assert_float(absf(bolt.vel.x)).is_less(1.0)
	assert_float(vy_after).override_failure_message("the cast kicked the caster up: vy %.0f before, %.0f after" % [vy_before, vy_after]).is_greater_equal(vy_before - 1.0)


func test_the_lab_has_no_extra_mana_bar_the_heros_hud_owns_it() -> void:
	await _setup(60.0)
	await _wait(2)
	assert_object(_lab.get_node_or_null("UI/ManaBar")).is_null()


## Day 01: holding attack casts a bolt every 15 frames and the hands keep alternating. Night 02 A2: the first 3 casts of a hold are
## free, each repeat after costs 4, and an empty pool slows the cast (tests/a2_mana_test.gd); no cast ever fizzles.
func test_holding_casts_a_bolt_every_15_frames_and_a_held_repeat_never_fizzles() -> void:
	await _setup(60.0)
	_hero.combat.mana = _hero.combat.mana_max
	Input.action_press(&"attack_a")
	var cast_frames: Array[int] = []
	var last: int = 0
	for f: int in 300:
		await _wait(1)
		if _hero.combat.casts != last:
			last = _hero.combat.casts
			cast_frames.append(f)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.fizzles).override_failure_message("a held repeat fizzled %d times" % _hero.combat.fizzles).is_equal(0)
	assert_int(cast_frames.size()).is_greater(10)
	for i: int in range(1, 9):  # the full pool pays for 10 bolts back to back
		assert_int(cast_frames[i] - cast_frames[i - 1]).override_failure_message("casts on frames %s" % str(cast_frames)).is_equal(15)
	for i: int in range(1, _hero.combat.cast_log.size()):
		assert_str(String(_hero.combat.cast_log[i])).is_not_equal(String(_hero.combat.cast_log[i - 1]))
	# Night 02 A2: a fresh press on an empty pool is a normal cast now (no fizzle)
	await _wait(20)
	_hero.combat.mana = 0.0
	await _tap(&"attack_a")
	await _wait(2)
	assert_int(_hero.combat.fizzles).is_equal(0)


func test_interrupting_a_cast_leaves_nothing_behind() -> void:
	for cut: int in [1, 3, 5, 8, 12]:
		await _setup(60.0)
		await _tap(&"attack_a")
		await _wait(cut)
		var was: String = _atk()
		_hero.take_hit(1, _hero.global_position + Vector2(20, 0), Vector2(100, -50))
		await _wait(2)
		assert_bool(_hero.combat.runner.running).is_false()
		assert_bool(_hero.combat.hitbox.active).is_false()
		if cut < 5:
			assert_int(_hero.combat.shots).override_failure_message("a bolt left after a hurt at cast frame %d (%s)" % [cut, was]).is_equal(0)
		var runes: int = 0
		for n: Node in _lab.get_node("Effects").get_children():
			if String(n.name).begins_with("arcanum_palm_rune") and not n.is_queued_for_deletion():
				runes += 1
		assert_int(runes).override_failure_message("the palm rune survived a hurt at cast frame %d" % cut).is_equal(0)
		after_test()
