extends GdUnitTestSuite
## Run 17 C (GG: "add a setting for a 10x damage multiplier ... to speed it up"): DAMAGE x (Esc > CHEATS, F2 TEST r17c_cheat_damage_x)
## multiplies the damage the HERO deals (x1 / x3 / x10), never the damage he takes; it is transient (never saved).


func before_test() -> void:
	F2Tunables.clear_for_test()
	CheatsPage.register_f2()


func after_test() -> void:
	F2Tunables.end_test()


func _hurtbox_taking(into: Array[int]) -> Hurtbox:
	var hb: Hurtbox = Hurtbox.new()
	hb.on_hit = func(i: HitInfo) -> bool:
		into.append(i.damage)
		return true
	auto_free(hb)
	return hb


func _hit(team: StringName, dmg: int) -> HitInfo:
	var h: HitInfo = HitInfo.new()
	h.team = team
	h.damage = dmg
	return h


func test_x1_leaves_damage_unchanged() -> void:
	var got: Array[int] = []
	var hb: Hurtbox = _hurtbox_taking(got)
	assert_int(CheatsPage.damage_x()).is_equal(1)
	hb.receive(_hit(&"hero", 7))
	assert_array(got).contains_exactly([7])


func test_x10_multiplies_only_the_heros_blows() -> void:
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	var got: Array[int] = []
	var hb: Hurtbox = _hurtbox_taking(got)
	var info: HitInfo = _hit(&"hero", 7)
	hb.receive(info)
	assert_int(info.damage).is_equal(7)  # the info goes back as it came (it may reach another hurtbox)
	hb.receive(_hit(&"enemy", 7))  # a blow on him: never multiplied
	assert_array(got).contains_exactly([70, 7])


func _desire_loss(mult: float) -> int:
	F2Tunables.set_value(CheatsPage.DAMAGE_X, mult)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	HeroHud.enabled = false
	var room: FinaleRoom = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	for k: int in 3:
		await get_tree().physics_frame
	var d: DesireFinale = room.desire
	var hp0: int = d.health.hp
	var info: HitInfo = _hit(&"hero", 2)
	info.attacker = room.hero
	info.source_pos = room.hero.global_position
	d.hurtbox.receive(info)
	var lost: int = hp0 - d.health.hp
	get_tree().root.remove_child(room)
	room.queue_free()
	HeroHud.enabled = true
	FinaleRoom.skip_beats = false
	await get_tree().physics_frame
	return lost


func test_x10_on_desire() -> void:
	var one: int = await _desire_loss(1.0)
	var ten: int = await _desire_loss(10.0)
	assert_int(one).is_greater(0)
	assert_int(ten).is_equal(one * 10)


func test_the_row_steps_1_3_10_and_is_transient() -> void:
	assert_int(int(CheatsPage.step(&"damage_x", 1))).is_equal(3)
	assert_int(int(CheatsPage.step(&"damage_x", 1))).is_equal(10)
	assert_int(int(CheatsPage.step(&"damage_x", 1))).is_equal(1)
	assert_bool(F2Tunables.transient.has(CheatsPage.DAMAGE_X)).is_true()
