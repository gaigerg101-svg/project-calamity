extends GdUnitTestSuite
## Run 36 lane L item 4 (F2 WORLD > R36 DARK GLOW, docs/goal36/LIGHT_RULES.md L1, L2, L7): the Forest boss room is dark but readable, lit by a cool moon column that reaches the pictures only,
## its wounds / sap are GlowSources the LightRig lights from (group light_sources), the hero and the boss carry no darkness. OFF = Run 35: nothing added, the pictures as painted.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

var _room: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Kit.force_active = 1
	Kit.reset_story()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	ForestHazards.clear(get_tree())
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "ArenaLightTest"
	get_tree().root.add_child(_room)
	for i: int in 4:
		await get_tree().physics_frame


func test_on_the_arena_is_dark_readable_and_has_a_moon_column() -> void:
	DarkGlow.register_f2()
	F2Tunables.set_value(DarkGlow.ROW, true)
	await _load()
	var al: BossArenaLight = _room.get_node_or_null(^"ArenaLight") as BossArenaLight
	assert_object(al).override_failure_message("the boss room builds its arena light").is_not_null()
	assert_int(al.dimmed).override_failure_message("the back, mid, play and front pictures are dimmed").is_greater_equal(3)
	assert_int(al.lit_pictures).is_greater_equal(2)
	for s: Variant in (_room.get(&"art_layers") as Array):
		var sp: Sprite2D = s as Sprite2D
		if String(sp.name) == "Art_arena_play":
			var lum: float = sp.self_modulate.r * 0.3 + sp.self_modulate.g * 0.59 + sp.self_modulate.b * 0.11
			assert_float(lum).override_failure_message("the play space stays readable (>= 0.55 of painted)").is_greater(0.55)
			assert_float(lum).is_less(1.0)
	assert_object(al.moon).override_failure_message("a cool moon column over the arena's middle").is_not_null()
	assert_int(al.moon.range_item_cull_mask & 1).override_failure_message("it never reaches the hero, the boss or a danger mark").is_equal(0)
	assert_float(al.moon.color.b).override_failure_message("cool: blue over red").is_greater(al.moon.color.r)
	var hero: Hero = _room.get(&"hero") as Hero
	assert_int(hero.light_mask & DarkGlow.ROOM_MASK).is_equal(0)


func test_off_is_run_35() -> void:
	DarkGlow.register_f2()
	F2Tunables.set_value(DarkGlow.ROW, false)
	await _load()
	assert_object(_room.get_node_or_null(^"ArenaLight")).is_null()
	for s: Variant in (_room.get(&"art_layers") as Array):
		assert_float((s as Sprite2D).self_modulate.r).is_equal(1.0)
