extends GdUnitTestSuite
## Run 56 lane A: lane T's first-meeting hook (ANSWERS 6), two inert fields the Forest's first enemies read (0 / "bloom" = v3-r55-final exactly):
##   * Mawroot.first_meet_wait_px (or its data key "first_meet_wait_px"): while > 0 its FIRST tell waits until the hero is on the floor, facing it and
##     within that many px; the tell is never under 30 ticks;
##   * GoldBloom.first_meet_cap_at (or its data key "first_meet_cap_at"): "bloom" = the PARRY cap beside the Bloom on his side (today); "path" = planted
##     on the floor halfway along the seed's path.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	HeroHud.enabled = false
	Mawroot.parry_taught = false
	GoldBloom.reset_for_test()
	Kit.force_active = 1
	Kit.reset_story()


func after_test() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"forest_hazard"):
		if is_instance_valid(n):
			n.free()
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.force_active = -1
	Kit.leave()
	Mawroot.parry_taught = false
	GoldBloom.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _tick(n: int, face: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		if _hero != null and is_instance_valid(_hero):
			_hero.global_position.x = 0.0
			_hero.velocity.x = 0.0
			_hero.facing = face


func test_the_field_at_zero_is_todays_mawroot() -> void:
	var m: Mawroot = _place("res://game/enemies/forest/mawroot.tscn", 110.0) as Mawroot
	assert_float(m.first_meet_wait()).override_failure_message("the default is 0 (today)").is_equal(0.0)
	await _tick(120, 1)
	assert_int(m._tells).override_failure_message("today: a stump 110 px away never rears (its engage is 70)").is_equal(0)


func test_a_waiting_mawroot_rears_only_when_he_faces_it_on_the_floor_within_the_field() -> void:
	var m: Mawroot = _place("res://game/enemies/forest/mawroot.tscn", 110.0) as Mawroot
	m.first_meet_wait_px = 130.0
	await _tick(90, -1)  # he stands 110 px away with his back to it
	assert_int(m._tells).override_failure_message("no first tell while he looks away").is_equal(0)
	assert_bool(m.state == &"tell").is_false()
	var seen: int = -1
	for i: int in 120:
		await _tick(1, 1)  # he turns to face it
		if m.state == &"tell" and seen < 0:
			seen = i
	assert_int(m._tells).override_failure_message("facing it within 130 px on the floor: the first tell starts").is_greater_equal(1)
	var tell_f: int = maxi(int((m.data["attacks"] as Dictionary)["bite"].get("tell_f", 36)), m.min_tell())
	assert_int(tell_f).override_failure_message("a first-met tell is never under 30 ticks").is_greater_equal(Mawroot.FIRST_MEET_MIN_TELL_F)


func test_the_blooms_cap_stands_beside_it_by_default_and_halfway_along_the_path_on_path() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var b: GoldBloom = _place("res://game/enemies/forest/gold_bloom.tscn", 200.0) as GoldBloom
	await _tick(2, 1)
	assert_str(b.cap_at()).override_failure_message("the default is today's").is_equal("bloom")
	assert_float(b._cap_x()).is_equal(200.0 - HintTable.plant_px())
	b.first_meet_cap_at = "path"
	assert_float(b._cap_x()).override_failure_message("halfway between the Bloom (200) and him (0)").is_equal(100.0)
	b.first_meet_cap_at = ""
	b.data["first_meet_cap_at"] = "path"
	assert_str(b.cap_at()).override_failure_message("the data key is read too").is_equal("path")
