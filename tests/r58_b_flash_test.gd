extends GdUnitTestSuite
## Run 58 lane B, items 1c and 1e on the Iron Procession (pure fixes, no row): (1c) a hull blow flashes ONLY round its contact (the local shader on the
## hull's drawings, centred on the contact in each sprite's texture pixels), never the whole machine; the turret still flashes whole; (1e) a fight's
## first ticks never show a red, gold or amber glow on the plate, the barrel or the vents (they used to cycle for 3 ticks at every start and retry).
## Pins: R57 WASTELAND BOSS ON, R57 MOONSHOT OFF. Seen red: test_a_hull_blow_flashes_only_round_its_contact and test_no_glow_at_a_fight_start on
## the Run 57 code (the shared white material on both hull sprites; the plate red on tick 1).

var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)
	HeroHud.enabled = false
	GameState.reset()
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"dash", &"double_jump"]:
		Kit.unlock(k)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R57ProbeKit.release_all()
	BossDeath.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	Kit.force_active = -1
	Kit.reset_story()
	F2Tunables.end_test()


func _make() -> R57Boss:
	_room = R57ProbeKit.make(get_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: R57Boss = _room.boss
	b.global_position = Vector2(700.0, b.floor_y)
	b.facing = -1
	b.only_moves = [&"stomp"]
	b.gap_f = 9999
	return b


func test_a_hull_blow_flashes_only_round_its_contact() -> void:
	var b: R57Boss = await _make()
	b.begin_fight()
	b.gap_f = 9999
	await get_tree().physics_frame
	var info: HitInfo = HitInfo.new()
	info.damage = 1
	info.contact = Vector2(690.0, b.floor_y - 96.0)
	assert_bool(b._on_hit_hull(info)).is_true()
	var rig: Node = b.art
	var front: Sprite2D = rig.get(&"body_front") as Sprite2D
	var m: ShaderMaterial = front.material as ShaderMaterial
	assert_object(m).is_not_null()
	assert_str(m.shader.resource_path).is_equal("res://game/bosses/wasteland/r57/art/r58b_local_flash.gdshader")
	assert_bool(HitReaction.is_flash_material(m)).is_false()  # never the shared whole-body white
	var c: Vector2 = m.get_shader_parameter(&"center_px") as Vector2
	assert_bool(front.region_rect.grow(2.0).has_point(c)).override_failure_message("centre %s outside region %s" % [c, front.region_rect]).is_true()
	for i: int in 4:
		await get_tree().physics_frame
	assert_object(front.material).is_null()  # 2 drawn ticks, then the drawing again


func test_the_turret_still_flashes_whole() -> void:
	var b: R57Boss = await _make()
	b.begin_fight()
	b.gap_f = 9999
	await get_tree().physics_frame
	var info: HitInfo = HitInfo.new()
	info.damage = 1
	info.contact = b.turret_box.global_rect().get_center()
	assert_bool(b._on_hit_turret(info)).is_true()
	var head: Sprite2D = b.art.get(&"turret_head") as Sprite2D
	assert_bool(HitReaction.is_flash_material(head.material)).is_true()


func test_no_glow_at_a_fight_start() -> void:
	_room = R57ProbeKit.make(get_tree())  # the arena builds its boss; every tick from its first is read (the warm-up cycled on ticks 1-3)
	var b: R57Boss = _room.boss
	b.only_moves = [&"stomp"]
	for i: int in 6:
		await get_tree().physics_frame
		b.gap_f = 9999
		var g: Dictionary = b.art.get(&"glow") as Dictionary
		for k: StringName in [&"plate", &"barrel", &"vents"]:
			assert_str(String(g.get(k, &"off"))).override_failure_message("%s on tick %d" % [k, i]).is_equal("off")
		assert_bool(String(g.get(&"eye", &"")) in ["amber", "off"]).override_failure_message("eye %s on tick %d" % [g.get(&"eye"), i]).is_true()
