extends GdUnitTestSuite
## Run 36 lane L item 3 (F2 WORLD > R36 ATMOSPHERE, docs/goal36/LIGHT_RULES.md L3, L7): the Forest and the Deep have drifting mist bands (>= 2, additive, no alpha), spores (>= 18, a few carrying a
## light that reaches the pictures only) and the front strip's pixel-snapped sway. OFF = Run 35: nothing added, the front strip keeps no material.

var _room: ForestRoom = null
var _fog_orig: bool = false


func before_test() -> void:
	_fog_orig = bool((CombatConfig.section("r36l").get("atmo", {}) as Dictionary).get("fog_on", false))
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	Kit.force_active = 1
	Kit.reset_story()
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	_set_fog(_fog_orig)
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	for i: int in 6:
		await get_tree().physics_frame


func _set_fog(on: bool) -> void:
	var atmo: Dictionary = CombatConfig.section("r36l").get("atmo", {}) as Dictionary
	atmo["fog_on"] = on


func test_fog_follows_the_config_key_and_off_adds_none() -> void:
	F2Tunables.set_value(LookAtmosphere.ROW, true)
	_set_fog(false)
	await _load(DeepForest.SCENE)
	var a: LookAtmosphere = _room.get_node_or_null(^"Atmosphere") as LookAtmosphere
	assert_object(a).is_not_null()
	assert_int(a.fog_bands.size() + a.fog_patches.size()).override_failure_message("config r36l.atmo.fog_on = false adds no mist (the lead's switch)").is_equal(0)
	assert_int(a.spores.size()).override_failure_message("spores stay on").is_greater_equal(18)


func test_on_the_deep_has_mist_spores_lit_spores_and_sway() -> void:
	F2Tunables.set_value(LookAtmosphere.ROW, true)
	F2Tunables.set_value(LookLayers.ROW, true)
	_set_fog(true)
	await _load(DeepForest.SCENE)
	var a: LookAtmosphere = _room.get_node_or_null(^"Atmosphere") as LookAtmosphere
	assert_object(a).override_failure_message("the Deep builds its atmosphere").is_not_null()
	assert_int(a.fog_patches.size()).override_failure_message("the ground patches: two depths, many islands").is_greater_equal(6)
	var gaps_ok: bool = true
	var prev_end: float = -1.0e9
	var near: Array[Dictionary] = []
	for b: Dictionary in a.fog_patches:
		var r: ColorRect = b["rect"] as ColorRect
		assert_float(r.modulate.a).override_failure_message("mist is stepped additive pixels, never an alpha").is_equal(1.0)
		assert_bool((r.material as ShaderMaterial).shader == LookAtmosphere.PATCH_SHADER).is_true()
		if absf(float(b["f"]) - 0.5) < 0.01:
			near.append(b)
	near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["x0"]) < float(y["x0"]))
	for b: Dictionary in near:
		if float(b["x0"]) - prev_end < 90.0 and prev_end > -1.0e8:
			gaps_ok = false
		prev_end = float(b["x0"]) + float(b["len"])
	assert_bool(gaps_ok).override_failure_message("patches have gaps between them (never a ribbon)").is_true()
	assert_int(a.spores.size()).is_greater_equal(18)
	var lit: int = 0
	for s: Dictionary in a.spores:
		if s["light"] != null:
			lit += 1
			assert_int((s["light"] as PointLight2D).range_item_cull_mask & 1).override_failure_message("a spore's light never reaches the hero or an enemy").is_equal(0)
	assert_int(lit).is_greater(0)
	assert_bool(a.sway_on).override_failure_message("the front strip sways").is_true()


func test_spores_scroll_with_the_world_and_stay_in_the_view_box() -> void:
	F2Tunables.set_value(LookAtmosphere.ROW, true)
	await _load("res://rooms/forest/forest.tscn")
	var a: LookAtmosphere = _room.get_node_or_null(^"Atmosphere") as LookAtmosphere
	var c: Vector2 = _room.cam.get_screen_center_position()
	for s: Dictionary in a.spores:
		var w: Vector2 = a._world(s["p"] as Vector2)
		assert_bool(w.x >= c.x - 320.0 - 33.0 and w.x <= c.x + 320.0 + 33.0).override_failure_message("a spore is wrapped into the view's box").is_true()


func test_off_is_run_35_nothing_added() -> void:
	F2Tunables.set_value(LookAtmosphere.ROW, false)
	await _load(DeepForest.SCENE)
	assert_object(_room.get_node_or_null(^"Atmosphere")).is_null()
	for c: Node in _room.get_children():
		if String(c.name) == "Layer_fg":
			for s: Node in c.get_children():
				if s is Sprite2D:
					assert_object((s as Sprite2D).material).override_failure_message("OFF: the front strip has no sway material").is_null()
