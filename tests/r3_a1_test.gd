extends GdUnitTestSuite
## Run 03 A1 (GG, 8 Nov): "Both feet stay the same through the jump. The legs must move." + the dash overhaul + "the awakened look never shows".
##   the air legs: rise / apex / fall / dive / double jump / glide each have their own drawings, with drawn lean variants (no rotation)
##   the new dash pose (squash on the first tick, lunge, stretch on the last) and the 3 dash effect variants (F2 DASH FX 0..3)
##   the awakened look on the rig: stage 0..6 changes the hair overlay and the gold overlay, the flash and the halo fire on awakening_changed
## Measured on the real hero: which drawings the Visual rows of a tape say, the nodes the effects make.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const RIG_DIR: String = "res://assets/approved/hero_rig/"

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.awakening = 0
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"move_down", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	GameState.awakening = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _rv() -> HeroRigVisual:
	return _hero.visual as HeroRigVisual


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary


func _effect_nodes(id: String) -> int:
	return get_tree().root.find_children(id, "AnimatedSprite2D", true, false).size()


func _play(length: int, holds: Dictionary) -> Array:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var bridge: Node = get_tree().root.get_node("Bridge")
	bridge.call("play", MoveKit.tape(length, holds, {"preset": "crisp"}))
	while bridge.get("playing"):
		await get_tree().physics_frame
	var hero_rows: Array[Dictionary] = []
	var vis_rows: Array[Dictionary] = []
	for r: Dictionary in (bridge.get("log_rows") as Array[Dictionary]):
		hero_rows.append(r["Hero"] as Dictionary)
		vis_rows.append(r["Visual"] as Dictionary)
	return [hero_rows, vis_rows]


# ---------------------------------------------------------------- the sheets
func test_the_sheets_have_every_new_air_drawing_with_lean_variants_and_the_weapons_put_away() -> void:
	var legs: Dictionary = _json(RIG_DIR + "legs.json")["animations"] as Dictionary
	var upper: Dictionary = _json(RIG_DIR + "upper.json")["animations"] as Dictionary
	var counts: Dictionary = {"a_rise": 4, "a_apex": 4, "a_fall": 4, "a_fast": 4, "a_dj": 9, "a_glide": 4, "dash_n": 5}
	for a: String in counts.keys():
		assert_bool(legs.has(a)).override_failure_message("legs sheet has no %s" % a).is_true()
		assert_int(int((legs[a] as Dictionary)["count"])).override_failure_message(a).is_equal(int(counts[a]))
		for suffix: String in ["", "~bow", "~dag", "~none"]:
			assert_bool(upper.has(a + suffix)).override_failure_message("upper sheet has no %s%s" % [a, suffix]).is_true()
	for a: String in ["a_rise", "a_apex", "a_fall"]:
		for lean: String in ["_f", "_b"]:
			assert_bool(legs.has(a + lean)).override_failure_message("no lean variant %s%s" % [a, lean]).is_true()
	assert_int(int((legs["a_dj"] as Dictionary)["tick_to_frame"].size())).is_equal(25)  # 9 drawings, 25 ticks: not the first jump's 3
	assert_bool(bool((legs["dash_n"] as Dictionary).get("full", false))).is_true()


func test_every_air_drawing_is_a_different_pose_not_the_same_feet() -> void:
	# the legs sheet: the drawings of rise, apex, fall and dive differ from each other (GG: "both feet stay the same")
	var meta: Dictionary = _json(RIG_DIR + "legs.json")
	var tex: Image = (load(RIG_DIR + "legs.png") as Texture2D).get_image()
	var cell: Array = meta["cell"]
	var cols: int = int(meta["atlas_cols"])
	var legs: Dictionary = meta["animations"] as Dictionary
	var sigs: Dictionary = {}
	for a: String in ["a_rise", "a_apex", "a_fall", "a_fast", "a_dj", "a_glide"]:
		var spec: Dictionary = legs[a] as Dictionary
		var gi: int = int(spec["first"]) + int(spec["count"]) / 2
		var r: Rect2i = Rect2i((gi % cols) * int(cell[0]), (gi / cols) * int(cell[1]), int(cell[0]), int(cell[1]))
		sigs[a] = tex.get_region(r).get_data()
	var names: Array = sigs.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			assert_bool(sigs[names[i]] == sigs[names[j]]).override_failure_message("%s and %s have the same legs" % [names[i], names[j]]).is_false()


# ---------------------------------------------------------------- the air picks
func test_the_air_pose_is_picked_by_the_state_and_the_lean_by_the_way_he_travels() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 300.0), "crisp")
	await _wait(2)
	var rv: HeroRigVisual = _rv()
	_hero.double_jump_tick = -100
	_hero.facing = 1
	var hang: float = 69.0
	_hero.velocity = Vector2(0.0, -300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_rise")
	_hero.velocity = Vector2(0.0, 10.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_apex")
	_hero.velocity = Vector2(0.0, 300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fall")
	_hero.fast_falling = true
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fast")
	_hero.fast_falling = false
	# the lean: forward (the way he faces), backwards, and back to straight with a hysteresis
	_hero.velocity = Vector2(200.0, 300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fall_f")
	_hero.velocity = Vector2(40.0, 300.0)  # between half the threshold and the threshold: it keeps leaning
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fall_f")
	_hero.velocity = Vector2(10.0, 300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fall")
	_hero.velocity = Vector2(-200.0, -300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_rise_b")
	# the double jump wins for its 25 ticks, then the normal pose comes back
	_hero.velocity = Vector2(0.0, -300.0)
	_hero.double_jump_tick = _hero.tick - 3
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_dj")
	_hero.double_jump_tick = _hero.tick - 26
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_rise")
	# the F2 switches: the lean off = straight poses; new air legs off = the old drawings
	F2Tunables.set_value(&"r3_air_tilt", false)
	_hero.velocity = Vector2(200.0, 300.0)
	assert_str(String(rv.call("_pick_air", hang))).is_equal("a_fall")
	F2Tunables.set_value(&"r3_air_legs", false)
	await _wait(3)
	assert_str(String(rv.debug_state()["anim"])).is_not_equal("a_fall")


func test_a_real_jump_shows_rise_then_apex_then_fall_with_different_legs_each_time_and_the_old_drawings_come_back_off() -> void:
	var res: Array = await _play(90, {"jump": [[10, 24]]})
	var vis: Array[Dictionary] = res[1]
	var order: Array[String] = []
	for i: int in range(8, vis.size()):
		var a: String = String(vis[i]["anim"])
		if order.is_empty() or order[-1] != a:
			order.append(a)
	assert_array(order).override_failure_message("drawing order %s" % str(order)).contains_exactly(["idle", "a_rise", "a_apex", "a_fall", "land", "idle"])
	MoveKit.drop(_hero)
	F2Tunables.set_value(&"r3_air_legs", false)
	var res2: Array = await _play(90, {"jump": [[10, 24]]})
	var order2: Array[String] = []
	for i: int in range(8, (res2[1] as Array).size()):
		var a: String = String((res2[1] as Array[Dictionary])[i]["anim"])
		if order2.is_empty() or order2[-1] != a:
			order2.append(a)
	assert_array(order2).override_failure_message("old drawing order %s" % str(order2)).contains_exactly(["idle", "rise", "apex", "fall", "land", "idle"])


func test_a_real_double_jump_plays_its_nine_drawings_over_25_ticks_from_the_tick_of_the_air_jump() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["sigh"])
	await _wait(3)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(14)
	assert_bool(_hero.is_on_floor()).is_false()
	assert_int(_hero.double_jumps_total).is_equal(0)
	Input.action_press(&"jump")
	await _wait(1)
	Input.action_release(&"jump")
	await _wait(1)
	assert_int(_hero.double_jumps_total).is_equal(1)
	var frames: Array[int] = []
	var anims: Dictionary = {}
	for i: int in 26:
		await _wait(1)
		var st: Dictionary = _rv().debug_state()
		anims[String(st["anim"])] = true
		if String(st["anim"]) == "a_dj":
			frames.append(int(st["frame"]))
	assert_bool(anims.has("a_dj")).override_failure_message("anims seen %s" % str(anims.keys())).is_true()
	assert_int(frames.max()).is_equal(8)  # it reaches the last drawing
	for i: int in range(1, frames.size()):
		assert_int(frames[i]).override_failure_message("drawings %s" % str(frames)).is_greater_equal(frames[i - 1])  # forward only
	assert_int(frames.size()).is_between(20, 25)


# ---------------------------------------------------------------- the dash
func test_the_new_dash_squashes_on_the_first_tick_lunges_and_stretches_on_the_last() -> void:
	var res: Array = await _play(60, {"dash": [[10, 12]]})
	var hero_rows: Array[Dictionary] = res[0]
	var vis: Array[Dictionary] = res[1]
	var frames: Array[int] = []
	for i: int in vis.size():
		if String(hero_rows[i]["state"]) == "dash":
			assert_str(String(vis[i]["anim"])).is_equal("dash_n")
			assert_str(String(vis[i]["upper"])).is_equal("dash_n")
			frames.append(int(vis[i]["frame"]))
	assert_int(frames.size()).is_greater(6)
	assert_int(frames[0]).override_failure_message("the first tick of the dash: %s" % str(frames)).is_equal(0)  # the squash
	assert_int(frames[frames.size() - 1]).override_failure_message("the last tick: %s" % str(frames)).is_equal(4)  # the stretch
	for k: int in range(1, frames.size() - 1):
		assert_int(frames[k]).override_failure_message("lunge drawings %s" % str(frames)).is_between(1, 3)
	var seen: Dictionary = {}
	for f: int in frames:
		seen[f] = true
	assert_int(seen.size()).is_equal(5)  # squash, three lunges, stretch: all five were on screen
	MoveKit.drop(_hero)
	F2Tunables.set_value(&"r3_dash_pose", false)
	var res2: Array = await _play(60, {"dash": [[10, 12]]})
	var any_old: bool = false
	for i: int in (res2[1] as Array).size():
		if String((res2[0] as Array[Dictionary])[i]["state"]) == "dash":
			any_old = any_old or String((res2[1] as Array[Dictionary])[i]["anim"]) == "dash"
	assert_bool(any_old).override_failure_message("NEW DASH POSE off shows the old dash drawing").is_true()


func test_the_four_dash_sheets_and_the_halo_are_in_the_catalog_and_load() -> void:
	for id: StringName in [&"dash_wind", &"dash_kick", &"dash_burst", &"dash_thin", &"awaken_halo"]:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("catalog has no %s" % id).is_true()
		var sp: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, Vector2(40.0, 40.0), 1)
		assert_object(sp).override_failure_message("%s does not spawn" % id).is_not_null()
		sp.queue_free()


# ---------------------------------------------------------------- the awakened look
func test_the_mask_sheet_is_data_with_hair_eyes_and_veins_in_every_page() -> void:
	var meta: Dictionary = _json(RIG_DIR + "upper.json")
	var pages: Array = meta["pages"] as Array
	for i: int in pages.size():
		var path: String = RIG_DIR + ("upper_awaken.png" if i == 0 else "upper_awaken_%d.png" % i)
		assert_bool(ResourceLoader.exists(path)).override_failure_message("missing %s" % path).is_true()
		var side: Dictionary = _json(path.replace(".png", ".json"))
		assert_bool(String(side.get("exempt", "")).begins_with("pixel-ok:")).override_failure_message("%s needs its pixel-ok sidecar" % path).is_true()
	var img: Image = (load(RIG_DIR + "upper_awaken.png") as Texture2D).get_image()
	var hair: int = 0
	var eye: int = 0
	var vein: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var b: int = roundi(c.b * 255.0)
			if roundi(c.r * 255.0) > 0:
				hair += 1
			elif b > 200:
				eye += 1
			elif b > 100:
				vein += 1
	assert_int(hair).is_greater(500)
	assert_int(eye).is_greater(5)
	assert_int(vein).is_greater(50)


func test_the_stage_changes_the_hair_overlay_and_the_gold_overlay_and_stage_0_is_the_plain_hero() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(4)
	var rv: HeroRigVisual = _rv()
	assert_int(rv.look_stage).is_equal(0)
	assert_bool(rv.awaken_hair.visible).is_false()
	assert_bool(rv.awaken_glow.visible).is_false()
	var limits: Array[float] = [0.0, 10.0, 25.0, 50.0, 78.0, 100.0, 100.0]
	for stage: int in range(1, 7):
		GameState.awakening = stage
		await _wait(3)
		assert_int(rv.look_stage).is_equal(stage)
		assert_bool(rv.awaken_hair.visible).override_failure_message("stage %d: no white hair" % stage).is_true()
		var m: ShaderMaterial = rv.awaken_hair.material as ShaderMaterial
		assert_float(float(m.get_shader_parameter(&"limit"))).is_equal(limits[stage])
		assert_object(m.get_shader_parameter(&"mask_tex")).is_not_null()
		# the gold overlay: hand lines from stage 4, the eyes from stage 6 (or a flash)
		var g: ShaderMaterial = rv.awaken_glow.material as ShaderMaterial
		assert_float(float(g.get_shader_parameter(&"veins"))).is_equal(1.0 if stage >= 4 else 0.0)
		if rv.flash_f == 0 and rv.eye_f == 0:
			assert_float(float(g.get_shader_parameter(&"eyes"))).is_equal(1.0 if stage >= 6 else 0.0)
		# zero-mixel: the overlays sit at scale 1, rotation 0 like the hero's own layers
		assert_vector(rv.awaken_hair.scale).is_equal(Vector2.ONE)
		assert_float(rv.awaken_hair.rotation).is_equal(0.0)
		assert_vector(rv.awaken_glow.scale).is_equal(Vector2.ONE)
		# the white hair sits on the upper body's drawing and flips with it
		assert_str(String(rv.awaken_hair.animation)).is_equal(String(rv.sprite.animation))
		assert_int(rv.awaken_hair.frame).is_equal(rv.sprite.frame)
		assert_bool(rv.awaken_hair.flip_h == rv.sprite.flip_h).is_true()
		assert_vector(rv.awaken_hair.offset).is_equal(rv.sprite.offset)
	GameState.awakening = 0
	await _wait(3)
	assert_bool(rv.awaken_hair.visible).is_false()


func test_the_f2_slider_and_the_g_key_make_the_look_without_touching_the_game_or_the_damage() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(3)
	var rv: HeroRigVisual = _rv()
	F2Tunables.set_value(&"r3_awaken", 4.0)
	await _wait(2)
	assert_int(rv.look_stage).is_equal(4)
	assert_int(GameState.awakening).is_equal(0)  # a look override: the game's awakening (and the damage) are untouched
	assert_float(GameState.damage_mult()).is_equal(1.0)
	F2Tunables.set_value(&"r3_awaken", 0.0)
	await _wait(2)
	assert_int(rv.look_stage).is_equal(0)
	_hero.awakened = true  # the G key / the Open Vial = the full look
	await _wait(2)
	assert_int(rv.look_stage).is_equal(6)
	_hero.awakened = false
	await _wait(2)
	assert_int(rv.look_stage).is_equal(0)
	GameState.awakening = 5  # the game's awakening and the slider: the higher one shows
	F2Tunables.set_value(&"r3_awaken", 2.0)
	await _wait(2)
	assert_int(rv.look_stage).is_equal(5)


func test_awakening_changed_makes_a_gold_flash_and_a_halo_over_the_head_the_moment_it_fires() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(4)
	var rv: HeroRigVisual = _rv()
	assert_int(rv.flash_f).is_equal(0)
	assert_int(rv.halos_spawned).is_equal(0)
	GameState.awaken(1)  # the Golem kill calls this
	assert_int(rv.flash_f).override_failure_message("the flash starts on the signal, not a tick later").is_greater(20)
	assert_int(rv.halos_spawned).is_equal(1)
	assert_int(_effect_nodes("awaken_halo")).is_equal(1)
	await _wait(2)
	assert_bool(rv.awaken_glow.visible).is_true()  # the hair flashes gold
	var g: ShaderMaterial = rv.awaken_glow.material as ShaderMaterial
	assert_float(float(g.get_shader_parameter(&"flash"))).is_equal(1.0)
	assert_float(rv.awaken_glow.self_modulate.r).is_greater(HeroRigVisual.AW_GLOW)  # HDR: only emissive things go above 1.0, brighter at the peak
	assert_int(rv.halos_spawned).is_equal(1)  # one step, one halo (the stage compare does not fire a second one)
	await _wait(HeroRigVisual.AW_FLASH_TICKS + 4)
	assert_int(rv.flash_f).is_equal(0)
	assert_float(float(g.get_shader_parameter(&"flash"))).is_equal(0.0)
	# the switch off
	F2Tunables.set_value(&"r3_awaken_flash", false)
	GameState.awaken(1)
	assert_int(rv.flash_f).is_equal(0)
	assert_int(rv.halos_spawned).is_equal(1)


func test_the_gold_eyes_flash_on_strong_moves_from_stage_3_only() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(3)
	var rv: HeroRigVisual = _rv()
	for id: String in ["ferrum_slash_3", "arcanum_beam", "arcanum_burst", "sagitta_heavy", "umbra_flurry_3", "umbra_blink"]:
		assert_bool(rv.call("_strong", load("res://data/attacks/%s.tres" % id))).override_failure_message("%s should flash the eyes" % id).is_true()
	for id: String in ["ferrum_slash_1", "ferrum_slash_2", "arcanum_bolt_r", "umbra_flurry_l", "ferrum_dash_slash", "umbra_dash"]:  # (Run 04B A5: a dash is never gold)
		assert_bool(rv.call("_strong", load("res://data/attacks/%s.tres" % id))).override_failure_message("%s should not" % id).is_false()
	# live: the third sword hit at stage 4 flashes the eyes, at stage 2 it does not
	GameState.awakening = 4
	await _wait(2)
	_hero.combat.set_slot(&"a", &"ferrum")
	var flashed: bool = false
	Input.action_press(&"attack_a")
	for i: int in 70:
		await _wait(1)
		flashed = flashed or rv.eye_f > 0
	Input.action_release(&"attack_a")
	assert_bool(flashed).override_failure_message("a held sword combo reaches its finisher: the eyes flash").is_true()
	await _wait(60)
	GameState.awakening = 2
	await _wait(2)
	flashed = false
	Input.action_press(&"attack_a")
	for i: int in 70:
		await _wait(1)
		flashed = flashed or rv.eye_f > 0
	Input.action_release(&"attack_a")
	assert_bool(flashed).override_failure_message("stage 2: no eye flash").is_false()


func test_only_the_games_awakening_makes_the_flash_not_the_slider_or_the_g_key() -> void:
	# Run 04B A5 (GG: "remove the gold thing on the dash"): the flash and the halo are the moment GameState.awakening grows, nothing else
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(2)
	var rv: HeroRigVisual = _rv()
	_hero.awakened = true  # the G key / the Open Vial / a saved F2 setting: the look changes, no flash
	await _wait(6)
	assert_int(rv.look_stage).is_equal(6)
	assert_int(rv.flash_f).is_equal(0)
	assert_int(rv.halos_spawned).is_equal(0)
	_hero.awakened = false
	await _wait(30)
	F2Tunables.set_value(&"r3_awaken", 3.0)  # the F2 slider
	await _wait(6)
	assert_int(rv.look_stage).is_equal(3)
	assert_int(rv.halos_spawned).is_equal(0)
	GameState.awaken(1)  # the Golem kill: the one moment that flashes
	await _wait(3)
	assert_int(rv.halos_spawned).is_equal(1)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_menu"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
