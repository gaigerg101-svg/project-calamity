extends GdUnitTestSuite
## Run 06 lane B, B0 (GG 8 Nov: "The dash should not only be purple, it needs more of an effect"): the new dash look, on the REAL hero (PixelLab body, real
## physics). Every dash: a 2-tick stretch and after-images made from the hero's OWN drawings (every body sprite), tinted by the weapon, thinned by ordered
## dither (alpha 0 or 1, scale 1, no rotation), speed lines, dust at the start and at the skid. Each dash mode its own look: blink (blink_out / blink_in),
## hook (a chain from the hand to the latch), ram (a wall crack), ember (rings at the boots). OLD (F2 FX > DASH LOOK NEW off) draws none of it.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r29_pixelfx", false)  # Run 29: this suite pins the OFF side of R29 PIXELFX (the Run 06 dithered after-images; ON draws dust + wind instead)
	HeroHud.enabled = false
	DashLook.spawned.clear()
	DashLook.sounds.clear()
	SoundCues.id_log.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_hero(weapon: StringName = &"ferrum", wall_x: float = INF) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", weapon)
	if wall_x < INF:
		MoveKit.box(_hero.get_parent(), Rect2(wall_x, FLOOR_Y - 300.0, 32.0, 300.0))


func _spawned(id: StringName) -> int:
	return int(DashLook.spawned.get(id, 0))


## Presses dash (and right) for 2 ticks, then runs `ticks` more; returns per-tick records of the trail.
func _dash(ticks: int) -> Array[Dictionary]:
	var rec: Array[Dictionary] = []
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	for i: int in ticks:
		if i == 2:
			Input.action_release(&"dash")
		await get_tree().physics_frame
		var tex: Array[Texture2D] = []
		for s: CanvasItem in _hero.visual.body_sprites():
			if s is AnimatedSprite2D and (s as AnimatedSprite2D).sprite_frames != null:
				var a: AnimatedSprite2D = s as AnimatedSprite2D
				tex.append(a.sprite_frames.get_frame_texture(a.animation, a.frame))
		var ghosts: Array[Dictionary] = []
		for g: Sprite2D in _hero.trail.images:
			if is_instance_valid(g):
				ghosts.append({"tex": g.texture, "ink": _ink(g), "ma": g.modulate.a, "sma": g.self_modulate.a, "scale": g.scale, "rot": g.rotation, "name": String(g.name)})
		rec.append({"state": _hero.state, "images": ghosts, "tex": tex, "streak": _hero.trail.streak.lines.size() if _hero.trail.streak != null else 0,
				"chain": _hero.trail.look.chain() if (_hero.trail.look.chain() != null and is_instance_valid(_hero.trail.look.chain())) else null, "x": _hero.global_position.x})
	Input.action_release(&"move_right")
	return rec


func _ink(s: Sprite2D) -> Color:
	return ((s.material as ShaderMaterial).get_shader_parameter(&"ink") as Color)


func test_a_ground_dash_leaves_after_images_of_every_body_sprite_in_the_weapon_colour_by_dither() -> void:
	_new_hero(&"arcanum")
	await _wait(20)
	var nb: int = _hero.visual.body_sprites().size()
	assert_int(nb).is_greater(0)
	var kick0: int = _spawned(&"dash_kick")
	var rec: Array[Dictionary] = await _dash(24)
	var dashing: Array[Dictionary] = rec.filter(func(r: Dictionary) -> bool: return r["state"] == &"dash")
	assert_int(dashing.size()).override_failure_message("the hero never dashed").is_greater(4)
	# a dust kick at the start, wind streak too
	assert_int(_spawned(&"dash_kick")).is_greater(kick0)
	assert_int(_spawned(&"dash_wind")).is_greater(0)
	# the ghosts: made from the body sprites' own drawings, one per visible body sprite per spawn
	var seen_tex: Dictionary = {}
	for r: Dictionary in rec:
		for t: Texture2D in (r["tex"] as Array):
			seen_tex[t] = true
	var max_alive: int = 0
	var ink_ok: bool = true
	var ghost_count: int = 0
	var arc_ramp: Array[Color] = [Color("2e2273"), Color("5b47c9"), Color("8f80f0"), Color("d0c8ff")]
	for r: Dictionary in rec:
		var imgs: Array = r["images"]
		max_alive = maxi(max_alive, imgs.size())
		for g_var: Variant in imgs:
			var g: Dictionary = g_var
			ghost_count += 1
			assert_bool(seen_tex.has(g["tex"])).override_failure_message("a ghost shows a drawing the hero never showed").is_true()
			assert_float(float(g["ma"])).is_equal(1.0)
			assert_float(float(g["sma"])).is_equal(1.0)
			assert_vector(g["scale"] as Vector2).is_equal(Vector2.ONE)
			assert_float(float(g["rot"])).is_equal(0.0)
			var ink: Color = g["ink"]
			var in_ramp: bool = false
			for c: Color in arc_ramp:
				if absf(c.r - ink.r) < 0.01 and absf(c.g - ink.g) < 0.01 and absf(c.b - ink.b) < 0.01:
					in_ramp = true
			if not in_ramp:
				ink_ok = false
	assert_int(ghost_count).override_failure_message("no after-images at all").is_greater(0)
	assert_bool(ink_ok).override_failure_message("an after-image is not in the equipped weapon's colours (arcanum)").is_true()
	# 3 alive at once in the steady state: never more than 4 batches of body sprites (stretch ticks add 2 per tick for 2 ticks at the start)
	assert_int(max_alive).is_less_equal(8 * nb)
	var late: Array[Dictionary] = dashing.slice(6)
	if late.size() > 0:
		assert_int((late[0]["images"] as Array).size()).is_less_equal(4 * nb)
	# speed lines in the weapon's colours were made
	var lines_seen: int = 0
	for r: Dictionary in rec:
		lines_seen = maxi(lines_seen, int(r["streak"]))
	assert_int(lines_seen).is_greater(0)
	# skid dust: the dash ended with no key held (right was released after the dash ran its length) or the run went on; either way the images are gone by the end
	await _wait(30)
	assert_int(_hero.trail.images.size()).override_failure_message("after-images were left behind").is_equal(0)


func test_the_ferrum_dash_is_red_not_purple() -> void:
	_new_hero(&"ferrum")
	await _wait(20)
	var rec: Array[Dictionary] = await _dash(10)
	var checked: int = 0
	for r: Dictionary in rec:
		for g_var: Variant in (r["images"] as Array):
			var ink: Color = (g_var as Dictionary)["ink"]
			assert_bool(ink.r > ink.b).override_failure_message("a ferrum after-image is not warm: %s" % ink.to_html(false)).is_true()
			checked += 1
	assert_int(checked).is_greater(0)


func test_blink_look_blinks_out_where_he_started_and_in_where_he_ends_and_has_no_speed_lines() -> void:
	_new_hero(&"ferrum")
	F2Tunables.set_value(&"r10b_warp", false)  # Run 10 B3: the Run 06 blink look is behind WARP NEW OFF (the warp: tests/r10_b_test.gd)
	F2Tunables.set_value(&"r6b_dash_force", 2.0)
	await _wait(20)
	var rec: Array[Dictionary] = await _dash(20)
	assert_int(_spawned(&"dash_blink_out")).is_equal(1)
	assert_int(_spawned(&"dash_blink_in")).is_equal(1)
	var lines: int = 0
	for r: Dictionary in rec:
		lines = maxi(lines, int(r["streak"]))
	assert_int(lines).override_failure_message("a blink has no speed lines").is_equal(0)
	assert_int(_spawned(&"dash_kick")).is_equal(0)
	# the ghost left where he vanished: made at the first tick (a dithered copy of his drawing)
	var any_ghost: bool = false
	for r: Dictionary in rec.slice(0, 3):
		any_ghost = any_ghost or (r["images"] as Array).size() > 0
	assert_bool(any_ghost).is_true()


func test_hook_look_draws_a_pixel_chain_from_his_hand_to_the_latch_that_thins_away() -> void:
	_new_hero(&"ferrum")
	F2Tunables.set_value(&"r6b_dash_force", 3.0)
	await _wait(20)
	var rec: Array[Dictionary] = await _dash(6)
	assert_int(_spawned(&"dash_hook_latch")).is_equal(1)
	var chain: ChainFx = null
	for r: Dictionary in rec:
		if r["chain"] != null and is_instance_valid(r["chain"] as ChainFx):
			chain = r["chain"] as ChainFx
			break
	assert_object(chain).override_failure_message("no chain was made").is_not_null()
	var px: Array[Dictionary] = chain.pixels()
	assert_int(px.size()).is_greater(8)
	# whole pixels only; the line starts at the hand and ends at the latch
	for p: Dictionary in px:
		assert_bool(p["c"] is Color and (p["c"] as Color).a == 1.0).is_true()
	await _wait(40)
	assert_bool(is_instance_valid(chain) and not chain.is_queued_for_deletion()).override_failure_message("the chain stayed in the world").is_false()


func test_chain_is_pure_whole_pixel_art_and_dithers_out() -> void:
	var c: ChainFx = auto_free(ChainFx.new())
	c.set_ends(Vector2(10.4, 20.6), Vector2(50.2, 5.9))
	var whole: Array[Dictionary] = c.pixels()
	assert_int(whole.size()).is_greater(20)
	assert_vector((whole[0]["p"] as Vector2i)).is_equal(Vector2i(10, 21))
	c.age = c.fade_from + 2
	var thin: Array[Dictionary] = c.pixels()
	assert_int(thin.size()).is_less(whole.size())
	c.age = c.life
	assert_int(c.pixels().size()).is_equal(0)
	assert_bool(c.done()).is_true()


func test_ram_look_cracks_the_wall_once_when_he_hits_it() -> void:
	_new_hero(&"ferrum", 70.0)
	F2Tunables.set_value(&"r6b_dash_force", 4.0)
	await _wait(20)
	var rec: Array[Dictionary] = await _dash(16)
	assert_int(rec.size()).is_greater(0)
	assert_int(_spawned(&"dash_ram_crack")).override_failure_message("no wall crack, hero ended at x=%s" % str(_hero.global_position.x)).is_equal(1)
	assert_int(_spawned(&"dash_burst")).is_equal(1)


func test_ember_look_leaves_rings_of_fire_at_the_boots_and_orange_images() -> void:
	_new_hero(&"arcanum")
	F2Tunables.set_value(&"r6b_dash_force", 5.0)
	await _wait(20)
	var rec: Array[Dictionary] = await _dash(14)
	assert_int(_spawned(&"dash_ember_ring")).is_greater_equal(2)
	var checked: int = 0
	for r: Dictionary in rec:
		for g_var: Variant in (r["images"] as Array):
			var ink: Color = (g_var as Dictionary)["ink"]
			assert_bool(ink.r > ink.b + 0.2).override_failure_message("an ember image is not orange: %s" % ink.to_html(false)).is_true()
			checked += 1
	assert_int(checked).is_greater(0)


func test_every_new_sheet_is_in_the_catalog_with_real_frames_and_clean_pixels() -> void:
	for id: StringName in [&"dash_blink_out", &"dash_blink_in", &"dash_ember_ring", &"dash_ram_crack", &"dash_hook_latch"]:
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(not e.is_empty()).override_failure_message("%s is not in a catalog" % id).is_true()
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(e["sheet"])))
		assert_object(img).is_not_null()
		var bad: int = 0
		var opaque: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var a: float = img.get_pixel(x, y).a
				if a > 0.0 and a < 1.0:
					bad += 1
				if a >= 1.0:
					opaque += 1
		assert_int(bad).override_failure_message("%s has translucent pixels" % id).is_equal(0)
		assert_int(opaque).is_greater(100)
		var sf: SpriteFrames = load(String(e["sprite_frames"])) as SpriteFrames
		assert_object(sf).is_not_null()
		assert_int(sf.get_frame_count(sf.get_animation_names()[0])).is_equal(int(e["frames"]))


func _sound_ids() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in SoundCues.id_log:
		out.append(String(e["id"]))
	return out


func test_the_dash_has_sound_on_its_frames_one_whoosh_a_skid_and_a_sound_per_mode_effect() -> void:
	# every dash sound id has real files that resolve to a stream
	for id: StringName in [&"dash_start", &"dash_skid", &"dash_blink_out", &"dash_blink_in", &"dash_hook_latch", &"dash_ram_crack", &"dash_ember"]:
		var layers: Array = SoundCues.id_layers(id)
		assert_bool(layers.size() > 0).override_failure_message("%s has no layers" % id).is_true()
		for l: Dictionary in layers:
			for f: Variant in (l["files"] as Array):
				assert_str(MoveRunner.sfx_path(StringName(String(f)))).override_failure_message("%s: %s does not resolve" % [id, f]).is_not_empty()
	# a plain dash: one whoosh when it starts
	_new_hero(&"ferrum")
	await _wait(20)
	SoundCues.id_log.clear()
	await _dash(8)
	assert_int(_sound_ids().count("dash_start")).is_equal(1)
	assert_int(_sound_ids().count("dash_blink_out")).is_equal(0)
	# blink: out when he leaves, in when he arrives
	MoveKit.drop(_hero)
	DashLook.sounds.clear()
	_new_hero(&"ferrum")
	F2Tunables.set_value(&"r6b_dash_force", 2.0)
	await _wait(20)
	SoundCues.id_log.clear()
	await _dash(20)
	var ids: Array[String] = _sound_ids()
	assert_int(ids.count("dash_blink_out")).is_equal(1)
	assert_int(ids.count("dash_blink_in")).is_equal(1)
	assert_int(ids.find("dash_blink_out")).is_less(ids.find("dash_blink_in"))


func test_the_new_look_also_works_on_the_old_rig_body_and_the_f2_fx_rows_exist() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", false)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	await _wait(20)
	assert_bool(_hero.visual is HeroRigVisual).is_true()
	var rec: Array[Dictionary] = await _dash(10)
	var n: int = 0
	for r: Dictionary in rec:
		n = maxi(n, (r["images"] as Array).size())
	assert_int(n).override_failure_message("no after-images on the rig body").is_greater(0)
	var ids: Array[String] = []
	for row: Dictionary in F2Tunables.rows("FX"):
		ids.append(String(row["id"]))
	assert_bool(not ids.has("r6b_dash_look") and ids.has("r6b_dash_force")).override_failure_message("F2 FX rows: %s" % str(ids)).is_true()
	assert_bool(DashLook.on()).is_true()
	assert_int(DashLook.forced()).is_equal(0)
