extends GdUnitTestSuite
## Run 06 lane B, B2 (effects for the alternates, the accessories and the landings; GG 8 Nov: "We NEED to use pixelfx much more"). Measured on the real hero:
## every new sheet is a clean native pixelfx sheet in the catalog; the ten right-click alternates get their look from data/alt_fx_r6b.json without a change
## to their timing; the equipped alternate spawns its sheet; Ember flames trail the run, Veil wisps lift off, Seraph Wings unfold behind the body on the
## double jump and go away on the ground; landings kick up dust on the PixelLab body; F2 FX turns each look OFF; every sprite is scale 1, no rotation,
## and the ones that start on his body draw one z step behind him (tests/r6_vanish_test.gd stays green).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SHEETS: Array[StringName] = [&"alt_spin_slash", &"alt_heavy_cleave", &"alt_scythe_reap", &"alt_rune_pillar", &"alt_starfall", &"alt_void_orb",
		&"alt_grasping_hands", &"alt_life_steal", &"alt_ice_lance", &"alt_ice_shatter", &"alt_spirit_arrow", &"acc_ember_boot", &"acc_wings", &"acc_cloak",
		&"lightning_thunderclap", &"impacts_ground_slam", &"holy_feather_burst", &"land_hard", &"land_soft"]
const ALTS: Array[StringName] = [&"ferrum_spin_slash", &"ferrum_charged_cleave", &"ferrum_reaper", &"arcanum_rune_pillar", &"arcanum_starfall", &"arcanum_void_orb",
		&"umbra_grasping_hands", &"umbra_life_steal", &"sagitta_ice_lance", &"sagitta_spirit_arrows"]
const BEHIND: Array[StringName] = [&"alt_spin_slash", &"alt_heavy_cleave", &"alt_scythe_reap", &"alt_life_steal", &"acc_ember_boot", &"acc_cloak", &"acc_wings",
		&"lightning_thunderclap", &"impacts_ground_slam", &"holy_feather_burst", &"land_hard", &"land_soft"]

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r10b_storm_look", false)  # Run 10 B: STORM CHOKER PICK 17 OFF: this suite pins the Run 06 thunderclap; the new look: tests/r10_b_test.gd
	F2Tunables.set_value(&"r10_special_fx", false)  # Run 10 C2: this suite pins the Run 06 alt_* looks; the specials' own looks are tests/r10c_specials_test.gd
	HeroHud.enabled = false
	AccessoryFx.spawned.clear()
	AltFx._cache.clear()
	AltFx.applied = 0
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


func _arena(pl_body: bool = false, at: Vector2 = Vector2(0, FLOOR_Y)) -> Hero:
	if pl_body:
		Hero.body_new()
		F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), at, "crisp")
	return _hero


func _acc() -> AccessoryFx:
	return _hero.get_node("AccessoryFx") as AccessoryFx


func _count(id: StringName) -> int:
	return int(AccessoryFx.spawned.get(id, 0))


# ------------------------------------------------------------------ the sheets
func test_every_new_sheet_is_a_clean_native_sheet_in_the_catalog() -> void:
	for id: StringName in SHEETS:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s is not in the catalog" % id).is_true()
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(ResourceLoader.exists(String(e["sprite_frames"]))).override_failure_message("%s has no SpriteFrames" % id).is_true()
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(e["sheet"])))
		assert_object(img).override_failure_message("%s: sheet will not load" % id).is_not_null()
		assert_int(img.detect_alpha()).override_failure_message("%s: alpha is not 0 or 255 only" % id).is_not_equal(Image.ALPHA_BLEND)
		assert_bool(img.get_width() <= 2560 and img.get_height() <= 2048).override_failure_message("%s: sheet too big" % id).is_true()
		assert_bool(String(e["pixelfx_id"]) != "").override_failure_message("%s: no pixelfx source" % id).is_true()
	# lane C's AccessoryEffects looks for these three; the first one that exists must now be lane B's
	assert_bool(FxSpawner.has_fx(AccessoryEffects.FX_CLAP[0])).is_true()
	assert_bool(FxSpawner.has_fx(AccessoryEffects.FX_QUAKE[0])).is_true()
	assert_bool(FxSpawner.has_fx(AccessoryEffects.FX_FEATHERS[0])).is_true()


func test_every_sprite_is_scale_one_no_rotation_and_the_body_ones_sit_behind_him() -> void:
	_arena()
	for id: StringName in SHEETS:
		if id == &"alt_ice_lance":
			continue  # a projectile sheet: its rows are spawned by the projectile code
		var s: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, Vector2(0, FLOOR_Y), 1, 0.0)
		assert_object(s).override_failure_message("%s did not spawn" % id).is_not_null()
		assert_vector(s.scale).override_failure_message("%s scale" % id).is_equal(Vector2.ONE)
		assert_float(s.rotation).override_failure_message("%s rotation" % id).is_equal(0.0)
		var behind: bool = BEHIND.has(id)
		assert_int(s.z_index).override_failure_message("%s z %d (behind: %s)" % [id, s.z_index, behind]).is_equal(-1 if behind else 0)
		assert_bool(FxSpawner.draws_behind_hero(id)).is_equal(behind)
		s.queue_free()
	var rows: Array = FxSpawner.fx_entry(&"alt_ice_lance")["angles"]
	assert_int(rows.size()).override_failure_message("the lance needs aim rows").is_greater_equal(5)


# ------------------------------------------------------------------ the alternates
func test_every_alternate_gets_its_look_and_keeps_its_timing() -> void:
	var rows: Dictionary = AltFx.rows()
	for aid: StringName in ALTS:
		assert_bool(rows.has(String(aid))).override_failure_message("%s has no row" % aid).is_true()
		var alt: AttackData = load("res://data/attacks/alt/%s.tres" % aid) as AttackData
		var fx_before: StringName = alt.fx_id
		var proj_before: StringName = alt.projectile_id
		var look: AttackData = AltFx.apply(alt)
		assert_object(look).override_failure_message("%s: no copy" % aid).is_not_same(alt)
		assert_str(String(look.alt_of)).is_equal(String(alt.alt_of))
		for f: String in ["startup_f", "active_f", "recovery_f", "damage", "mana_cost", "type"]:
			assert_that(look.get(f)).override_failure_message("%s: %s changed" % [aid, f]).is_equal(alt.get(f))
		assert_array(look.hit_rects).is_equal(alt.hit_rects)
		var shown: StringName = look.projectile_id if (alt.projectile_id != &"" and look.projectile_id != proj_before) else look.fx_id
		assert_bool(FxSpawner.has_fx(shown)).override_failure_message("%s: look %s is not a sheet" % [aid, shown]).is_true()
		assert_bool(look.fx_id != fx_before or look.projectile_id != proj_before).override_failure_message("%s: nothing changed" % aid).is_true()
		assert_str(String(alt.fx_id)).override_failure_message("the shared resource was changed").is_equal(String(fx_before))
	F2Tunables.set_value(&"r6b_alt_fx", false)
	var base: AttackData = load("res://data/attacks/alt/ferrum_spin_slash.tres") as AttackData
	assert_object(AltFx.apply(base)).override_failure_message("OFF returns the move as lane C made it").is_same(base)


func test_the_equipped_spin_slash_spawns_its_sheet_and_off_brings_the_old_one_back() -> void:
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	_arena()
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.mana = 100.0
	Loadout.set_value("rmb_alt:ferrum", &"spin_slash")
	await _wait(3)
	Input.action_press(&"attack_b")
	await _wait(2)
	Input.action_release(&"attack_b")
	assert_str(String(_hero.combat.runner.data.id)).is_equal("ferrum_spin_slash")
	assert_str(String(_hero.combat.runner.data.fx_id)).is_equal("alt_spin_slash")
	await _wait(6)
	var seen: bool = false
	for n: Node in get_tree().root.find_children("alt_spin_slash", "AnimatedSprite2D", true, false):
		seen = true
	assert_bool(seen).override_failure_message("alt_spin_slash was not spawned").is_true()
	# OFF: the base move's old effect
	MoveKit.drop(_hero)
	_hero = null
	F2Tunables.set_value(&"r6b_alt_fx", false)
	_arena()
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.combat.mana = 100.0
	await _wait(3)
	Input.action_press(&"attack_b")
	await _wait(2)
	Input.action_release(&"attack_b")
	assert_str(String(_hero.combat.runner.data.fx_id)).is_equal("ferrum_arc_dash")


# ------------------------------------------------------------------ the accessories
func _run(ticks: int, dir: StringName = &"move_right") -> void:
	Input.action_press(dir)
	await _wait(ticks)
	Input.action_release(dir)


func test_ember_greaves_leave_small_flames_at_the_heel_while_he_runs() -> void:
	_arena()
	F2Tunables.set_value(&"r9b_greaves", false)  # Run 09 B3: the new greaves burn a half-size fireball (r9_b3_greaves_test); the candle flames are the OFF row
	await _wait(4)
	await _run(40)
	assert_int(_count(&"acc_ember_boot")).override_failure_message("no flames without the boots: %s worn=%s acc=%s" % [AccessoryFx.spawned, AccessoryFx.worn(&"ember_greaves"), Loadout.accessories()]).is_equal(0)
	Loadout.set_value("accessory:0", &"ember_greaves")
	await _run(40, &"move_left")  # back the way he came: the arena floor is not endless
	assert_int(_count(&"acc_ember_boot")).override_failure_message("flames %d" % _count(&"acc_ember_boot")).is_between(3, 12)
	assert_bool(_hero.velocity.x > 90.0 or _count(&"acc_ember_boot") > 0).is_true()
	# standing still: none (after he has slowed down)
	await _wait(12)
	AccessoryFx.spawned.clear()
	await _wait(30)
	assert_int(_count(&"acc_ember_boot")).is_equal(0)


func test_veil_of_the_hollow_lifts_wisps_off_his_shoulders() -> void:
	_arena()
	Loadout.set_value("accessory:0", &"veil_hollow")
	await _wait(4)
	await _run(40)
	# Run 10 B3 (GG: the purple ghosts looked horrible): with WARP NEW (default) the Veil has no look on his body
	assert_int(_count(&"acc_cloak")).override_failure_message("wisps with the new warp: %d" % _count(&"acc_cloak")).is_equal(0)
	F2Tunables.set_value(&"r10b_warp", false)  # the Run 06 wisps are the OFF row
	await _run(40, &"move_left")
	assert_int(_count(&"acc_cloak")).override_failure_message("wisps %d" % _count(&"acc_cloak")).is_between(2, 8)


func test_seraph_wings_unfold_behind_him_on_the_double_jump_and_go_on_the_ground() -> void:
	_arena()
	Loadout.set_value("accessory:1", &"seraph_wings")
	_hero.refresh_air_dash()
	await _wait(3)
	assert_object(_acc().wings).override_failure_message("wings before any flap").is_null()
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	assert_bool(_hero.is_on_floor()).is_false()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(2)
	var w: AnimatedSprite2D = _acc().wings
	assert_object(w).override_failure_message("no wing layer after the double jump").is_not_null()
	assert_bool(w.visible).is_true()
	assert_int(w.z_index).override_failure_message("the wings must sit behind both body layers").is_less(0)
	assert_vector(w.scale).is_equal(Vector2.ONE)
	assert_float(w.rotation).is_equal(0.0)
	assert_bool(w.flip_h).is_equal(_hero.facing < 0)
	await _wait(14)
	assert_int(w.frame).override_failure_message("the wings should hold their spread drawing").is_between(5, 9)
	assert_bool(w.is_playing()).is_false()
	# he turns in the air: the wings mirror
	_hero.facing = -1
	await _wait(2)
	assert_bool(w.flip_h).is_true()
	# the ground takes them away (a wing layer in the air only)
	for i: int in 240:
		if _hero.is_on_floor():
			break
		await _wait(1)
	await _wait(3)
	assert_bool(_hero.is_on_floor()).is_true()
	assert_bool(w.visible).override_failure_message("wings stay out on the ground").is_false()


func test_landings_kick_up_dust_on_the_pixellab_body_and_the_f2_row_turns_it_off() -> void:
	_arena(true, Vector2(0, FLOOR_Y - 260.0))
	for i: int in 200:
		await _wait(1)
		if _hero.is_on_floor():
			break
	assert_bool(_hero.is_on_floor()).is_true()
	await _wait(2)
	assert_int(_count(&"land_hard") + _count(&"land_soft") + _count(&"dust_land")).override_failure_message("no landing dust").is_greater_equal(1)
	AccessoryFx.spawned.clear()
	F2Tunables.set_value(&"r6b_land_dust", false)
	MoveKit.drop(_hero)
	_hero = null
	_arena(true, Vector2(0, FLOOR_Y - 260.0))
	for i: int in 200:
		await _wait(1)
		if _hero.is_on_floor():
			break
	await _wait(2)
	assert_int(_count(&"land_hard") + _count(&"land_soft") + _count(&"dust_land")).override_failure_message("LANDING DUST OFF still spawned").is_equal(0)


func test_accessory_fx_off_spawns_nothing() -> void:
	F2Tunables.set_value(&"r6b_acc_fx", false)
	_arena()
	Loadout.set_value("accessory:0", &"ember_greaves")
	Loadout.set_value("accessory:1", &"seraph_wings")
	await _wait(4)
	await _run(40)
	assert_int(_count(&"acc_ember_boot")).is_equal(0)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(4)
	assert_bool(_acc().wings == null or not _acc().wings.visible).is_true()


func test_the_f2_fx_rows_exist_and_default_on() -> void:
	_arena()
	for key: StringName in [&"r6b_alt_fx", &"r6b_acc_fx", &"r6b_land_dust"]:
		assert_bool(F2Tunables.get_b(key, false)).override_failure_message("%s is not ON by default" % key).is_true()


# ------------------------------------------------------------------ the sounds (B3)
func test_every_new_sound_id_has_files_and_the_sheet_sounds_play_when_the_sheet_spawns() -> void:
	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/attack_sounds.json"))["sounds"] as Dictionary
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_sounds_r6b.json")) as Dictionary
	var ids: Array[String] = []
	for k: Variant in AltFx.rows():
		var row: Variant = AltFx.rows()[k]
		if row is Dictionary and (row as Dictionary).has("events"):
			for e: Variant in ((row as Dictionary)["events"] as Array):
				ids.append(str((e as Dictionary)["sound"]))
	for k: Variant in map:
		if not str(k).begins_with("_"):
			ids.append(str(map[k]))
	ids.append("acc_wings_flap")
	assert_int(ids.size()).is_greater_equal(20)
	for sid: String in ids:
		assert_bool(registry.has(sid)).override_failure_message("%s is not in data/attack_sounds.json" % sid).is_true()
		assert_bool(SoundCues.id_layers(StringName(sid)).size() >= 1).override_failure_message("%s has no layers" % sid).is_true()
	_arena()
	for sheet: String in ["lightning_thunderclap", "impacts_ground_slam", "holy_feather_burst", "land_hard", "alt_ice_shatter"]:
		var before: int = SoundCues.log.size()
		var spr: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), StringName(sheet), Vector2(0, FLOOR_Y), 1, 0.0)
		assert_object(spr).is_not_null()
		spr.queue_free()
		assert_str(String(SoundCues.log.back())).override_failure_message("%s did not ask for %s" % [sheet, map[sheet]]).is_equal(str(map[sheet]))
		assert_int(SoundCues.log.size()).is_equal(before + 1)
	# the soft landing and the ember flames are silent by design
	var n: int = SoundCues.log.size()
	FxSpawner.spawn_in(get_tree(), &"land_soft", Vector2(0, FLOOR_Y), 1, 0.0).queue_free()
	FxSpawner.spawn_in(get_tree(), &"acc_ember_boot", Vector2(0, FLOOR_Y), 1, 0.0).queue_free()
	assert_int(SoundCues.log.size()).is_equal(n)
	# FX SOUNDS OFF: silent
	F2Tunables.set_value(&"r6b_fx_sounds", false)
	FxSpawner.spawn_in(get_tree(), &"lightning_thunderclap", Vector2(0, FLOOR_Y), 1, 0.0).queue_free()
	assert_int(SoundCues.log.size()).is_equal(n)


func test_the_equipped_alternates_carry_their_sound_table_and_the_old_swing_sound_is_replaced() -> void:
	for aid: StringName in ALTS:
		var alt: AttackData = load("res://data/attacks/alt/%s.tres" % aid) as AttackData
		var look: AttackData = AltFx.apply(alt)
		var row: Dictionary = AltFx.rows()[String(aid)] as Dictionary
		if row.has("events"):
			assert_int(look.events.size()).override_failure_message("%s: events" % aid).is_equal((row["events"] as Array).size())
			for e: Dictionary in look.events:
				assert_bool(typeof(e["sound"]) == TYPE_STRING_NAME).is_true()
				assert_bool(int(e["frame"]) >= 0).is_true()
		else:  # the bow alternates keep their base cast sounds
			assert_int(look.events.size()).is_equal(alt.events.size())
	# the hit events are on_hit (they only play when the blow connects)
	var spin: AttackData = AltFx.apply(load("res://data/attacks/alt/ferrum_spin_slash.tres") as AttackData)
	assert_bool(MoveRunner._is_hit_event(spin.events[1])).is_true()
	assert_bool(MoveRunner._is_hit_event(spin.events[0])).is_false()


func test_the_wing_flap_is_silent() -> void:  # Run 10 (GG: no sound effect for the wings)
	_arena()
	Loadout.set_value("accessory:1", &"seraph_wings")
	_hero.refresh_air_dash()
	await _wait(3)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(2)
	assert_bool(SoundCues.log.has(&"acc_wings_flap")).is_false()
