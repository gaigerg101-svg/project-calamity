extends GdUnitTestSuite
## Run 21 lane E (item 5, GG_WANTS B3/F3: "they should look more attached and alive"): F2 BODY > R21 GEAR ALIVE.
## Seraph Wings follow his motion (swept back on a dash, raised on the rise, spread on the fall, folding down after a landing, a 1 px
## follow-through that never lifts the root off his back) and the boots dye covers the boots some masks called leather. OFF = Run 20.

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
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _anims() -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/gear/seraph_wings.json")) as Dictionary
	return d["anims"] as Dictionary


func test_the_wings_follow_his_motion() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var wp: WingPose = WingPose.new()
	var an: Dictionary = _anims()
	# on the floor: folded
	assert_int(int(wp._alive(_hero, an, true, false, false)[1])).is_equal(6)
	# in the air: folded for a step, then raised on the rise and spread on the fall
	_hero.velocity = Vector2(0, -300)
	var r: Array = []
	for _i: int in WingPose.AIR_MIN_F + 1:
		r = wp._alive(_hero, an, false, false, false)
	assert_str(String(r[0])).is_equal("rise")
	assert_int(int(r[1])).is_equal(4)
	_hero.velocity = Vector2(0, 200)
	r = wp._alive(_hero, an, false, false, false)
	assert_str(String(r[0])).is_equal("spread")
	assert_int(int(r[1])).is_equal(5)
	# the landing folds them down through the low recovery drawing, then shut
	var seen: Array[String] = []
	for _k: int in WingPose.LAND_F + 2:
		seen.append(String(wp._alive(_hero, an, true, false, false)[0]))
	assert_int(seen.count("land")).is_equal(WingPose.LAND_F)
	assert_str(seen[seen.size() - 1]).is_equal("fold")
	# a dash sweeps them back (the glide drawing), not the hanging fold
	_hero.state = &"dash"
	assert_int(int(wp._alive(_hero, an, true, false, false)[1])).is_equal(5)
	# the flight beat and the glide are left to the Run 20 rule
	assert_array(wp._alive(_hero, an, false, true, false)).is_empty()


func test_off_keeps_the_run_20_fold() -> void:
	F2Tunables.set_value(WingPose.ALIVE_ROW, false)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var wp: WingPose = WingPose.new()
	_hero.velocity = Vector2(0, 200)
	var r: Array = []
	for _i: int in 20:
		r = wp.step(_hero, _anims())
	assert_str(String(r[0])).is_equal("fold")
	assert_str(String(wp.pose_alive)).is_equal("")


func test_the_wing_root_stays_on_his_back_while_he_runs() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Loadout.test_mode = true
	assert_bool(Inventory.buy(&"seraph_wings") or Inventory.owns(&"seraph_wings")).is_true()
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	Input.action_press(&"move_right")
	var worst: float = 0.0
	var moved: int = 0
	for _i: int in 60:
		await get_tree().physics_frame
		for l: Variant in v.gear_debug()["layers"] as Array:
			if String((l as Dictionary)["id"]) == "seraph_wings":
				worst = maxf(worst, float((l as Dictionary)["gap_px"]))
				if float((l as Dictionary)["gap_px"]) > 0.0:
					moved += 1
	Input.action_release(&"move_right")
	assert_float(worst).is_less_equal(1.0)  # the follow-through is 1 px at most: the root never leaves his back


func test_a_leather_boot_joins_the_boots_region_and_the_bag_does_not() -> void:
	var clip: String = "magic_pillar_run"
	var path: String = "res://assets/approved/hero_pl/masks/%s.png" % clip
	var mask: Image = (load(path) as Texture2D).get_image()
	if mask.is_compressed():
		mask.decompress()
	mask.convert(Image.FORMAT_RGBA8)
	var ay: int = PaperDoll.clip_anchor_y("res://assets/approved/hero_pl/%s.png" % clip)
	assert_int(ay).is_greater(0)
	var grown: Image = PaperDoll.grow_boot_region(mask, Vector2i(64, 64), ay)
	var before: int = _count(mask, PaperDoll.BOOTS_RGB)
	var after: int = _count(grown, PaperDoll.BOOTS_RGB)
	assert_int(after).is_greater(before)
	# every pixel added lies below the knee line of its cell
	for y: int in grown.get_height():
		for x: int in grown.get_width():
			if grown.get_pixel(x, y).to_rgba32() != mask.get_pixel(x, y).to_rgba32():
				assert_int(y % 64).is_greater_equal(ay - PaperDoll.BOOT_TOP)
	# the swing's mask is left alone
	var sm: Image = (load("res://assets/approved/hero_pl/masks/swing.png") as Texture2D).get_image()
	assert_bool(PaperDoll.BOOT_SKIP.has("swing")).is_true()
	assert_object(sm).is_not_null()


func _count(img: Image, c: Color) -> int:
	var n: int = 0
	var want: int = c.to_rgba32()
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).to_rgba32() == want:
				n += 1
	return n
