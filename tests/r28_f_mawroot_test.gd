extends GdUnitTestSuite
## Run 28 lane F: the Mawroot (game/enemies/forest/mawroot.gd), the Forest's PARRY teacher.
##   * its tell is >= 30 ticks (a first-met tell, Desire F1) and the gold shows only in the window (the last ticks of the tell);
##   * the safe gap: standing 60 px away (inside its 70 px trigger) the bite never reaches him; 24 px away it bites (1 damage);
##   * a punish window >= 30 ticks after a missed bite (the buried crown);
##   * a parry in the gold window: the maw stuck open 100 ticks and blows do x3; rooted: never moves, never pushed (crunch);
##   * no drawing held over 12 ticks through a whole tell + bite + recovery.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/mawroot.tscn"

var _hero: Hero
var _m: Mawroot


func before_test() -> void:
	Mawroot.parry_taught = false
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45 M: the redone attacks are ON by default now; this suite pins Run 44's kind (the new ones have tests/r45_m_*)
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_m):
		_m.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_m = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup(gap: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_m = (load(SCENE) as PackedScene).instantiate() as Mawroot
	_m.position = Vector2(gap, FLOOR_Y)
	_hero.get_parent().add_child(_m)
	await _wait(2)
	_m.facing = -1


func test_the_data_tell_is_long_and_the_gold_is_only_the_window() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"forest_mawroot")
	var bite: Dictionary = (d["attacks"] as Dictionary)["bite"] as Dictionary
	assert_int(int(bite["tell_f"])).is_greater_equal(30)
	assert_str(String(bite["tell"])).is_equal("gold")
	var gold_from: int = int(d["gold_from_f"])
	assert_int(gold_from).is_greater(int(bite["tell_f"]) / 2)  # the shape first
	assert_int(int(bite["tell_f"]) - gold_from).is_greater_equal(10)  # a window a player can hit
	assert_int(int(bite["recover_f"])).is_greater_equal(30 + Mawroot.STUCK_F - 14)
	assert_int(Mawroot.STUCK_F).is_greater_equal(30)  # the punish window


func test_safe_at_sixty_px_bitten_at_twenty_four_and_never_moves() -> void:
	await _setup(60.0)
	var hp0: int = _hero.hp
	var x0: float = _m.global_position.x
	var saw_tell: bool = false
	var gold_ticks: int = 0
	var tell_ticks: int = 0
	var held: int = 0
	var last: String = ""
	var worst_hold: int = 0
	var taught: bool = false
	for i: int in 200:
		await _wait(1)
		if _m.state == &"tell":
			saw_tell = true
			taught = taught or _m.teaching()
			tell_ticks += 1
			if _m.gold_now():
				gold_ticks += 1
		var key: String = "%s:%d" % [_m.clip, _m._frame_index()]
		held = held + 1 if key == last else 1
		last = key
		if _m.state in [&"tell", &"attack", &"recover"]:
			worst_hold = maxi(worst_hold, held)
	print("R28F mawroot at 60: tell %d (gold %d), hero hp %d -> %d, worst hold %d" % [tell_ticks, gold_ticks, hp0, _hero.hp, worst_hold])
	assert_bool(saw_tell).is_true()
	assert_bool(taught).override_failure_message("the first Mawroot shows the PARRY key cap").is_true()
	assert_int(_hero.hp).is_equal(hp0)  # the safe gap
	assert_float(_m.global_position.x).is_equal(x0)  # rooted
	assert_int(gold_ticks).is_between(10, 14)
	assert_int(worst_hold).is_less_equal(12)


func test_a_bite_at_close_range_hurts_and_a_parry_opens_it() -> void:
	await _setup(24.0)
	var hp0: int = _hero.hp
	for i: int in 80:
		await _wait(1)
		if _hero.hp < hp0:
			break
	print("R28F mawroot at 24: hero hp %d -> %d" % [hp0, _hero.hp])
	assert_int(_hero.hp).is_less(hp0)
	_m._on_parried()
	assert_str(String(_m.state)).is_equal("stagger")
	assert_bool(Mawroot.parry_taught).is_true()  # the lesson is done once he parries
	assert_bool(_m.teaching()).is_false()
	var info: HitInfo = HitInfo.new()
	info.damage = 2
	info.team = &"hero"
	assert_int(_m._modify_damage(info)).is_equal(6)  # x3 while the maw is stuck open
	assert_int(Crunch.push_px("light", _m)).is_equal(0)  # rooted: never pushed
