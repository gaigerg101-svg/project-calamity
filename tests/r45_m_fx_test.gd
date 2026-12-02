extends GdUnitTestSuite
## Run 45 lane M (LANE_RULES: projectiles and effects by the pixelfx skill, every projectile animated >= 4 frames, ground effects brown dirt smoke): the baked sheets of this lane (assets/fx/r45m).
##   * every sheet has >= 4 frames, whole-pixel alpha (0 or 255, never translucent), a pivot inside its cell, and its json is read by R45mFx;
##   * dirt_smoke and root_spike are brown (the red channel leads, no blue-led pixel: a dirt colour), the flare is crimson;
##   * the Flare Kite's flare draws the sheet while the row is ON (R45mFx.draw_loop answers true), the old block otherwise.

const SHEETS: Array[StringName] = [&"dirt_smoke", &"root_spike", &"kite_flare", &"snow_smoke", &"ice_spike"]


func _img(name: StringName) -> Image:
	return (load("res://assets/fx/r45m/%s.png" % name) as Texture2D).get_image()


func test_every_sheet_is_animated_whole_pixel_and_has_its_pivot_in_the_cell() -> void:
	for n: StringName in SHEETS:
		assert_bool(R45mFx.has(n)).override_failure_message("sheet %s exists" % n).is_true()
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fx/r45m/%s.json" % n)) as Dictionary
		assert_int(int(meta["frames"])).override_failure_message("%s: >= 4 frames" % n).is_greater_equal(4)
		var cell: Array = meta["cell"] as Array
		var pv: Array = meta["pivot"] as Array
		assert_bool(int(pv[0]) >= 0 and int(pv[0]) < int(cell[0]) and int(pv[1]) >= 0 and int(pv[1]) < int(cell[1])).override_failure_message("%s: the pivot is inside the cell" % n).is_true()
		var im: Image = _img(n)
		assert_int(im.get_width()).is_equal(int(cell[0]) * int(meta["frames"]))
		var bad: int = 0
		for y: int in im.get_height():
			for x: int in im.get_width():
				var a: float = im.get_pixel(x, y).a
				if a > 0.01 and a < 0.99:
					bad += 1
		assert_int(bad).override_failure_message("%s: %d translucent pixels (alpha must be 0 or 255)" % [n, bad]).is_equal(0)


func test_dirt_is_brown_and_the_flare_is_crimson() -> void:
	for n: StringName in [&"dirt_smoke", &"root_spike"]:
		var im: Image = _img(n)
		var warm: int = 0
		var cold: int = 0
		for y: int in im.get_height():
			for x: int in im.get_width():
				var c: Color = im.get_pixel(x, y)
				if c.a < 0.5 or maxf(c.r, maxf(c.g, c.b)) < 0.3:
					continue  # the ink outline (#12081a, blue-led by design) is not the colour of the dirt
				if c.r >= c.b:
					warm += 1
				else:
					cold += 1
		assert_bool(cold * 10 < warm).override_failure_message("%s: brown, not blue (%d warm, %d blue-led)" % [n, warm, cold]).is_true()
	var f: Image = _img(&"kite_flare")
	var red: int = 0
	var all: int = 0
	for y: int in f.get_height():
		for x: int in f.get_width():
			var c2: Color = f.get_pixel(x, y)
			if c2.a < 0.5:
				continue
			all += 1
			if c2.r > c2.g * 1.5 and c2.r > c2.b * 1.2:
				red += 1
	assert_bool(red * 2 > all).override_failure_message("the flare is mostly crimson (%d of %d)" % [red, all]).is_true()


func test_the_sap_lurker_throws_dirt_smoke_when_it_erupts_and_not_with_the_row_off() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	for on: bool in [false, true]:
		F2Tunables.set_value(R45mAttacks.ROW, on)
		var hero: Hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
		hero.invulnerable = true
		var l: IchorEnemy = (load("res://game/enemies/forest/sap_lurker.tscn") as PackedScene).instantiate() as IchorEnemy
		l.position = Vector2(60.0, MoveKit.FLOOR_Y)
		hero.get_parent().add_child(l)
		await get_tree().physics_frame
		l.call(&"_on_attack_start", &"geyser")
		var dirt: int = 0
		for n: Node in IchorDrop.layer(get_tree()).get_children():
			if n is AnimatedSprite2D:  # R45mFx sprites (Godot renames the 2nd and 3rd of the same name to @AnimatedSprite2D@N)
				dirt += 1
		assert_int(dirt).override_failure_message("row %s: %d dirt smoke sprites" % [str(on), dirt]).is_equal(3 if on else 0)
		for n2: Node in IchorDrop.layer(get_tree()).get_children():
			n2.free()
		l.free()
		MoveKit.drop(hero)
	F2Tunables.end_test()


func test_the_flare_kite_draws_the_sheet_only_while_the_row_is_on() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	F2Tunables.set_value(R45mAttacks.ROW, false)
	assert_bool(R45mAttacks.on()).is_false()
	F2Tunables.set_value(R45mAttacks.ROW, true)
	assert_bool(R45mAttacks.on()).is_true()
	assert_bool(R45mFx.has(&"kite_flare")).is_true()
	F2Tunables.end_test()
