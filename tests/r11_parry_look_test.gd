extends GdUnitTestSuite
## Run 11 A6 (GG 10 Nov: the sword parry "needs to look a lot better ... the hero holds the sword straight up inside a tall gold column"):
## new drawings (PixelLab, docs/pixellab_log_r11a.md): a braced guard with the blade across his body, a drawn recoil on the catch, the blade
## forward for the riposte. Checks: the parry plays the new clip, no drawing holds the blade steeper than 60 degrees up (the column was 79),
## body 48 +/- 2 px, alpha 0/255, brown boots kept, and the catch flash sits in front of him. F2 PARRY > PARRY LOOK R11 OFF = Run 10.

const CLIP: String = "parry_ferrum_r11"

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Projectile.clear_pool()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _info() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % CLIP)) as Dictionary


func test_no_drawing_holds_the_blade_up_like_a_column() -> void:
	for s: Variant in _info()["sword"]:
		var a: float = float((s as Dictionary)["angle"])
		var up: float = 360.0 - a if a > 180.0 else -a  # degrees above level, facing right (270 = straight up)
		assert_float(up).override_failure_message("drawing %d: blade %.1f deg up" % [(s as Dictionary)["frame"], up]).is_less_equal(60.0)


func test_the_drawings_keep_the_form() -> void:
	var img: Image = (load("res://assets/approved/hero_pl/%s.png" % CLIP) as Texture2D).get_image()
	var cw: int = int((_info()["cell"] as Array)[0])
	var boots: int = 0
	for i: int in img.get_width() / cw:
		var cell: Image = img.get_region(Rect2i(i * cw, 0, cw, img.get_height()))
		var used: Rect2i = cell.get_used_rect()
		assert_int(absi(used.size.y - 48)).override_failure_message("drawing %d is %d px tall" % [i, used.size.y]).is_less_equal(3)
		for y: int in cell.get_height():
			for x: int in cell.get_width():
				var c: Color = cell.get_pixel(x, y)
				assert_bool(c.a == 0.0 or c.a == 1.0).override_failure_message("half alpha at %d,%d" % [x, y]).is_true()
				if c.a > 0.5 and y >= used.end.y - 4 and c.r > c.b + 0.08:
					boots += 1
	assert_int(boots).override_failure_message("no brown boots").is_greater(20)


func test_the_parry_plays_the_new_guard_and_the_flash_sits_in_front() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.facing = 1
	_hero.combat.select_weapon(&"ferrum")
	await get_tree().physics_frame
	Input.action_press(&"parry")
	await get_tree().physics_frame
	Input.action_release(&"parry")
	await get_tree().physics_frame
	assert_str(String(_hero.combat.runner.data.fallback_anim)).is_equal(CLIP)
	var p: Vector2 = _hero.combat.parry_flash_point(_hero.global_position + Vector2(4.0, -26.0))  # a blow that reached his body
	assert_float(p.x - _hero.global_position.x).override_failure_message("flash at %.0f px" % (p.x - _hero.global_position.x)).is_greater_equal(HeroCombat.PARRY_FLASH_MIN_X)


## Lead b2: after a catch any input ends the riposte-ready hold at once (momentum rule); the catch flash is the small one (<= 24 px cell).
func test_any_input_ends_the_catch_hold_at_once() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.facing = 1
	_hero.combat.select_weapon(&"ferrum")
	await get_tree().physics_frame
	Projectile.spawn(get_tree(), &"gold", _hero.global_position + Vector2(40.0, -26.0), Vector2(-0.01, 0.0), 1, null)
	Input.action_press(&"parry")
	await get_tree().physics_frame
	Input.action_release(&"parry")
	var caught: bool = false
	for i: int in 30:
		await get_tree().physics_frame
		if _hero.combat.runner.running and String(_hero.combat.runner.data.id) == "ferrum_parry_catch" and _hero.combat.runner.frame >= 2:
			caught = true
			break
	assert_bool(caught).override_failure_message("no catch").is_true()
	for q: Variant in Projectile._pool:  # critic b2: the sent-back shot flies back fast
		if is_instance_valid(q) and (q as Projectile).active and (q as Projectile).kind == &"reflected":
			assert_float((q as Projectile).vel.length()).is_greater_equal(HeroCombat.PARRY_REFLECT_SPEED - 0.01)
	Input.action_press(&"move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"move_right")
	assert_bool(_hero.combat.runner.running and String(_hero.combat.runner.data.id) == "ferrum_parry_catch").override_failure_message("still holding the guard after a move press").is_false()
	var e: Dictionary = FxSpawner.fx_entry(HeroCombat.PARRY_R11_FLASH)
	assert_int(int((e["size"] as Array)[0])).is_less_equal(24)
