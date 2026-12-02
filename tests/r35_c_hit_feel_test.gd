extends GdUnitTestSuite
## Run 35 lane C item 3 (rules C3, C4; GG 19 Nov: "yes to all three" of Run 34's hit plan; FEEL_AUDIT.md section 5). F2 FEEL > R35 HIT FEEL:
##   * a light enemy recoils from a blow in idle / walk / an early tell (never in its attack or recovery, 30 ticks between flinches, never a medium or heavy one);
##   * an arrow or a bolt freezes its target 5 ticks (Run 34: 3), the shooter never;
##   * when he is hit the scene freezes 3 ticks and the camera shakes 1 px x 4 ticks (not on the blow that kills him).
## OFF = v3-r34-final exactly. Before / after numbers are printed ("R35C HIT FEEL ...").

const FLOOR_Y: float = MoveKit.FLOOR_Y
const LAB: String = "res://rooms/combat/combat_lab.tscn"
const ACOLYTE: String = "res://game/enemies/hollow_acolyte/hollow_acolyte.tscn"
const HOUND: String = "res://game/enemies/bloat_hound/bloat_hound.tscn"
const MOTH: String = "res://game/enemies/mote_moth/mote_moth.tscn"
const THRALL: String = "res://game/enemies/ichor_thrall/ichor_thrall.tscn"

var _hero: Hero
var _e: IchorEnemy
var _lab: Node


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R35Combat.hurt_log.clear()
	Crunch.log.clear()
	Projectile.clear_pool()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_e):
		_e.free()
	if is_instance_valid(_lab):
		_lab.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_e = null
	_lab = null
	R35Combat.hurt_log.clear()
	Crunch.log.clear()
	Projectile.clear_pool()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The hero on a flat floor and one enemy 900 px away (so its AI stays out of the way).
func _spawn(scene: String) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_e = (load(scene) as PackedScene).instantiate() as IchorEnemy
	_e.position = Vector2(900.0, FLOOR_Y)
	_hero.get_parent().add_child(_e)
	await _wait(6)
	_e.set_state(&"idle")
	_e.poise.max_value = 99.0  # a poise break staggers it anyway (72 ticks): these tests are about the flinch, not the break


func _hit(damage: int = 1) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = damage
	info.team = &"hero"
	info.attacker = _hero
	info.source_pos = _hero.global_position
	_e.on_hit(info)


func test_every_light_enemy_flinches_from_a_blow_it_was_standing_through() -> void:
	for scene: String in [ACOLYTE, HOUND, MOTH]:
		await _spawn(scene)
		assert_str(String(_e.weight)).override_failure_message("%s is not light" % scene).is_equal("light")
		_hit()
		assert_str(String(_e.state)).override_failure_message("%s did not flinch (state %s)" % [scene, String(_e.state)]).is_equal("stagger")
		await _wait(40)
		assert_str(String(_e.state)).override_failure_message("%s never recovered from the flinch (state %s)" % [scene, String(_e.state)]).is_not_equal("stagger")
		_e.free()
		_e = null
		MoveKit.drop(_hero)
		_hero = null
		await _wait(2)


func test_off_side_light_enemies_keep_walking_through_a_blow() -> void:
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	await _spawn(ACOLYTE)
	_hit()
	assert_str(String(_e.state)).override_failure_message("OFF = Run 34: no recoil (state %s)" % String(_e.state)).is_equal("idle")
	print("R35C HIT FEEL flinch: OFF state after a blow %s, ON stagger" % String(_e.state))


func test_a_flinch_is_not_repeated_inside_the_lockout_and_comes_back_after_it() -> void:
	await _spawn(ACOLYTE)
	_hit()
	var first: int = _e.r35_flinch_at
	assert_int(first).is_greater(0)
	await _wait(20)
	_e.set_state(&"idle")
	_hit()
	assert_int(_e.r35_flinch_at).override_failure_message("a second flinch 20 ticks after the first (lockout %d)" % R35Combat.flinch_lockout_ticks()).is_equal(first)
	while Engine.get_physics_frames() - first < R35Combat.flinch_lockout_ticks() + 1:
		await _wait(1)
	_e.set_state(&"idle")
	_hit()
	assert_int(_e.r35_flinch_at).override_failure_message("no flinch after the lockout").is_greater(first)


func test_never_in_the_attack_or_the_recovery_and_only_early_in_a_tell() -> void:
	await _spawn(ACOLYTE)
	for s: StringName in [&"attack", &"recover"]:
		_e.set_state(s)
		_hit()
		assert_str(String(_e.state)).override_failure_message("a blow in %s must not flinch it (state %s)" % [String(s), String(_e.state)]).is_equal(String(s))
	assert_int(_e.r35_flinch_at).is_equal(-9999)
	_e.set_state(&"tell")
	_e.atk = {"tell_f": 40}
	_e.state_f = 30  # late in the tell: no flinch (the tell is its warning; cancelling it late would make the blow a free win)
	_hit()
	assert_str(String(_e.state)).override_failure_message("a flinch late in the tell").is_equal("tell")
	_e.state_f = 6  # early
	_hit()
	assert_str(String(_e.state)).override_failure_message("no flinch early in the tell").is_equal("stagger")


func test_a_medium_enemy_does_not_flinch() -> void:
	await _spawn(THRALL)
	assert_str(String(_e.weight)).is_equal("medium")
	_hit()
	assert_str(String(_e.state)).override_failure_message("a medium enemy flinched (it has its poise)").is_not_equal("stagger")


## One bolt at an acolyte 140 px ahead (the shipped PixelLab body): the freeze its target took (Crunch.log) and that the shooter took none.
func _bolt_freeze() -> Dictionary:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	await _spawn(ACOLYTE)
	_e.global_position = Vector2(140.0, FLOOR_Y)
	_e.poise.max_value = 99.0
	_e.speed_px_s = 0.0
	_hero.facing = 1
	_hero.combat.set_slot(&"a", &"arcanum")
	_hero.combat.mana = _hero.combat.mana_max  # the cast is paid
	await _wait(8)
	_e.set_state(&"idle")
	_e.global_position = Vector2(140.0, FLOOR_Y)
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	var got: Dictionary = {}
	for i: int in 70:
		await _wait(1)
		for e: Dictionary in Crunch.log:
			if String(e.get("kind", "")) == "bolt":
				got = e
		if not got.is_empty():
			break
	if got.is_empty():
		print("R35C DEBUG crunch log %s | shots %d | enemy %s hp %d" % [str(Crunch.log), Projectile._pool.size(), String(_e.state), _e.health.hp])
	return got


func test_a_bolt_freezes_its_target_5_ticks_and_not_the_shooter() -> void:
	var on: Dictionary = await _bolt_freeze()
	assert_bool(on.is_empty()).override_failure_message("the bolt never landed").is_false()
	assert_int(int(on["freeze"])).override_failure_message("ON: a bolt froze its target %d ticks (want 5)" % int(on["freeze"])).is_equal(5)
	assert_int(int(on["hero_f"])).override_failure_message("the shooter froze").is_equal(0)
	print("R35C HIT FEEL bolt freeze: ON %d ticks" % int(on["freeze"]))


func test_off_side_a_bolt_freezes_3_ticks() -> void:
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	var off: Dictionary = await _bolt_freeze()
	assert_bool(off.is_empty()).override_failure_message("the bolt never landed").is_false()
	assert_int(int(off["freeze"])).override_failure_message("OFF = Run 34: a bolt froze its target %d ticks (want 3)" % int(off["freeze"])).is_equal(3)
	print("R35C HIT FEEL bolt freeze: OFF %d ticks" % int(off["freeze"]))


func test_being_hit_freezes_the_scene_3_ticks_and_shakes_1_px() -> void:
	await _spawn(ACOLYTE)
	_e.global_position = _hero.global_position + Vector2(60.0, 0.0)
	_hero.hp = 5
	var landed: bool = _hero.take_hit(1, _e.global_position)
	assert_bool(landed).is_true()
	assert_int(R35Combat.hurt_log.size()).is_equal(1)
	var row: Dictionary = R35Combat.hurt_log[0]
	assert_int(int(row["freeze"])).is_equal(3)
	assert_int(int(row["shake_px"])).is_equal(1)
	assert_int(int(row["shake_ticks"])).is_equal(4)
	assert_int(_hero.hitstop_f).override_failure_message("the hero froze %d ticks (want 3)" % _hero.hitstop_f).is_equal(3)
	assert_int(_e.hitstop_f).override_failure_message("the enemy that hit him froze %d ticks (want 3: the whole scene)" % _e.hitstop_f).is_greater_equal(3)
	print("R35C HIT FEEL hurt: ON hero freeze %d, enemy freeze %d, shake %d px x %d ticks" % [_hero.hitstop_f, _e.hitstop_f, int(row["shake_px"]), int(row["shake_ticks"])])


func test_off_side_a_hit_on_him_has_no_freeze_and_no_shake() -> void:
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	await _spawn(ACOLYTE)
	_hero.hp = 5
	assert_bool(_hero.take_hit(1, _e.global_position)).is_true()
	assert_int(_hero.hitstop_f).override_failure_message("OFF = Run 34: no freeze when hit (%d)" % _hero.hitstop_f).is_equal(0)
	assert_int(R35Combat.hurt_log.size()).is_equal(0)
	print("R35C HIT FEEL hurt: OFF hero freeze %d, no shake" % _hero.hitstop_f)


func test_the_blow_that_kills_him_adds_no_freeze_of_its_own() -> void:
	await _spawn(ACOLYTE)
	_hero.hp = 1
	_hero.take_hit(1, _e.global_position)
	assert_int(R35Combat.hurt_log.size()).override_failure_message("the killing blow got the hurt freeze").is_equal(0)
