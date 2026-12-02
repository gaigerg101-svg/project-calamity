extends GdUnitTestSuite
## Run 09 A3: the charged shot (right click held: sagitta_charge waits at full draw, the bow alone flashes white for BOW_FLASH_F ticks, the release
## fires sagitta_plasma with pick 31 water/water-jet at the bow) and the up-forward / down-forward drawings.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(80.0, FLOOR_Y)
	_hero.facing = 1
	await _wait(8)
	_hero.combat.select_weapon(&"sagitta")
	_hero.combat.set_option(&"infinite_mana", true)
	await _wait(2)


func _opaque_px(sheet: String) -> int:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sheet.get_basename() + ".json")) as Dictionary
	var frames: Array = meta["frames"] as Array
	var img: Image = (load(sheet) as Texture2D).get_image()
	var best: int = 0
	for fr: Variant in frames:
		var r: Dictionary = (fr as Dictionary)["frame"] as Dictionary
		var sub: Image = img.get_region(Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])))
		var n: int = 0
		for y: int in sub.get_height():
			for x: int in sub.get_width():
				if sub.get_pixel(x, y).a > 0.5:
					n += 1
		best = maxi(best, n)
	return best


func test_the_charged_effect_is_at_least_1_5x_the_normal_arrow() -> void:
	var jet: int = _opaque_px("res://assets/approved/fx/sagitta_jet_p31/sagitta_jet_p31.png")
	var arrow: int = _opaque_px("res://assets/approved/fx/sagitta_arrow_p29/sagitta_arrow_p29.png")
	print("r9_a3 area: jet %d px, arrow %d px, ratio %.2f" % [jet, arrow, float(jet) / float(maxi(arrow, 1))])
	assert_float(float(jet)).is_greater_equal(1.5 * float(arrow))


func test_holding_right_click_flashes_the_bow_then_fires_the_jet() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)  # Run 10 C1: a full charge is the laser now (tests/r10c_beam_test.gd); OFF = this Run 09 jet shot
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var shots0: int = _hero.combat.shots
	Input.action_press(&"attack_b")
	var flash_ticks: int = 0
	var first_flash: int = -1
	for t: int in 40:
		await _wait(1)
		if v.bow_layer.shown and v.bow_layer.flashing:
			flash_ticks += 1
			if first_flash < 0:
				first_flash = t
	Input.action_release(&"attack_b")
	var jet_seen: bool = false
	for t: int in 10:
		await _wait(1)
		for n: Node in get_tree().root.find_children("sagitta_jet_p31*", "", true, false):
			jet_seen = true
	print("r9_a3 charge: flash from tick %d for %d ticks, shots %d, jet %s" % [first_flash, flash_ticks, _hero.combat.shots - shots0, str(jet_seen)])
	assert_int(flash_ticks).override_failure_message("the bow never flashed").is_between(1, HeroPLVisual.BOW_FLASH_F)
	assert_int(_hero.combat.shots - shots0).is_greater(0)
	assert_bool(jet_seen).override_failure_message("pick 31 (the jet) did not play on the release").is_true()


func test_aiming_up_forward_and_down_forward_shows_their_drawings() -> void:
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	for want: String in ["bow_draw_upfwd", "bow_draw_downfwd"]:
		var dy: float = -70.0 if want.ends_with("upfwd") else 70.0
		_hero.input.mouse_override = _hero.global_position + Vector2(-28.0, -38.0) + Vector2(70.0, dy)
		await _wait(3)
		Input.action_press(&"attack_a")
		var seen: Dictionary = {}
		for t: int in 6:
			await _wait(1)
			seen[String(v.sprite.animation)] = true
		Input.action_release(&"attack_a")
		await _wait(40)
		print("r9_a3 aim %s: %s" % [want, str(seen.keys())])
		assert_bool(seen.has(want)).override_failure_message("aim %s showed %s" % [want, str(seen.keys())]).is_true()


## Run 09 aim bands (GG after b2): aiming straight up shows the UP drawings; in the air, straight down shows the DOWN drawings; the band holds
## while the aim stays within 8 degrees past its edge (hysteresis).
func test_the_up_and_down_bands_show_their_own_drawings() -> void:
	await _setup()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var chest: Vector2 = _hero.global_position + Vector2(-28.0, -38.0)
	_hero.input.mouse_override = chest + Vector2(4.0, -90.0)
	await _wait(3)
	Input.action_press(&"attack_a")
	var seen: Dictionary = {}
	for t: int in 6:
		await _wait(1)
		seen[String(v.sprite.animation)] = true
	Input.action_release(&"attack_a")
	await _wait(40)
	print("r9 bands up: %s" % str(seen.keys()))
	assert_bool(seen.has("bow_draw_up")).override_failure_message("up showed %s" % str(seen.keys())).is_true()
	Input.action_press(&"jump")
	await _wait(4)
	_hero.input.mouse_override = _hero.global_position + Vector2(-28.0, -38.0) + Vector2(4.0, 90.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	seen.clear()
	var dbg: Array[String] = []
	for t: int in 6:
		await _wait(1)
		seen[String(v.sprite.animation)] = true
		var rn: MoveRunner = _hero.combat.runner
		dbg.append("%s %s aim %s floor %s" % [String(rn.data.id) if rn.running else "-", String(v.sprite.animation), String(v.aim_dir), str(_hero.is_on_floor())])
	print("r9 bands down dbg: %s" % str(dbg))
	Input.action_release(&"attack_a")
	Input.action_release(&"jump")
	print("r9 bands down (air): %s" % str(seen.keys()))
	assert_bool(seen.has("bow_draw_down")).override_failure_message("down showed %s" % str(seen.keys())).is_true()
