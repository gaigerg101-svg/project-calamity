extends GdUnitTestSuite
## Run 09 B5: more gear, no new drawings. Two accessories add an air jump each (gear.json air_jumps, at most 3 air jumps in all with the
## wings), each with its own puff (lead picks 39 / 40). Four armour sets are coat + trousers dyes with a small stat (max HP, damage taken).
## Numbers printed for the report.

const ARMOUR: Array[StringName] = [&"ferrum_plate", &"ranger_leathers", &"arcanum_vestments", &"ichor_touched"]

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wear(ids: Array[StringName]) -> void:
	Loadout.test_mode = true
	for id: StringName in ids:
		Inventory.buy(id)
		assert_bool(Inventory.equip(id)).override_failure_message("equip %s" % id).is_true()


## Air jumps made on a tape of four jump taps, starting high in the air (so no tap is a ground jump).
func _air_jumps(ids: Array[StringName]) -> Array:
	_wear(ids)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y - 900.0), "crisp")
	await get_tree().physics_frame
	_hero.air_jumps_left = _hero.air_jump_max()
	AccessoryFx.spawned.clear()
	var rows: Array[Dictionary] = await MoveKit.play(get_tree(), MoveKit.tape(70, {"jump": [[10, 13], [24, 27], [38, 41], [52, 55]]}, {"preset": "crisp"}))
	var dj: int = int(rows[rows.size() - 1].get("dj", 0))
	var puffs: Dictionary = AccessoryFx.spawned.duplicate()
	MoveKit.drop(_hero)
	_hero = null
	await get_tree().physics_frame
	Inventory.reset_to_defaults()
	Loadout.reset_to_defaults()
	return [dj, puffs]


func test_each_jump_accessory_adds_one_air_jump_with_its_own_puff_and_three_is_the_most() -> void:
	var none: Array = await _air_jumps([])
	var gale: Array = await _air_jumps([&"gale_quill"])
	var sky: Array = await _air_jumps([&"skystep_anklet"])
	var both: Array = await _air_jumps([&"gale_quill", &"skystep_anklet"])
	var all3: Array = await _air_jumps([&"seraph_wings", &"gale_quill", &"skystep_anklet"])
	print("R9B5 air jumps on a 4-tap tape in the air: none %d, Gale Quill %d, Skystep Anklet %d, both %d, wings + both %d; puffs gale %s sky %s" % [
		int(none[0]), int(gale[0]), int(sky[0]), int(both[0]), int(all3[0]), (gale[1] as Dictionary).get(&"acc_gale_puff", 0), (sky[1] as Dictionary).get(&"acc_skystep_ring", 0)])
	assert_int(int(none[0])).is_equal(0)
	assert_int(int(gale[0])).is_equal(1)
	assert_int(int(sky[0])).is_equal(1)
	assert_int(int(both[0])).is_equal(2)
	assert_int(int(all3[0])).is_equal(3)
	assert_int(int((gale[1] as Dictionary).get(&"acc_gale_puff", 0))).is_equal(1)
	assert_int(int((sky[1] as Dictionary).get(&"acc_skystep_ring", 0))).is_equal(1)
	assert_int(int((gale[1] as Dictionary).get(&"acc_skystep_ring", 0))).is_equal(0)


func test_air_jumps_never_pass_three() -> void:
	_wear([&"seraph_wings", &"gale_quill", &"skystep_anklet"])
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	assert_int(_hero.air_jump_max()).is_equal(Hero.MAX_AIR_JUMPS)
	assert_int(Hero.MAX_AIR_JUMPS).is_equal(3)


func test_each_armour_set_dyes_coat_and_trousers_with_palette_colours_and_gives_its_stat() -> void:
	var pal: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json")) as Dictionary
	var legal: Dictionary = {}
	for k: String in ["master", "extended"]:
		for m: Variant in pal[k] as Array:
			legal[String((m as Dictionary)["hex"]).trim_prefix("#")] = true
	var strip: Image = (load("res://assets/approved/hero_pl/idle.png") as Texture2D).get_image()
	var mask: Image = (load("res://assets/approved/hero_pl/masks/idle.png") as Texture2D).get_image()
	strip.convert(Image.FORMAT_RGBA8)
	mask.convert(Image.FORMAT_RGBA8)
	_wear([])
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var base_hp: int = _hero.max_hp
	for id: StringName in ARMOUR:
		var row: Dictionary = Inventory.item(id)
		assert_dict(row).is_not_empty()
		var look: Dictionary = row["look"] as Dictionary
		var out: Image = PaperDoll.dye_image(strip, mask, look["dye"] as Dictionary, look.get("glow", {}) as Dictionary)
		var off: int = 0
		var changed: int = 0
		for y: int in out.get_height():
			for x: int in out.get_width():
				var c: Color = out.get_pixel(x, y)
				if c.a8 == 0:
					continue
				if not legal.has(c.to_html(false)):
					off += 1
				if c != strip.get_pixel(x, y):
					changed += 1
		assert_int(off).override_failure_message("%s: %d off-palette pixels" % [id, off]).is_equal(0)
		assert_int(changed).override_failure_message("%s dyed nothing" % id).is_greater(200)
		Inventory.buy(id)
		assert_bool(Inventory.equip(id)).is_true()
		var dyes: Dictionary = _hero.visual.gear_debug()["dyes"] as Dictionary
		assert_bool(dyes.has("coat") and dyes.has("trousers")).override_failure_message("%s: %s" % [id, dyes]).is_true()
		var st: Dictionary = row["stats"] as Dictionary
		assert_int(_hero.max_hp).is_equal(base_hp + int(st.get("max_hp", 0)))
		# damage taken over 10 hits of 1
		var taken: int = 0
		for _i: int in 10:
			taken += _hero.armour_damage(1)
		print("R9B5 %s: max HP %d, 10 hits of 1 -> %d damage" % [id, _hero.max_hp, taken])
		assert_int(taken).is_equal(roundi(10.0 * float(st.get("damage_taken_mult", 1.0))))
	Inventory.unequip(&"armor")
	assert_int(_hero.max_hp).is_equal(base_hp)
