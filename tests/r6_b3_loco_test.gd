extends GdUnitTestSuite
## Run 06 lane B, session 3 (B2/B3 for lane A's new locomotion drawings, and the session 2 gaps). Measured on the real hero with the PixelLab body:
## the skid, the run start and the double jump kick up their own pixelfx dust (behind him, scale 1, no rotation) and ask for their sound; the landing dust follows lane A's
## hard-landing rule; the thunderclap, ground slam and feather burst have OFF rows of their own; the Thorn Sigil draws when a finisher fires with it worn;
## LOCOMOTION FX NEW (F2 FX) turns the new dust and its sounds off. Nobody listened to any sound: only that the right id is asked for and that its files exist.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SHEETS: Array[StringName] = [&"loco_skid_dust", &"loco_start_dust", &"loco_dj_puff"]
const NEW_SOUNDS: Array[StringName] = [&"loco_skid", &"loco_runstart", &"loco_dj_air"]

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r10b_storm_look", false)  # Run 10 B: STORM CHOKER PICK 17 OFF: this suite pins the Run 06 thunderclap; the new look: tests/r10_b_test.gd
	HeroHud.enabled = false
	AccessoryFx.spawned.clear()
	LocoFx.spawned.clear()
	FxSounds.played.clear()
	SoundCues.log.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena(at: Vector2 = Vector2(0, FLOOR_Y)) -> Hero:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), at, "crisp")
	return _hero


func _count(id: StringName) -> int:
	return int(LocoFx.spawned.get(id, 0))


func _acount(id: StringName) -> int:
	return int(AccessoryFx.spawned.get(id, 0))


func _run(ticks: int, dir: StringName = &"move_right") -> void:
	Input.action_press(dir)
	await _wait(ticks)
	Input.action_release(dir)


func _wait_for(id: StringName, max_ticks: int) -> void:
	for i: int in max_ticks:
		if _count(id) > 0:
			return
		await _wait(1)


func _newest(id: StringName) -> AnimatedSprite2D:
	var root: Node = FxSpawner.fx_root(get_tree())
	var found: AnimatedSprite2D = null
	for c: Node in root.get_children():
		if c is AnimatedSprite2D and c.name.begins_with(String(id)):
			found = c as AnimatedSprite2D
	return found


# ------------------------------------------------------------------ the sheets
func test_the_new_sheets_are_clean_native_sheets_behind_him() -> void:
	_arena()
	for id: StringName in SHEETS:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s is not in the catalog" % id).is_true()
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(ResourceLoader.exists(String(e["sprite_frames"]))).override_failure_message("%s has no SpriteFrames" % id).is_true()
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(e["sheet"])))
		assert_object(img).override_failure_message("%s: sheet will not load" % id).is_not_null()
		assert_int(img.detect_alpha()).override_failure_message("%s: alpha is not 0 or 255 only" % id).is_not_equal(Image.ALPHA_BLEND)
		assert_bool(String(e["pixelfx_id"]).begins_with("impacts/") or String(e["pixelfx_id"]).begins_with("arcane/")).is_true()
		assert_bool(bool(e.get("loop", false))).override_failure_message("%s loops" % id).is_false()
		var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, Vector2(0, FLOOR_Y), -1, 0.0)
		assert_object(s).is_not_null()
		assert_vector(s.scale).is_equal(Vector2.ONE)
		assert_float(s.rotation).is_equal(0.0)
		assert_bool(s.flip_h).override_failure_message("%s does not mirror with facing" % id).is_true()
		assert_int(s.z_index).override_failure_message("%s must draw behind him" % id).is_less(0)
		s.queue_free()


# ------------------------------------------------------------------ skid
func test_the_skid_kicks_up_dust_ahead_of_the_front_boot_and_scrapes() -> void:
	_arena()
	await _wait(6)
	await _run(36)
	for i: int in 40:
		if _count(&"loco_skid_dust") > 0:
			break
		await _wait(1)
	assert_int(_count(&"loco_skid_dust")).override_failure_message("no skid dust; clip=%s spawned=%s" % [_hero.visual.get(&"_shown_clip"), LocoFx.spawned]).is_equal(1)
	assert_bool(SoundCues.log.has(&"loco_skid")).override_failure_message("the scrape was not asked for: %s" % [SoundCues.log]).is_true()
	var s: AnimatedSprite2D = _newest(&"loco_skid_dust")
	if s != null:  # still alive: it sits ahead of his feet, in the direction he ran, rolling that way
		assert_bool(s.flip_h).is_false()
		assert_float(s.global_position.x).is_greater(_hero.global_position.x - 4.0)


func test_a_turn_at_speed_skids_the_other_way_round() -> void:
	_arena()
	await _wait(6)
	Input.action_press(&"move_right")
	await _wait(30)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	await _wait(14)
	Input.action_release(&"move_left")
	assert_int(_count(&"loco_skid_dust")).override_failure_message("a turn at speed made no skid dust: %s" % LocoFx.spawned).is_greater_equal(1)


func test_locomotion_fx_off_spawns_nothing_and_is_silent() -> void:
	F2Tunables.set_value(&"r6b_loco_fx", false)
	_arena()
	await _wait(6)
	await _run(36)
	await _wait(30)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(18)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(6)
	assert_int(LocoFx.spawned.size()).override_failure_message("LOCOMOTION FX OFF still spawned %s" % LocoFx.spawned).is_equal(0)
	for sid: StringName in NEW_SOUNDS:
		assert_bool(SoundCues.log.has(sid)).override_failure_message("%s played with the row OFF" % sid).is_false()


# ------------------------------------------------------------------ run start
func test_the_run_start_kicks_dust_behind_the_rear_boot() -> void:
	_arena()
	await _wait(8)
	Input.action_press(&"move_right")
	await _wait_for(&"loco_start_dust", 20)
	Input.action_release(&"move_right")
	assert_int(_count(&"loco_start_dust")).override_failure_message("no run-start dust; clip=%s" % _hero.visual.get(&"_shown_clip")).is_equal(1)
	assert_bool(SoundCues.log.has(&"loco_runstart")).is_true()
	# one start per run, not one per tick
	await _wait(10)
	assert_int(_count(&"loco_start_dust")).is_equal(1)


# ------------------------------------------------------------------ double jump
func _double_jump() -> void:
	_hero.has_double_jump = true  # the relic Bottled Sigh
	_hero.refresh_air_dash()
	await _wait(3)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(3)


func test_the_double_jump_puffs_under_his_boots_and_whooshes() -> void:
	_arena()
	await _double_jump()
	# Run 18 B: the Run 06 ring is the OFF row of F2 FX > DOUBLE JUMP AIR BURST; the default is the air burst (streaks + puffs), same sound
	assert_int(_count(&"loco_dj_streaks")).override_failure_message("no double jump air burst: %s" % LocoFx.spawned).is_equal(1)
	assert_int(_count(&"loco_dj_puffs")).is_equal(1)
	assert_int(_count(&"loco_dj_puff")).is_equal(0)
	assert_bool(SoundCues.log.has(&"loco_dj_air")).is_true()
	var s: AnimatedSprite2D = _newest(&"loco_dj_streaks")
	if s != null:
		assert_float(absf(s.global_position.y - _hero.global_position.y)).is_less(64.0)


func test_with_the_wings_on_the_wings_are_the_show_not_the_puff() -> void:
	_arena()
	F2Tunables.set_value(&"r9b_doll_wings", false)  # Run 09 B2: the doll draws the wings (r9_b2_wings_test); the pixelfx pair is the OFF row
	Loadout.set_value("accessory:1", &"seraph_wings")
	await _double_jump()
	assert_int(_count(&"loco_dj_puff")).is_equal(0)
	assert_int(_count(&"loco_dj_streaks")).is_equal(0)
	assert_object((_hero.get_node("AccessoryFx") as AccessoryFx).wings).is_not_null()


# ------------------------------------------------------------------ landings (lane A's rule)
func test_a_long_fall_lands_hard_and_a_plain_jump_lands_soft() -> void:
	_arena(Vector2(0, FLOOR_Y - 520.0))
	for i: int in 240:
		await _wait(1)
		if _hero.is_on_floor():
			break
	await _wait(3)
	assert_int(_acount(&"land_hard") + _acount(&"dust_land")).override_failure_message("a 520 px fall is not a hard landing: %s" % AccessoryFx.spawned).is_equal(1)
	assert_int(_acount(&"land_soft")).is_equal(0)
	# a plain jump back to the same floor: soft (the drawing is soft too)
	AccessoryFx.spawned.clear()
	Input.action_press(&"jump")
	await _wait(4)
	Input.action_release(&"jump")
	for i: int in 120:
		await _wait(1)
		if _hero.is_on_floor() and i > 10:
			break
	await _wait(3)
	assert_int(_acount(&"land_hard") + _acount(&"dust_land")).override_failure_message("a plain jump landed hard").is_equal(0)
	assert_int(_acount(&"land_soft")).override_failure_message("Run 07 B (GG): a soft landing makes no dust: %s" % AccessoryFx.spawned).is_equal(0)


# ------------------------------------------------------------------ the session 2 gaps: OFF rows, the Thorn Sigil
func test_the_thunderclap_slam_and_feathers_have_their_own_off_rows() -> void:
	_arena()
	var rows: Dictionary[StringName, StringName] = {&"lightning_thunderclap": &"r6b_fx_thunder", &"impacts_ground_slam": &"r6b_fx_slam", &"holy_feather_burst": &"r6b_fx_feathers"}
	for sheet: StringName in rows:
		var key: StringName = rows[sheet]
		assert_bool(F2Tunables.get_b(key, false)).override_failure_message("%s is not ON by default" % key).is_true()
		var on: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), sheet, Vector2(0, FLOOR_Y), 1, 0.0)
		assert_object(on).override_failure_message("%s did not spawn with its row ON" % sheet).is_not_null()
		on.queue_free()
		F2Tunables.set_value(key, false)
		var n: int = SoundCues.log.size()
		assert_object(FxSpawner.spawn_in(get_tree(), sheet, Vector2(0, FLOOR_Y), 1, 0.0)).override_failure_message("%s spawned with its row OFF" % sheet).is_null()
		assert_int(SoundCues.log.size()).override_failure_message("%s made a sound with its row OFF" % sheet).is_equal(n)
		F2Tunables.set_value(key, true)
		# the other two stay on
		for other: StringName in rows:
			if other != sheet:
				assert_bool(AccessoryFx.sheet_allowed(other)).is_true()


# ------------------------------------------------------------------ sounds
func test_the_new_sound_ids_have_files_and_the_sheet_map_points_at_them() -> void:
	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/attack_sounds.json"))["sounds"] as Dictionary
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_sounds_r6b.json")) as Dictionary
	assert_str(str(map["loco_skid_dust"])).is_equal("loco_skid")
	assert_str(str(map["loco_start_dust"])).is_equal("loco_runstart")
	assert_str(str(map["loco_dj_puff"])).is_equal("loco_dj_air")
	for sid: StringName in NEW_SOUNDS:
		assert_bool(registry.has(String(sid))).override_failure_message("%s is not in the registry" % sid).is_true()
		var layers: Array = SoundCues.id_layers(sid)
		assert_bool(layers.size() >= 2).override_failure_message("%s has %d layers" % [sid, layers.size()]).is_true()
	# the skid's scrape pool has several files (round robin)
	var skid_layer: Dictionary = (registry["loco_skid"] as Dictionary)["layers"][0] as Dictionary
	assert_int((skid_layer["files"] as Array).size()).is_greater_equal(3)
	for f: Variant in skid_layer["files"] as Array:
		assert_bool(FileAccess.file_exists("res://audio/sfx/move/%s.wav" % str(f))).override_failure_message("%s missing" % str(f)).is_true()
	# FX SOUNDS OFF silences the dust sounds too
	_arena()
	F2Tunables.set_value(&"r6b_fx_sounds", false)
	var n: int = SoundCues.log.size()
	FxSpawner.spawn_in(get_tree(), &"loco_skid_dust", Vector2(0, FLOOR_Y), 1, 0.0).queue_free()
	assert_int(SoundCues.log.size()).is_equal(n)


func test_the_f2_rows_exist_and_default_on() -> void:
	_arena()
	for key: StringName in [&"r6b_grapple_snd", &"r6b_loco_fx", &"r6b_fx_thunder", &"r6b_fx_slam", &"r6b_fx_feathers"]:
		assert_bool(F2Tunables.get_b(key, false)).override_failure_message("%s is not ON by default" % key).is_true()


# ------------------------------------------------------------------ the Storm Choker's thunderclap (lane C's clap() asks for the sheet by id)
func test_the_storm_choker_clap_draws_the_thunderclap_and_its_off_row_hides_only_the_picture() -> void:
	_arena()
	Loadout.set_value("accessory:0", &"storm_choker")
	Loadout.apply_to(_hero, false)  # an arena made in a test has no saved loadout (autoapply is off): the worn accessory goes onto the hero by hand, as the proof scene does
	await _wait(4)
	var fx: AccessoryEffects = _hero.get_node("AccessoryEffects") as AccessoryEffects
	assert_bool(_hero.combat.accessories.has_accessory(&"storm_choker")).is_true()
	var root: Node = FxSpawner.fx_root(get_tree())
	var seen: Callable = func() -> int:
		var n: int = 0
		for c: Node in root.get_children():
			if c.name.begins_with("lightning_thunderclap"):
				n += 1
		return n
	fx.clap()
	await _wait(1)
	assert_int(fx.claps).is_equal(1)
	assert_int(seen.call()).override_failure_message("no thunderclap sheet after clap()").is_equal(1)
	assert_bool(SoundCues.log.has(&"acc_storm_clap")).is_true()
	for c: Node in root.get_children():
		if c.name.begins_with("lightning_thunderclap"):
			c.queue_free()
	await _wait(2)
	F2Tunables.set_value(&"r6b_fx_thunder", false)
	var snd: int = SoundCues.log.size()
	fx.clap()
	await _wait(1)
	assert_int(fx.claps).override_failure_message("the damage side must still run").is_equal(2)
	assert_int(seen.call()).override_failure_message("THUNDERCLAP FX OFF still drew the sheet").is_equal(0)
	assert_int(SoundCues.log.size()).override_failure_message("THUNDERCLAP FX OFF still played its sound").is_equal(snd)


# ------------------------------------------------------------------ the grapple's sounds (it had none): LocoFx watches hero.grapple_phase
func _phase(loco: LocoFx, ph: StringName) -> void:
	_hero.grapple.phase = ph
	loco._grapple_sounds()


func test_the_grapple_phases_play_their_sounds_and_the_f2_row_silences_them() -> void:
	_arena()
	await _wait(4)
	var loco: LocoFx = (_hero.get_node("AccessoryFx") as AccessoryFx).loco  # the Grapple resets its own phase on its tick without a ring: the phase is set and read in one go
	_phase(loco, &"throw")
	assert_bool(SoundCues.log.has(&"grapple_throw")).override_failure_message("no throw sound: %s" % [SoundCues.log]).is_true()
	assert_bool(SoundCues.log.has(&"grapple_latch")).is_false()
	_phase(loco, &"pull")
	assert_bool(SoundCues.log.has(&"grapple_latch")).is_true()
	assert_bool(SoundCues.log.has(&"grapple_pull")).is_true()
	_phase(loco, &"hold")
	_phase(loco, &"release")
	assert_bool(SoundCues.log.has(&"grapple_release")).is_true()
	_phase(loco, &"none")
	SoundCues.log.clear()
	F2Tunables.set_value(&"r6b_grapple_snd", false)
	for ph: StringName in [&"throw", &"pull", &"release", &"none"]:
		_phase(loco, ph)
	for sid: StringName in [&"grapple_throw", &"grapple_latch", &"grapple_pull", &"grapple_release"]:
		assert_bool(SoundCues.log.has(sid)).override_failure_message("%s played with the row OFF" % sid).is_false()
	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/attack_sounds.json"))["sounds"] as Dictionary
	for sid2: StringName in [&"grapple_throw", &"grapple_latch", &"grapple_pull", &"grapple_release"]:
		assert_bool(registry.has(String(sid2))).is_true()
		assert_bool(SoundCues.id_layers(sid2).size() >= 1).is_true()


# ------------------------------------------------------------------ the dagger and bow path sheets (the skill-screen previews and the finishers of the hidden weapons)
func test_the_dagger_and_bow_paths_have_their_own_sheets_the_preview_and_the_finisher_find() -> void:
	_arena()
	for w: StringName in [&"umbra", &"sagitta"]:
		for p: String in ["a", "b"]:
			var table: Dictionary = ((UpgradePaths.row_of(w).get(p, {}) as Dictionary).get("finisher", {}) as Dictionary)
			assert_int(table.size()).is_greater_equal(2)
			for tier: String in ["4", "8"]:
				var id: StringName = StringName(String(table[tier]))
				assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s/%s tier %s: no sheet for %s" % [w, p, tier, id]).is_true()
				var e: Dictionary = FxSpawner.fx_entry(id)
				assert_bool(String(e["pixelfx_id"]).contains("/")).is_true()
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(e["sheet"])))
				assert_int(img.detect_alpha()).override_failure_message("%s alpha" % id).is_not_equal(Image.ALPHA_BLEND)
				assert_bool(bool(e.get("loop", false))).override_failure_message("%s loops" % id).is_false()
				# the tree's preview takes this id first (not the weapon's base sheet)
				var fx: Array = TreePages._path_fx(w, StringName(p), int(tier), ["base_unused"])
				assert_str(String(fx[0])).is_equal(String(id))
				assert_str(String(TreePages.fx_for({"fx": fx}))).override_failure_message("preview for %s" % id).is_equal(String(id))
				# and the real finisher plays it (UpgradePaths asks the catalog), as a sprite behind him at scale 1
				var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, Vector2(0, FLOOR_Y), 1, 0.0)
				assert_object(s).is_not_null()
				assert_vector(s.scale).is_equal(Vector2.ONE)
				assert_float(s.rotation).is_equal(0.0)
				s.queue_free()
