extends GdUnitTestSuite
## Run 09 B2 (lane B, first part): Seraph Wings are a paper-doll layer on the back socket. Its root pixel sits on the back socket of
## every drawing the body can show (0 px gap), the old pixelfx pair stays hidden, the wings fold on the ground and beat on the double jump,
## and they come on from Inventory or from the old Loadout accessory slot alike.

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
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()  # Run 09 (lead): every suite that equips gear leaves Loadout and Inventory as it found them
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wings_on() -> HeroPLVisual:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true
	assert_bool(Inventory.buy(&"seraph_wings") or Inventory.owns(&"seraph_wings")).is_true()
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	return _hero.visual as HeroPLVisual


func _wing(v: HeroPLVisual) -> Dictionary:
	for l: Variant in v.gear_debug()["layers"] as Array:
		if String((l as Dictionary)["id"]) == "seraph_wings":
			return l as Dictionary
	return {}


func test_the_wing_root_sits_on_the_back_socket_of_every_drawing() -> void:
	var v: HeroPLVisual = _wings_on()
	await get_tree().physics_frame
	assert_dict(_wing(v)).is_not_empty()
	var sf: SpriteFrames = v.sprite.sprite_frames
	var checked: int = 0
	var off: Array[String] = []
	var missing: Array[String] = []
	if v.legs != null:
		v.legs.visible = false
	for face: int in [1, -1]:
		v.sprite.flip_h = face < 0
		for a: StringName in sf.get_animation_names():
			for i: int in sf.get_frame_count(a):
				v.sprite.animation = a
				v.sprite.frame = i
				v.paper_doll.update_layers()
				var w: Dictionary = _wing(v)
				if not bool(w["visible"]):
					missing.append("%s#%d" % [a, i])
					continue
				checked += 1
				if float(w["gap_px"]) != 0.0:
					off.append("%s#%d gap %s" % [a, i, w["gap_px"]])
	assert_int(checked).is_greater_equal(1400)
	assert_array(off).override_failure_message(str(off)).is_empty()
	assert_array(missing).override_failure_message("no back socket on %s" % str(missing)).is_empty()


func test_the_old_pixelfx_wings_stay_hidden_and_the_doll_folds_then_beats() -> void:
	var v: HeroPLVisual = _wings_on()
	for _i: int in 4:
		await get_tree().physics_frame
	assert_str(String(_wing(v)["pose"])).is_equal("fold")
	var fx: Node = _hero.find_child("AccessoryFx", true, false)
	if fx != null and fx.get(&"wings") != null:
		assert_bool((fx.get(&"wings") as AnimatedSprite2D).visible).is_false()
	Events.hero_jumped.emit(_hero.global_position, &"double")
	_hero.global_position.y -= 40.0  # in the air
	await get_tree().physics_frame
	var w: Dictionary = _wing(v)
	assert_int(int(w["flaps"])).is_equal(1)


func test_wings_from_the_old_loadout_slot_show_too() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true
	Loadout.set_value(&"accessory:0", &"seraph_wings")
	await get_tree().physics_frame
	assert_bool(_hero.visual is HeroPLVisual).is_true()
	assert_dict(_wing(_hero.visual as HeroPLVisual)).is_not_empty()
	Loadout.set_value(&"accessory:0", &"")
	assert_dict(_wing(_hero.visual as HeroPLVisual)).is_empty()
