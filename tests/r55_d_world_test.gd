extends GdUnitTestSuite
## Run 55 lane D (world art, OFF: painted scenery waits for GG's word): F2 WORLD > R55 WORLD ART on the Frozen Falls (data/world_r55/snow/falls.json).
##   ON: the Run 37/45 far + mid bands (s3_far, s3_mid) are hidden and three painted bands stand in their place (the far valley at scroll 0.008, two ice
##   walls at 0.04), each one picture that covers the whole climb (its height >= 360 + 2940 x scroll);  OFF: the room's bands exactly as Run 54.

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	R55World.log.clear()
	R55Scope.force = -1
	SnowRoom.entry = Vector2.INF


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	R55World.log.clear()
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load(on: bool) -> SnowRoom:
	F2Tunables.set_value(F2Tunables.R55_WORLD_ART, on)
	_room = (load("res://rooms/snow/falls.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for _i: int in 4:
		await get_tree().physics_frame
	return _room as SnowRoom


func _sprite(r: Node, nm: String) -> Sprite2D:
	var found: Array[Node] = r.find_children(nm, "Sprite2D", true, false)
	return found[0] as Sprite2D if not found.is_empty() else null


func test_off_the_falls_bands_are_run_54() -> void:
	var r: SnowRoom = await _load(false)
	assert_object(_sprite(r, "s3_mid")).is_not_null()
	assert_bool(_sprite(r, "s3_mid").visible).is_true()
	assert_bool(_sprite(r, "s3_far").visible).is_true()
	assert_object(_sprite(r, "R55_far")).override_failure_message("OFF: no painted band added").is_null()
	assert_array(R55World.log).is_empty()


func test_on_the_falls_get_the_painted_valley_and_walls() -> void:
	var r: SnowRoom = await _load(true)
	assert_bool(_sprite(r, "s3_mid").visible).override_failure_message("ON: the even wall is hidden").is_false()
	assert_bool(_sprite(r, "s3_far").visible).is_false()
	var top: float = float(-2940)
	for nm: String in ["R55_far", "R55_mid_l", "R55_mid_r"]:
		var s: Sprite2D = _sprite(r, nm)
		assert_object(s).override_failure_message("%s added" % nm).is_not_null()
		var f: float = r.far_factors[r.far_layers.find(s.get_parent())]
		var h: float = float(s.texture.get_height())
		assert_float(h).override_failure_message("%s covers the climb: %d px >= 360 + 2940 x %.3f" % [nm, int(h), f]).is_greater_equal(360.0 + absf(top) * f - 1.0)
		# at the foot (cam top 0) and at the top (cam top -2940) the picture's top edge is above the screen's (where it is opaque)
		if nm != "R55_far":
			assert_float(s.position.y + absf(top) * f).override_failure_message("%s: no top edge at the climb's top" % nm).is_less_equal(0.0)
			assert_float(s.position.y + h).override_failure_message("%s: no bottom edge at the foot" % nm).is_greater_equal(360.0)


func test_the_trail_block_gets_its_painting_only_on() -> void:
	F2Tunables.set_value(F2Tunables.R55_WORLD_ART, false)
	SnowRoom.entry = Vector2(3156.0, -34.0)
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for _i: int in 4:
		await get_tree().physics_frame
	assert_object(_sprite(_room, "R55_ground_under_fir")).override_failure_message("OFF: nothing added").is_null()
	_room.free()
	F2Tunables.set_value(F2Tunables.R55_WORLD_ART, true)
	_room = (load("res://rooms/snow/trail.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for _i: int in 4:
		await get_tree().physics_frame
	var s: Sprite2D = _sprite(_room, "R55_ground_under_fir")
	assert_object(s).override_failure_message("ON: the painting over the block under the fir").is_not_null()
	assert_vector(s.position).is_equal(Vector2(3259.0, 20.0))
	assert_int(s.z_index).override_failure_message("behind the hero, above the play picture (-40)").is_equal(-38)


func test_the_mountain_cavern_gets_its_third_panel_only_on() -> void:
	for on: bool in [false, true]:
		F2Tunables.set_value(F2Tunables.R55_WORLD_ART, on)
		SnowRoom.entry = Vector2(1300.0, 200.0)
		_room = (load("res://rooms/snow/mountain.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(_room)
		for _i: int in 4:
			await get_tree().physics_frame
		var s: Sprite2D = _sprite(_room, "mountain_mid_r53")
		if s != null:  # R53's cavern band (its look row ON by default)
			var p: String = s.texture.resource_path
			assert_bool(p.ends_with("mid_r55.png")).override_failure_message("%s: the band's picture is %s" % ["ON" if on else "OFF", p]).is_equal(on)
			assert_int(s.texture.get_width()).is_equal(1152)
		_room.free()
		_room = null
